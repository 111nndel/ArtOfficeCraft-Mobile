package ai.artofficecraft.artofficecraft_mobile

import android.app.Service
import android.content.Intent
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Message
import android.os.Messenger
import android.os.ParcelFileDescriptor
import io.flutter.plugin.common.StandardMessageCodec
import java.util.concurrent.Executors

internal const val MAX_CAPTURE_BYTES = 24 * 1024 * 1024

/** Native OCR runs in the private :structured_ocr process. */
class StructuredOcrService : Service() {
    private val executor = Executors.newSingleThreadExecutor()
    private val messenger = Messenger(Handler(Looper.getMainLooper()) { request ->
        val reply = request.replyTo ?: return@Handler false
        @Suppress("DEPRECATION")
        val photo = request.data.getParcelable<ParcelFileDescriptor>("photo") ?: return@Handler false
        executor.execute {
            val response = Bundle()
            try {
                val size = request.arg1
                require(size in 1..MAX_CAPTURE_BYTES)
                val bytes = ByteArray(size)
                ParcelFileDescriptor.AutoCloseInputStream(photo).use { stream ->
                    stream.readFully(bytes)
                }
                val document = try {
                    StructuredOcr.read(applicationContext, bytes)
                } finally {
                    StructuredOcr.close()
                }
                if (document != null) {
                    val encoded = StandardMessageCodec.INSTANCE.encodeMessage(document)!!
                    encoded.flip()
                    response.putByteArray("document", ByteArray(encoded.remaining()).also { encoded.get(it) })
                }
            } catch (_: Exception) {
                response.putBoolean("failed", true)
            } catch (_: LinkageError) {
                response.putBoolean("failed", true)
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

    private fun java.io.InputStream.readFully(bytes: ByteArray) {
        var offset = 0
        while (offset < bytes.size) {
            val count = read(bytes, offset, bytes.size - offset)
            check(count > 0)
            offset += count
        }
    }
}
