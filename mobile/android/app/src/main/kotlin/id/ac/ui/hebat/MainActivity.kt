package id.ac.ui.hebat

import android.Manifest
import android.app.NotificationManager
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var permissionResult: MethodChannel.Result? = null
    private val requestCode = 7305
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
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "hebat/notification-permission")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "read" -> result.success(permissionState())
                    "request" -> {
                        if (permissionResult != null) {
                            result.error("BUSY", "Permission request in progress", null)
                        } else if (Build.VERSION.SDK_INT >= 33 && permissionState() != "permitted") {
                            permissionResult = result
                            getSharedPreferences("notification-state", MODE_PRIVATE).edit().putBoolean("asked", true).apply()
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), requestCode)
                        } else {
                            result.success(permissionState())
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == this.requestCode) {
            permissionResult?.success(permissionState())
            permissionResult = null
        }
    }
}
