package com.sakar.sakar.offline

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

// Never substitute the default (potentially remote) recognizer or a network voice.
class LocalSpeech(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "sakar/device_voice")
    private val main = Handler(Looper.getMainLooper())
    private var mic: SpeechRecognizer? = null
    private var permission: Pair<MethodCall, MethodChannel.Result>? = null
    private var engine: TextToSpeech? = null
    private var ready = false
    private var pending: MethodChannel.Result? = null
    private var serial = 0L
    private var play: (() -> Unit)? = null
    private val audioManager by lazy {
        activity.applicationContext.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    }
    private val mutedStreams = mutableSetOf<Int>()
    private var pendingUnmute: Runnable? = null

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "listen" -> listen(call, result)
                "cancel" -> { cancel(); result.success(null) }
                "speak" -> speak(call, result)
                "stop" -> { stop(); result.success(null) }
                "muteBeep" -> {
                    val muted = call.argument<Boolean>("muted") ?: false
                    val immediate = call.argument<Boolean>("immediate") ?: false
                    setBeepMuted(muted, immediate)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun setBeepMuted(muted: Boolean, immediate: Boolean = false) {
        val action = Runnable {
            pendingUnmute?.let { main.removeCallbacks(it) }
            pendingUnmute = null
            if (muted) {
                for (stream in listOf(AudioManager.STREAM_MUSIC, AudioManager.STREAM_SYSTEM)) {
                    runCatching {
                        if (!mutedStreams.contains(stream) && !audioManager.isStreamMute(stream)) {
                            audioManager.adjustStreamVolume(stream, AudioManager.ADJUST_MUTE, 0)
                            mutedStreams.add(stream)
                        }
                    }
                }
            } else if (immediate) {
                restoreBeepNow()
            } else {
                val r = Runnable {
                    pendingUnmute = null
                    restoreBeepNow()
                }
                pendingUnmute = r
                main.postDelayed(r, 280L)
            }
        }
        if (Looper.myLooper() == Looper.getMainLooper()) action.run()
        else main.post(action)
    }

    private fun restoreBeepNow() {
        for (stream in mutedStreams.toList()) {
            runCatching {
                audioManager.adjustStreamVolume(stream, AudioManager.ADJUST_UNMUTE, 0)
            }
        }
        mutedStreams.clear()
    }

    fun restoreBeep() {
        val action = Runnable {
            pendingUnmute?.let { main.removeCallbacks(it) }
            pendingUnmute = null
            restoreBeepNow()
        }
        if (Looper.myLooper() == Looper.getMainLooper()) action.run()
        else main.post(action)
    }

    fun permissionResult(granted: Boolean) {
        val pair = permission ?: return
        permission = null
        if (granted) listen(pair.first, pair.second)
        else pair.second.error("permission", "Microphone denied", null)
    }

    private fun cancel() {
        permission?.second?.success(false)
        permission = null
        val old = mic
        mic = null
        runCatching { old?.cancel() }
        runCatching { old?.destroy() }
    }

    private fun listen(call: MethodCall, result: MethodChannel.Result) {
        cancel()
        if (Build.VERSION.SDK_INT < 31) {
            result.error("unsupported_android", "Android 12 required", null)
            return
        }
        if (!SpeechRecognizer.isOnDeviceRecognitionAvailable(activity)) {
            result.error("unsupported_engine", "No local recognizer", null)
            return
        }
        if (activity.checkSelfPermission(android.Manifest.permission.RECORD_AUDIO) != 0) {
            permission = call to result
            activity.requestPermissions(arrayOf(android.Manifest.permission.RECORD_AUDIO), 5821)
            return
        }
        val id = call.argument<Int>("id")
        val started = runCatching {
            val recognizer = SpeechRecognizer.createOnDeviceSpeechRecognizer(activity)
            mic = recognizer
            fun emit(kind: String, value: String = "") {
                if (mic !== recognizer) return
                channel.invokeMethod(kind, mapOf("id" to id, "value" to value))
                if (kind == "final" || kind == "error") cancel()
            }
            recognizer.setRecognitionListener(object : RecognitionListener {
                fun words(data: Bundle?) = data?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull().orEmpty()
                override fun onReadyForSpeech(params: Bundle?) {}
                override fun onBeginningOfSpeech() = emit("speech")
                override fun onRmsChanged(rmsdB: Float) {}
                override fun onBufferReceived(buffer: ByteArray?) {}
                override fun onEndOfSpeech() {}
                override fun onEvent(eventType: Int, params: Bundle?) {}
                override fun onPartialResults(data: Bundle?) = emit("partial", words(data))
                override fun onResults(data: Bundle?) = emit("final", words(data))
                override fun onError(error: Int) = emit("error", when (error) {
                    6, 7 -> "no_match"
                    9 -> "permission"
                    12 -> "language_not_supported"
                    13 -> "language_unavailable"
                    else -> "recognition"
                })
            })
            recognizer.startListening(Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, call.argument<String>("locale"))
                putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
                putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS,
                    call.argument<Int>("pauseMs")?.toLong()?.coerceIn(2000L, 4000L) ?: 2700L)
            })
        }.isSuccess
        if (!started) cancel()
        result.success(started)
    }

    private fun finish(id: String?, ok: Boolean) {
        if (id != serial.toString()) return
        val result = pending
        pending = null
        play = null
        result?.success(ok)
    }

    private fun stop() {
        finish(serial.toString(), false)
        serial++
        runCatching { engine?.stop() }
    }

    private fun speak(call: MethodCall, result: MethodChannel.Result) {
        restoreBeep()
        stop()
        pending = result
        val id = serial.toString()
        play = {
            val accepted = runCatching {
                val tts = checkNotNull(engine)
                val locale = Locale.forLanguageTag(call.argument<String>("locale")!!)
                val voice = tts.voices.filter {
                    it.locale.language == locale.language && !it.isNetworkConnectionRequired &&
                        "notInstalled" !in it.features &&
                        (locale.language != "zh" || it.locale.country == "CN")
                }.maxByOrNull { if (it.locale == locale) 1 else 0 }
                check(tts.setVoice(checkNotNull(voice)) == TextToSpeech.SUCCESS)
                check(tts.voice?.name == voice.name && tts.voice?.isNetworkConnectionRequired == false)
                tts.setSpeechRate(call.argument<Double>("speed")!!.toFloat())
                tts.speak(call.argument<String>("text")!!, TextToSpeech.QUEUE_FLUSH, null, id) == TextToSpeech.SUCCESS
            }.getOrDefault(false)
            if (!accepted) finish(id, false)
        }
        if (ready) play?.invoke()
        else if (engine == null) {
            try {
                engine = TextToSpeech(activity.applicationContext) { status ->
                    main.post {
                        val tts = engine ?: return@post
                        if (status != TextToSpeech.SUCCESS) {
                            finish(serial.toString(), false)
                            engine = null
                            tts.shutdown()
                        } else {
                            tts.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                                override fun onStart(key: String?) {}
                                override fun onDone(key: String?) { main.post { finish(key, true) } }
                                override fun onError(key: String?) { main.post { finish(key, false) } }
                                override fun onStop(key: String?, interrupted: Boolean) { onError(key) }
                            })
                            ready = true
                            play?.invoke()
                        }
                    }
                }
            } catch (_: Exception) { finish(id, false) }
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        restoreBeep()
        cancel()
        stop()
        engine?.shutdown()
        engine = null
    }
}
