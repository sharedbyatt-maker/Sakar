package com.sakar.sakar

import com.sakar.sakar.offline.SakarOfflinePlugin
import com.sakar.sakar.offline.LocalSpeech
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var export: Triple<String, String, io.flutter.plugin.common.MethodChannel.Result>? = null
    private var localSpeech: LocalSpeech? = null
    private var offlinePlugin: SakarOfflinePlugin? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        localSpeech = LocalSpeech(this, flutterEngine.dartExecutor.binaryMessenger)
        io.flutter.plugin.common.MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sakar/export")
            .setMethodCallHandler { call, result ->
                val text = call.arguments as? String
                if (text == null || export != null) {
                    result.error("busy", "Unavailable", null)
                } else if (call.method == "share") {
                    val intent = android.content.Intent(android.content.Intent.ACTION_SEND)
                        .setType("text/plain").putExtra(android.content.Intent.EXTRA_TEXT, text)
                    startActivity(android.content.Intent.createChooser(intent, "Sakar"))
                    result.success(true)
                } else if (call.method in setOf("pdf", "txt")) {
                    export = Triple(text, call.method, result)
                    val intent = android.content.Intent(android.content.Intent.ACTION_CREATE_DOCUMENT)
                        .addCategory(android.content.Intent.CATEGORY_OPENABLE)
                        .setType(if (call.method == "pdf") "application/pdf" else "text/plain")
                        .putExtra(android.content.Intent.EXTRA_TITLE, "Sakar." + call.method)
                    try {
                        startActivityForResult(intent, 4518)
                    } catch (_: android.content.ActivityNotFoundException) {
                        export = null
                        result.error("picker", "No document picker", null)
                    }
                } else result.notImplemented()
            }
        try {
            val plugin = SakarOfflinePlugin(this)
            plugin.attach(flutterEngine)
            offlinePlugin = plugin
        } catch (e: Throwable) {
            android.util.Log.e("Sakar", "Offline plugin init failed", e)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: android.content.Intent?) {
        if (requestCode != 4518) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val (text, format, result) = export ?: return
        export = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            result.success(false)
            return
        }
        Thread {
            val saved = runCatching {
                checkNotNull(contentResolver.openOutputStream(uri, "wt")).use { out ->
                    if (format == "txt") out.write(text.toByteArray())
                    else writeTranscriptPdf(text, out, assets)
                }
            }
            runOnUiThread {
                if (saved.isSuccess) result.success(true)
                else result.error("export", "Cannot save document", null)
            }
        }.start()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (requestCode == 5821) {
            localSpeech?.permissionResult(grantResults.firstOrNull() == 0)
            return
        }
        if (offlinePlugin?.onRequestPermissionsResult(requestCode, grantResults) == true) {
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onTrimMemory(level: Int) {
        super.onTrimMemory(level)
        offlinePlugin?.trim()
    }

    override fun onPause() {
        localSpeech?.restoreBeep()
        super.onPause()
    }

    override fun onDestroy() {
        localSpeech?.dispose()
        offlinePlugin?.dispose()
        offlinePlugin = null
        super.onDestroy()
    }
}
