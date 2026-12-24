package com.sakar.sakar

import com.sakar.sakar.offline.SakarOfflinePlugin
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var offlinePlugin: SakarOfflinePlugin? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        try {
            val plugin = SakarOfflinePlugin(this)
            plugin.attach(flutterEngine)
            offlinePlugin = plugin
        } catch (e: Throwable) {
            android.util.Log.e("Sakar", "Offline plugin init failed", e)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (offlinePlugin?.onRequestPermissionsResult(requestCode, grantResults) == true) {
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onDestroy() {
        offlinePlugin?.dispose()
        offlinePlugin = null
        super.onDestroy()
    }
}
