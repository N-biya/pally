package com.parchi.app

import android.content.Context
import android.media.MediaRecorder
import android.os.Build
import android.os.SystemClock
import java.io.File
import java.util.UUID

/**
 * In-app voice note recording (CAP-05). Records mono speech into the
 * app-private `cache/capture/` folder under a random name: Opus in OGG on
 * Android 10+ (accepted by every AI provider), AAC before that. Nothing
 * leaves the device until Dart turns the file into a draft.
 */
class VoiceRecorder(private val context: Context) {
    private var recorder: MediaRecorder? = null
    private var file: File? = null
    private var mime = ""
    private var startedAt = 0L
    private var maxed = false

    val isRecording get() = recorder != null

    /** Starts a new recording (dropping any unfinished one); false on failure. */
    fun start(): Boolean {
        cancel()
        val ogg = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q
        val dir = File(context.cacheDir, "capture").apply { mkdirs() }
        val out = File(dir, "${UUID.randomUUID()}.${if (ogg) "ogg" else "aac"}")
        val r = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            MediaRecorder(context)
        } else {
            @Suppress("DEPRECATION")
            MediaRecorder()
        }
        try {
            r.setAudioSource(MediaRecorder.AudioSource.MIC)
            if (ogg) {
                r.setOutputFormat(MediaRecorder.OutputFormat.OGG)
                r.setAudioEncoder(MediaRecorder.AudioEncoder.OPUS)
            } else {
                r.setOutputFormat(MediaRecorder.OutputFormat.AAC_ADTS)
                r.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            }
            r.setAudioChannels(1)
            r.setAudioSamplingRate(16_000)
            r.setAudioEncodingBitRate(24_000)
            r.setMaxDuration(MAX_MS.toInt())
            r.setOnInfoListener { _, what, _ ->
                if (what == MediaRecorder.MEDIA_RECORDER_INFO_MAX_DURATION_REACHED) maxed = true
            }
            r.setOutputFile(out.absolutePath)
            r.prepare()
            r.start()
        } catch (e: Exception) {
            r.release()
            out.delete()
            return false
        }
        recorder = r
        file = out
        mime = if (ogg) "audio/ogg" else "audio/aac"
        startedAt = SystemClock.elapsedRealtime()
        maxed = false
        return true
    }

    /** Loudness since the last call, 0–32767 (for the level meter). */
    fun level(): Int = try {
        recorder?.maxAmplitude ?: 0
    } catch (e: Exception) {
        0
    }

    /** Finishes the recording; null if it failed or was under a second. */
    fun stop(): Map<String, Any?>? {
        val r = recorder ?: return null
        val out = file
        recorder = null
        file = null
        val ms = minOf(SystemClock.elapsedRealtime() - startedAt, MAX_MS)
        val ok = try {
            if (!maxed) r.stop()
            true
        } catch (e: RuntimeException) {
            false // stop() right after start() has no audio
        } finally {
            r.release()
        }
        if (!ok || out == null || ms < MIN_MS || !out.exists()) {
            out?.delete()
            return null
        }
        return mapOf(
            "path" to out.absolutePath,
            "mime" to mime,
            "kind" to "audio",
            "bytes" to out.length(),
            "durationMs" to ms,
        )
    }

    /** Stops and deletes an unfinished recording. */
    fun cancel() {
        val r = recorder ?: return
        recorder = null
        try {
            if (!maxed) r.stop()
        } catch (e: RuntimeException) {
            // nothing recorded yet
        } finally {
            r.release()
        }
        file?.delete()
        file = null
    }

    companion object {
        const val MAX_MS = 3L * 60 * 1000
        private const val MIN_MS = 1000L
    }
}
