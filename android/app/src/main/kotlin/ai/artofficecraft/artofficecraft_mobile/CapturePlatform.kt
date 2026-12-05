package ai.artofficecraft.artofficecraft_mobile

import android.app.Activity
import android.content.pm.ApplicationInfo
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.io.File

/** Local image processing and cleanup of app-private image picker copies. */
class CapturePlatform(private val activity: Activity, messenger: BinaryMessenger) {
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
                "structuredOcr" -> {
                    try {
                        val photo = requireNotNull(call.arguments as? ByteArray)
                        result.success(StructuredOcr.read(activity.applicationContext, photo))
                    } catch (_: Exception) {
                        result.error("STRUCTURED_OCR", "Document recognition failed", null)
                    } catch (error: LinkageError) {
                        if (activity.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0) {
                            Log.e("OmnialldocOCR", "Native OCR linkage failed", error)
                        }
                        result.error("STRUCTURED_OCR", "Document recognition runtime unavailable", null)
                    }
                }
                "closeStructuredOcr" -> {
                    try {
                        StructuredOcr.close()
                        result.success(null)
                    } catch (_: Exception) {
                        result.error("STRUCTURED_OCR", "Cannot close document recognition", null)
                    }
                }
                "structuredOcrLicenses" -> result.success(StructuredOcr.licenses(activity))
                else -> result.notImplemented()
            }
        }
    }

    fun close() {
        channel.setMethodCallHandler(null)
    }
}
