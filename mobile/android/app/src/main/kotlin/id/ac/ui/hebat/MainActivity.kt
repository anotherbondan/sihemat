package id.ac.ui.hebat

import android.Manifest
import android.app.NotificationManager
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.content.Intent
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import java.util.Locale
import com.google.firebase.messaging.FirebaseMessaging
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object { var pushChannel: MethodChannel? = null }
    private var permissionResult: MethodChannel.Result? = null
    private val requestCode = 7305
    private var voicePermissionResult: MethodChannel.Result? = null
    private var voiceChannel: MethodChannel? = null
    private var recognizer: SpeechRecognizer? = null
    private val voiceHandler = Handler(Looper.getMainLooper())
    private var voiceListening = false
    private var acceptVoiceResult = false
    private val voiceTimeout = Runnable { stopVoice() }
    private fun permissionState(): String {
        val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        if (manager.areNotificationsEnabled() && (Build.VERSION.SDK_INT < 33 ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED)) {
            getSharedPreferences("notification-state", MODE_PRIVATE).edit().putBoolean("asked", true).apply()
            return "permitted"
        }
        val asked = getSharedPreferences("notification-state", MODE_PRIVATE).getBoolean("asked", false)
        return if (asked || Build.VERSION.SDK_INT < 33) "denied" else "unknown"
    }
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pushChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "hebat/notification-permission")
        pushChannel?.setMethodCallHandler { call, result ->
                when (call.method) {
                    "read" -> readPush(result)
                    "opened" -> {
                        val opened = intent?.hasExtra("hebat_warning") == true
                        intent?.removeExtra("hebat_warning")
                        result.success(opened)
                    }
                    "deactivate" -> {
                        getSharedPreferences("hebat-push", MODE_PRIVATE).edit().putBoolean("active", false).apply()
                        (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).cancelAll()
                        result.success(null)
                    }
                    "request" -> {
                        if (permissionResult != null) {
                            result.error("BUSY", "Permission request in progress", null)
                        } else if (Build.VERSION.SDK_INT >= 33 && permissionState() != "permitted") {
                            permissionResult = result
                            getSharedPreferences("notification-state", MODE_PRIVATE).edit().putBoolean("asked", true).apply()
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), requestCode)
                        } else {
                            readPush(result)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        voiceChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "hebat/voice-input")
        voiceChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> startVoice(result)
                "stop" -> {
                    stopVoice()
                    result.success(null)
                }
                "cancel" -> {
                    cancelVoice()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun readPush(result: MethodChannel.Result) {
        val state = permissionState()
        if (!BuildConfig.PUSH_ENABLED || state != "permitted") {
            getSharedPreferences("hebat-push", MODE_PRIVATE).edit().putBoolean("active", false).apply()
            result.success(mapOf("permission" to state))
            return
        }
        FirebaseMessaging.getInstance().token.addOnCompleteListener { task ->
            if (task.isSuccessful) {
                getSharedPreferences("hebat-push", MODE_PRIVATE).edit().putBoolean("active", true).apply()
                result.success(mapOf("permission" to state, "token" to task.result))
            } else {
                result.success(mapOf("permission" to state))
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.hasExtra("hebat_warning")) {
            intent.removeExtra("hebat_warning")
            pushChannel?.invokeMethod("openWarnings", null)
        }
    }

    private fun startVoice(result: MethodChannel.Result) {
        if (voiceListening || acceptVoiceResult) {
            result.error("BUSY", "Input suara masih diproses", null)
            return
        }
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            if (voicePermissionResult != null) {
                result.error("BUSY", "Permission mikrofon sedang diminta", null)
            } else {
                voicePermissionResult = result
                requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 7310)
            }
            return
        }
        if (!SpeechRecognizer.isRecognitionAvailable(this)) {
            result.error("UNAVAILABLE", "Layanan pengenalan suara tidak tersedia", null)
            return
        }
        if (recognizer == null) {
            recognizer = SpeechRecognizer.createSpeechRecognizer(this)
            recognizer?.setRecognitionListener(listener)
        }
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "id-ID")
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, false)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
        }
        voiceListening = true
        acceptVoiceResult = true
        recognizer?.startListening(intent)
        voiceChannel?.invokeMethod("state", mapOf("state" to "listening"))
        voiceHandler.removeCallbacks(voiceTimeout)
        voiceHandler.postDelayed(voiceTimeout, 55_000)
        result.success(null)
    }

    private val listener = object : RecognitionListener {
        override fun onResults(results: Bundle?) {
            if (!acceptVoiceResult) return
            acceptVoiceResult = false
            voiceListening = false
            voiceHandler.removeCallbacks(voiceTimeout)
            val text = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull()
            if (text.isNullOrBlank()) {
                voiceChannel?.invokeMethod("error", mapOf("message" to "Transcript kosong. Gunakan teks/manual."))
            } else {
                voiceChannel?.invokeMethod("result", mapOf("transcript" to text))
            }
            voiceChannel?.invokeMethod("state", mapOf("state" to "idle"))
        }
        override fun onError(error: Int) {
            if (!acceptVoiceResult) return
            acceptVoiceResult = false
            voiceListening = false
            voiceHandler.removeCallbacks(voiceTimeout)
            val message = if (error == SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS) {
                "Izin mikrofon ditolak. Gunakan input teks/manual."
            } else {
                "Input suara gagal. Gunakan input teks/manual."
            }
            voiceChannel?.invokeMethod("error", mapOf("message" to message))
            voiceChannel?.invokeMethod("state", mapOf("state" to "idle"))
        }
        override fun onReadyForSpeech(params: Bundle?) {}
        override fun onBeginningOfSpeech() {}
        override fun onRmsChanged(rmsdB: Float) {}
        override fun onBufferReceived(buffer: ByteArray?) {}
        override fun onEndOfSpeech() {}
        override fun onPartialResults(partialResults: Bundle?) {}
        override fun onEvent(eventType: Int, params: Bundle?) {}
    }

    private fun cancelVoice() {
        acceptVoiceResult = false
        voiceListening = false
        voiceHandler.removeCallbacks(voiceTimeout)
        recognizer?.cancel()
        voiceChannel?.invokeMethod("state", mapOf("state" to "idle"))
    }

    private fun stopVoice() {
        if (!voiceListening) return
        voiceListening = false
        voiceHandler.removeCallbacks(voiceTimeout)
        voiceChannel?.invokeMethod("state", mapOf("state" to "processing"))
        recognizer?.stopListening()
    }
    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == this.requestCode) {
            permissionResult?.let { readPush(it) }
            permissionResult = null
        }
        if (requestCode == 7310) {
            val pending = voicePermissionResult
            voicePermissionResult = null
            if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
                startVoice(pending ?: return)
            } else {
                pending?.error("PERMISSION", "Izin mikrofon ditolak", null)
                voiceChannel?.invokeMethod("error", mapOf("message" to "Izin mikrofon ditolak. Gunakan input teks/manual."))
            }
        }
    }

    override fun onDestroy() {
        pushChannel = null
        cancelVoice()
        recognizer?.destroy()
        recognizer = null
        super.onDestroy()
    }

    override fun onPause() {
        cancelVoice()
        super.onPause()
    }
}
