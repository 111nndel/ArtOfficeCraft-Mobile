package ai.artofficecraft.artofficecraft_mobile

import android.app.Activity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File

/** Cleans up app-private image picker copies. */
class CapturePlatform(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "omni/capture")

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
                else -> result.notImplemented()
            }
        }
    }

    fun close() {
        channel.setMethodCallHandler(null)
    }
}
