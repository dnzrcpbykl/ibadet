package com.riadmobile.ibadet

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.riadmobile.ibadet/widget")
            .setMethodCallHandler { call, result ->
                val payload = call.arguments as? Map<*, *>
                if (call.method == "update" && payload != null) {
                    PrayerWidget.update(applicationContext, payload)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }
}
