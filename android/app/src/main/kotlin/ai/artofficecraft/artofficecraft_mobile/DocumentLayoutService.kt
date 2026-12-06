package ai.artofficecraft.artofficecraft_mobile

import android.app.Service
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Message
import android.os.Messenger
import android.os.ParcelFileDescriptor
import android.util.Log
import io.flutter.plugin.common.StandardMessageCodec
import java.util.concurrent.Executors

internal const val MAX_CAPTURE_BYTES = 24 * 1024 * 1024

/** Native OCR runs in the private :document_layout process. */
class DocumentLayoutService : Service() {
    private val executor = Executors.newSingleThreadExecutor()
    private val messenger = Messenger(Handler(Looper.getMainLooper()) { request ->
        val reply = request.replyTo ?: return@Handler false
        @Suppress("DEPRECATION")
        val photo = request.data.getParcelable<ParcelFileDescriptor>("photo") ?: return@Handler false
        // The looper recycles its Message as soon as this callback returns.
        val size = request.arg1
        val revision = request.data.getString("revision") ?: return@Handler false
        executor.execute {
            val response = Bundle()
            try {
                require(size in 1..MAX_CAPTURE_BYTES)
                val bytes = ByteArray(size)
                ParcelFileDescriptor.AutoCloseInputStream(photo).use { stream ->
                    stream.readFully(bytes)
                }
                val layout = try {
                    DocumentLayout.read(applicationContext, revision, bytes)
                } finally {
                    bytes.fill(0)
                }
                val encoded = StandardMessageCodec.INSTANCE.encodeMessage(layout)!!
                encoded.flip()
                response.putByteArray("document", ByteArray(encoded.remaining()).also { encoded.get(it) })
            } catch (error: Exception) {
                reportFailure(response, error)
            } catch (error: LinkageError) {
                reportFailure(response, error)
            } finally {
                runCatching { photo.close() }
            }
            runCatching { reply.send(Message.obtain().apply { data = response }) }
        }
        true
    })

    override fun onBind(intent: Intent): IBinder = messenger.binder

    override fun onDestroy() {
        executor.shutdown()
        super.onDestroy()
    }

    private fun reportFailure(response: Bundle, error: Throwable) {
        response.putBoolean("failed", true)
        response.putString("failure", when (error) {
            is LinkageError -> "DOCUMENT_LAYOUT_LINKAGE"
            else -> "DOCUMENT_LAYOUT_ENGINE"
        })
        if (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0) {
            Log.w("OmnialldocOCR", "Document layout failed: ${error.javaClass.simpleName}")
        }
    }

    private fun java.io.InputStream.readFully(bytes: ByteArray) {
        var offset = 0
        while (offset < bytes.size) {
            val count = read(bytes, offset, bytes.size - offset)
            check(count > 0)
            offset += count
        }
    }
}
