package ai.artofficecraft.artofficecraft_mobile

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.view.Surface
import android.view.View
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageCapture
import androidx.camera.core.ImageCaptureException
import androidx.camera.core.Preview
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.content.ContextCompat
import androidx.lifecycle.Observer
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.io.File

internal class DocumentCamera(
    private val activity: MainActivity,
    private val messenger: BinaryMessenger,
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    private var permission: MethodChannel.Result? = null
    private val channel = MethodChannel(messenger, "omni/document-camera")

    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method != "permission") {
                result.notImplemented()
            } else if (ContextCompat.checkSelfPermission(activity, Manifest.permission.CAMERA)
                == PackageManager.PERMISSION_GRANTED) {
                result.success(true)
            } else if (permission != null) {
                result.success(false)
            } else {
                permission = result
                activity.requestPermissions(arrayOf(Manifest.permission.CAMERA), PERMISSION_REQUEST)
            }
        }
    }

    fun permissionResult(request: Int, grants: IntArray) {
        if (request != PERMISSION_REQUEST) return
        permission?.success(grants.firstOrNull() == PackageManager.PERMISSION_GRANTED)
        permission = null
    }

    override fun create(context: Context, viewId: Int, args: Any?): PlatformView =
        CameraPreview(context, activity, messenger, viewId)

    fun close() {
        permission?.success(false)
        permission = null
        channel.setMethodCallHandler(null)
    }

    private companion object {
        const val PERMISSION_REQUEST = 4609
    }
}

private class CameraPreview(
    context: Context,
    private val activity: MainActivity,
    messenger: BinaryMessenger,
    id: Int,
) : PlatformView {
    private val view = PreviewView(context).apply {
        implementationMode = PreviewView.ImplementationMode.COMPATIBLE
        scaleType = PreviewView.ScaleType.FIT_CENTER
    }
    private val channel = MethodChannel(messenger, "omni/document-camera/$id")
    private val main = ContextCompat.getMainExecutor(context)
    private val preview = Preview.Builder().build()
    private val capture = ImageCapture.Builder().build()
    private var provider: ProcessCameraProvider? = null
    private var ready: MethodChannel.Result? = null
    private var pending: MethodChannel.Result? = null
    private var disposed = false
    private val stream = Observer<PreviewView.StreamState> {
        if (it == PreviewView.StreamState.STREAMING) {
            ready?.success(null)
            ready = null
        }
    }

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "prepare" -> prepare(result)
                "takePhoto" -> takePhoto(result)
                else -> result.notImplemented()
            }
        }
    }

    override fun getView(): View = view

    private fun prepare(result: MethodChannel.Result) {
        ready = result
        val camera = ProcessCameraProvider.getInstance(activity)
        camera.addListener({
            if (disposed) return@addListener
            try {
                provider = camera.get().also {
                    preview.setSurfaceProvider(view.surfaceProvider)
                    view.previewStreamState.observeForever(stream)
                    it.bindToLifecycle(activity, CameraSelector.DEFAULT_BACK_CAMERA, preview, capture)
                }
            } catch (_: Exception) {
                result.error("CAMERA_UNAVAILABLE", "Cannot open camera", null)
                ready = null
            }
        }, main)
    }

    private fun takePhoto(result: MethodChannel.Result) {
        if (provider == null || pending != null || disposed ||
            view.previewStreamState.value != PreviewView.StreamState.STREAMING) {
            result.error("CAMERA_UNAVAILABLE", "Camera preview is not ready", null)
            return
        }
        val file = try {
            File.createTempFile("document-", ".jpg", activity.cacheDir)
        } catch (_: Exception) {
            result.error("CAMERA_CAPTURE", "Cannot create camera image", null)
            return
        }
        pending = result
        capture.targetRotation = view.display?.rotation ?: Surface.ROTATION_0
        try {
            capture.takePicture(ImageCapture.OutputFileOptions.Builder(file).build(), main,
                object : ImageCapture.OnImageSavedCallback {
                    override fun onImageSaved(output: ImageCapture.OutputFileResults) {
                        if (disposed) file.delete() else result.success(file.path)
                        pending = null
                    }

                    override fun onError(error: ImageCaptureException) {
                        file.delete()
                        if (!disposed) result.error("CAMERA_CAPTURE", "Cannot capture photo", null)
                        pending = null
                    }
                })
        } catch (_: Exception) {
            file.delete()
            pending = null
            result.error("CAMERA_CAPTURE", "Cannot capture photo", null)
        }
    }

    override fun dispose() {
        disposed = true
        view.previewStreamState.removeObserver(stream)
        provider?.unbind(preview, capture)
        ready?.error("CAMERA_CLOSED", "Camera closed", null)
        pending?.error("CAMERA_CLOSED", "Camera closed", null)
        channel.setMethodCallHandler(null)
    }
}
