package io.github.devnirob.sshmanager

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var asked = false

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "io.github.devnirob.sshmanager/sessions")
            .setMethodCallHandler { call, result ->
                if (call.method != "count") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val count = call.arguments as Int
                val service = Intent(this, SessionService::class.java).putExtra("count", count)
                try {
                    when {
                        count <= 0 -> stopService(service)
                        Build.VERSION.SDK_INT >= 26 -> startForegroundService(service)
                        else -> startService(service)
                    }
                    if (count > 0 && Build.VERSION.SDK_INT >= 33 && !asked &&
                        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                        asked = true
                        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 240)
                    }
                    result.success(null)
                } catch (e: RuntimeException) {
                    result.error("service", "Background session unavailable", null)
                }
            }
    }

    override fun onDestroy() {
        if (!isChangingConfigurations) stopService(Intent(this, SessionService::class.java))
        super.onDestroy()
    }
}
