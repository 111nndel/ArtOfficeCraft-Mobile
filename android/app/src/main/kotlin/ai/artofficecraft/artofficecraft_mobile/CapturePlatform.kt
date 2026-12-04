package ai.artofficecraft.artofficecraft_mobile

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File

/** Android microphone access and cleanup of app-private image picker copies. */
class CapturePlatform(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "omni/capture")
    private val dictation = MethodChannel(messenger, "omni/dictation")
    private val handler = Handler(Looper.getMainLooper())
    private val timeout = Runnable { finish(error = "TIMEOUT") }
    private var recognizer: SpeechRecognizer? = null
    private var pending: MethodChannel.Result? = null
    private var session: Int? = null
    private var locale = "ru-RU"

    init {
        dictation.setMethodCallHandler { call, result ->
            val id = call.argument<Int>("id")
            when (call.method) {
                "listen" -> if (id != null) {
                    listen(id, call.argument<String>("language"), result)
                } else result.error("SESSION", null, null)
                "stop" -> {
                    if (id != null && session == id) {
                        try {
                            val device = recognizer
                            if (device == null) finish() else device.stopListening()
                        } catch (_: RuntimeException) {
                            finish(error = "UNAVAILABLE")
                        }
                    }
                    result.success(null)
                }
                "cancel" -> {
                    if (id != null && session == id) finish()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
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

    private fun listen(id: Int, language: String?, result: MethodChannel.Result) {
        if (pending != null) {
            result.error("BUSY", null, null)
            return
        }
        if (Build.VERSION.SDK_INT < 31 || !SpeechRecognizer.isOnDeviceRecognitionAvailable(activity)) {
            result.error("UNAVAILABLE", null, null)
            return
        }
        locale = if (language == "en-US") "en-US" else "ru-RU"
        session = id
        pending = result
        if (activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
            start()
        } else {
            activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), MICROPHONE_REQUEST)
        }
    }

    fun permissionResult(requestCode: Int, results: IntArray) {
        if (requestCode != MICROPHONE_REQUEST || pending == null) return
        if (results.firstOrNull() == PackageManager.PERMISSION_GRANTED) start()
        else finish(error = "PERMISSION")
    }

    private fun start() {
        if (Build.VERSION.SDK_INT < 31) return finish(error = "UNAVAILABLE")
        try {
            val device = SpeechRecognizer.createOnDeviceSpeechRecognizer(activity)
            recognizer = device
            device.setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) = Unit
                override fun onBeginningOfSpeech() = Unit
                override fun onRmsChanged(rmsdB: Float) = Unit
                override fun onBufferReceived(buffer: ByteArray?) = Unit
                override fun onEndOfSpeech() = Unit
                override fun onPartialResults(partialResults: Bundle?) {
                    if (recognizer !== device) return
                    val text = partialResults
                        ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                        ?.firstOrNull() ?: return
                    dictation.invokeMethod("partial", mapOf("id" to session, "text" to text.take(32000)))
                }
                override fun onEvent(eventType: Int, params: Bundle?) = Unit
                override fun onError(error: Int) {
                    if (recognizer !== device) return
                    finish(error = when (error) {
                        SpeechRecognizer.ERROR_NO_MATCH, SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "NO_SPEECH"
                        SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED,
                        SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE -> "LANGUAGE"
                        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "PERMISSION"
                        else -> "UNAVAILABLE"
                    })
                }
                override fun onResults(results: Bundle?) {
                    if (recognizer !== device) return
                    val text = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull()
                    finish(text?.take(32000))
                }
            })
            device.startListening(Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, locale)
                putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
                putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            })
            handler.postDelayed(timeout, 60000L)
        } catch (_: Exception) {
            finish(error = "UNAVAILABLE")
        }
    }

    private fun finish(text: String? = null, error: String? = null) {
        handler.removeCallbacks(timeout)
        val result = pending
        pending = null
        session = null
        val device = recognizer
        recognizer = null
        device?.destroy()
        if (error == null) result?.success(text) else result?.error(error, null, null)
    }

    fun close() {
        finish()
        channel.setMethodCallHandler(null)
        dictation.setMethodCallHandler(null)
    }

    private companion object {
        const val MICROPHONE_REQUEST = 6132
    }
}
