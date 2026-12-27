package com.sakar.sakar.offline

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Flutter MethodChannel + EventChannel bridge for Sakar Offline AI engines:
 * - Nara Mini v1 Offline Burmese TTS
 * - Freococo Myanmar ASR + Silero VAD Offline Burmese STT
 * - MyanmarTranslator-210M-Pro + ML Kit Offline 5-language Translator
 */
internal class SakarOfflinePlugin(private val activity: Activity) :
    MethodChannel.MethodCallHandler,
    EventChannel.StreamHandler {

    private val main = Handler(Looper.getMainLooper())
    private val nara = NaraEngine(activity.applicationContext)
    private val asr = FreococoAsr(activity.applicationContext)
    private val translator = OfflineTranslator(activity.applicationContext)

    private var eventSink: EventChannel.EventSink? = null
    private var asrId = 0
    private var pauseMs = 3100
    private var pendingAsrStartResult: MethodChannel.Result? = null

    fun attach(engine: FlutterEngine) {
        val messenger = engine.dartExecutor.binaryMessenger
        MethodChannel(messenger, METHOD_CHANNEL).setMethodCallHandler(this)
        EventChannel(messenger, EVENT_CHANNEL).setStreamHandler(this)
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    private fun emit(payload: Map<String, Any?>) {
        main.post { eventSink?.success(payload) }
    }

    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != REQ_MIC_PERMISSION) return false
        val pending = pendingAsrStartResult ?: return true
        pendingAsrStartResult = null
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        if (granted) {
            beginAsr(asrId)
            pending.success(true)
        } else {
            emit(
                mapOf(
                    "id" to asrId,
                    "type" to "asrError",
                    "message" to "မိုက်ခရိုဖုန်း အသုံးပြုခွင့် ပေးပါ။",
                ),
            )
            pending.success(false)
        }
        return true
    }

    private fun beginAsr(id: Int) {
        asr.start(
            pauseMs = pauseMs,
            onSpeech = { emit(mapOf("id" to id, "type" to "asrSpeech")) },
            onPartial = { text ->
                emit(mapOf("id" to id, "type" to "asrPartial", "text" to text))
            },
            onFinal = { text ->
                emit(mapOf("id" to id, "type" to "asrFinal", "text" to text))
            },
            onError = { message ->
                emit(mapOf("id" to id, "type" to "asrError", "message" to message))
            },
        )
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getStatus" -> {
                translator.getDownloadedMlKitPacks { mlKitPacks ->
                    result.success(
                        mapOf(
                            "asrAvailable" to asr.isAvailable(),
                            "voices" to nara.listVoices(),
                            "selectedVoice" to nara.getSelectedVoiceId(),
                            "translatorReady" to translator.isReady(),
                            "translatorBytes" to translator.downloadSizeBytes(),
                            "mlKitPacks" to mlKitPacks,
                        ),
                    )
                }
            }

            "downloadVoice" -> {
                val id = call.argument<String>("id") ?: return result.success(false)
                nara.downloadVoice(
                    id = id,
                    onProgress = { pct ->
                        emit(
                            mapOf(
                                "type" to "voiceProgress",
                                "id" to id,
                                "percent" to pct,
                                "done" to false,
                            ),
                        )
                    },
                    onDone = { err ->
                        emit(
                            mapOf(
                                "type" to "voiceProgress",
                                "id" to id,
                                "percent" to if (err == null) 100 else 0,
                                "done" to true,
                                "error" to err,
                            ),
                        )
                    },
                )
                result.success(true)
            }

            "cancelVoiceDownload" -> {
                nara.cancelDownload()
                result.success(true)
            }

            "selectVoice" -> {
                val id = call.argument<String>("id") ?: return result.success(false)
                result.success(nara.selectVoice(id))
            }

            "deleteVoice" -> {
                val id = call.argument<String>("id") ?: return result.success(false)
                result.success(nara.deleteVoice(id))
            }

            "speakBurmese" -> {
                val text = call.argument<String>("text") ?: ""
                val speed = call.argument<Double>("speed") ?: 1.0
                nara.speak(text, speed) { err ->
                    if (err == null) {
                        result.success(true)
                    } else {
                        result.success(false)
                    }
                }
            }

            "stopBurmeseSpeech" -> {
                nara.stop()
                result.success(true)
            }

            "startBurmeseAsr" -> {
                asrId = call.argument<Int>("id") ?: 0
                pauseMs = call.argument<Int>("pauseMs")?.coerceIn(2200, 4000) ?: 3100
                if (!asr.isAvailable()) {
                    result.success(false)
                    return
                }
                if (asr.hasMicPermission()) {
                    beginAsr(asrId)
                    result.success(true)
                } else {
                    pendingAsrStartResult = result
                    activity.requestPermissions(
                        arrayOf(Manifest.permission.RECORD_AUDIO),
                        REQ_MIC_PERMISSION,
                    )
                }
            }

            "stopBurmeseAsr" -> {
                asr.stop()
                result.success(true)
            }

            "cancelBurmeseAsr" -> {
                pendingAsrStartResult?.success(false)
                pendingAsrStartResult = null
                asr.cancel()
                result.success(true)
            }

            "downloadTranslator" -> {
                translator.downloadBaseModel(
                    onProgress = { pct, stage ->
                        emit(
                            mapOf(
                                "type" to "translatorProgress",
                                "percent" to pct,
                                "stage" to stage,
                                "done" to false,
                            ),
                        )
                    },
                    onDone = { err ->
                        emit(
                            mapOf(
                                "type" to "translatorProgress",
                                "percent" to if (err == null) 100 else 0,
                                "stage" to if (err == null) "done" else "error",
                                "done" to true,
                                "error" to err,
                            ),
                        )
                    },
                )
                result.success(true)
            }

            "cancelTranslatorDownload" -> {
                translator.cancelDownload()
                result.success(true)
            }

            "deleteTranslator" -> {
                translator.deleteBaseModel { ok -> result.success(ok) }
            }

            "downloadMlKitPack" -> {
                val langCode = call.argument<String>("langCode") ?: return result.success("missing")
                translator.downloadMlKitPack(langCode) { err ->
                    result.success(err)
                }
            }

            "deleteMlKitPack" -> {
                val langCode = call.argument<String>("langCode") ?: return result.success(false)
                translator.deleteMlKitPack(langCode) { ok ->
                    result.success(ok)
                }
            }

            "translateOffline" -> {
                val text = call.argument<String>("text") ?: ""
                val from = call.argument<String>("from") ?: "en"
                val to = call.argument<String>("to") ?: "my"
                translator.translate(text, from, to) { translated, pivot, err ->
                    if (err == null) {
                        result.success(mapOf("ok" to true, "text" to (translated ?: ""), "pivot" to pivot))
                    } else {
                        result.success(mapOf("ok" to false, "error" to err))
                    }
                }
            }

            else -> result.notImplemented()
        }
    }

    fun trim() = translator.trim()

    fun dispose() {
        nara.close()
        asr.close()
        translator.close()
    }

    companion object {
        const val METHOD_CHANNEL = "sakar/offline_ai"
        const val EVENT_CHANNEL = "sakar/offline_ai_events"
        private const val REQ_MIC_PERMISSION = 4912
    }
}
