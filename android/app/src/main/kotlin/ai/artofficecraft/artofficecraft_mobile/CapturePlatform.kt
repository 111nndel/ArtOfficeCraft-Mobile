package ai.artofficecraft.artofficecraft_mobile

import android.app.Activity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.io.File
import java.util.concurrent.Executor

/** Local image processing and cleanup of app-private image picker copies. */
class CapturePlatform(private val activity: Activity, messenger: BinaryMessenger, writer: Executor) {
    private val layout = DocumentLayoutClient(activity.applicationContext, writer)
    private val channel = MethodChannel(
        messenger, "omni/capture", StandardMethodCodec.INSTANCE, messenger.makeBackgroundTaskQueue(),
    )

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "releasePhoto" -> {
                    try {
                        val file = call.argument<String>("path")?.let { File(it).canonicalFile }
                        val root = activity.cacheDir.canonicalPath + File.separator
                        if (file?.path?.startsWith(root) == true && file.isFile) file.delete()
                    } catch (_: Exception) {
                        // Android may already have reclaimed the cache file.
                    }
                    result.success(null)
                }
                "documentLayout" -> {
                    val photo = call.argument<ByteArray>("photo")
                    val revision = call.argument<String>("revision")
                    if (photo == null || revision == null) {
                        result.error("DOCUMENT_LAYOUT", "Invalid request", null)
                    } else {
                        layout.read(photo, revision, result)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    fun close() {
        layout.cancel()
        channel.setMethodCallHandler(null)
    }
}
