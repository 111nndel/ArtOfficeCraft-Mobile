package ai.artofficecraft.artofficecraft_mobile

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Message
import android.os.Messenger
import android.os.ParcelFileDescriptor
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import java.nio.ByteBuffer
import java.util.concurrent.Executor

/** Send the image through an anonymous pipe, keeping it off disk and out of Binder messages. */
internal class DocumentLayoutClient(private val context: Context, private val writer: Executor) {
    private val main = Handler(Looper.getMainLooper())
    private var active: Request? = null

    fun read(photo: ByteArray, revision: String, result: MethodChannel.Result) {
        main.post {
            if (active != null || photo.size !in 1..MAX_CAPTURE_BYTES) {
                photo.fill(0)
                result.error("DOCUMENT_LAYOUT", "Document recognition unavailable", null)
                return@post
            }
            val request = Request(photo, revision, result)
            active = request
            request.bind()
        }
    }

    fun cancel() {
        main.post { active?.finish(null, failed = true) }
    }

    private inner class Request(
        private val photo: ByteArray,
        private val revision: String,
        private val result: MethodChannel.Result,
    ) : ServiceConnection {
        private var bound = false
        private var sending = false
        private var pipe: ParcelFileDescriptor? = null
        private val timeout = Runnable { finish(null, failed = true, failureCode = "DOCUMENT_LAYOUT_TIMEOUT") }
        private val reply = Messenger(Handler(Looper.getMainLooper()) { response ->
            try {
                val document = response.data.getByteArray("document")?.let {
                    StandardMessageCodec.INSTANCE.decodeMessage(ByteBuffer.wrap(it))
                }
                val failure = when (response.data.getString("failure")) {
                    "DOCUMENT_LAYOUT_LINKAGE" -> "DOCUMENT_LAYOUT_LINKAGE"
                    "DOCUMENT_LAYOUT_ENGINE" -> "DOCUMENT_LAYOUT_ENGINE"
                    else -> "DOCUMENT_LAYOUT"
                }
                finish(document, response.data.getBoolean("failed"), failure)
            } catch (_: Exception) {
                finish(null, failed = true)
            }
            true
        })

        fun bind() {
            try {
                bound = context.bindService(
                    Intent(context, DocumentLayoutService::class.java), this, Context.BIND_AUTO_CREATE,
                )
                if (bound) main.postDelayed(timeout, 180_000L) else finish(null, failed = true)
            } catch (_: Exception) {
                finish(null, failed = true)
            }
        }

        override fun onServiceConnected(name: ComponentName, service: IBinder) {
            if (active !== this) return
            try {
                val (input, output) = ParcelFileDescriptor.createPipe()
                pipe = output
                input.use {
                    Messenger(service).send(Message.obtain().apply {
                        arg1 = photo.size
                        replyTo = reply
                        data = Bundle().apply {
                            putParcelable("photo", input)
                            putString("revision", revision)
                        }
                    })
                }
                writer.execute {
                    try {
                        ParcelFileDescriptor.AutoCloseOutputStream(output).use { it.write(photo) }
                    } catch (_: Exception) {
                        main.post { finish(null, failed = true) }
                    } finally {
                        photo.fill(0)
                    }
                }
                sending = true
            } catch (_: Exception) {
                finish(null, failed = true)
            }
        }

        override fun onServiceDisconnected(name: ComponentName) = finish(null, failed = true)

        override fun onBindingDied(name: ComponentName) = finish(null, failed = true)

        override fun onNullBinding(name: ComponentName) = finish(null, failed = true)

        fun finish(document: Any?, failed: Boolean, failureCode: String = "DOCUMENT_LAYOUT") {
            if (active !== this) return
            active = null
            main.removeCallbacks(timeout)
            runCatching { pipe?.close() }
            if (!sending) photo.fill(0)
            if (bound) context.unbindService(this)
            if (failed) {
                result.error(failureCode, "Document recognition failed", null)
            } else {
                result.success(document)
            }
        }
    }
}
