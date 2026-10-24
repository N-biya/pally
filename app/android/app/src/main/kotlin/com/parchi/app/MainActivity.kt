package com.parchi.app

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Bundle
import android.provider.OpenableColumns
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID

/**
 * Share intake, audio picking and voice recording (CAP-01/05, SEC §7) on
 * `parchi/intake`.
 *
 * Shared text is passed through; shared files are checked (MIME
 * allow-list, size, audio duration) and copied into the app-private
 * `cache/capture/` folder under a random name — the sender's file name is
 * never used. Dart re-validates everything it receives.
 */
class MainActivity : FlutterFragmentActivity() {
    private var channel: MethodChannel? = null
    private var pendingShare: Map<String, Any?>? = null
    private var pickResult: MethodChannel.Result? = null
    private var micResult: MethodChannel.Result? = null
    private val voice by lazy { VoiceRecorder(applicationContext) }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // A recreated activity (rotation) must not re-import the same share.
        if (savedInstanceState == null) pendingShare = readShare(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Screen privacy (SET-05, SEC §7): hide content from recents and
        // screenshots while the seller's toggle or the app lock is on.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WINDOW_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "setSecure") {
                    if (call.arguments == true) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    }
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
        // Home screen widget content (V2-F); Dart sends it after changes.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WIDGET_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "update" -> TodayWidget.save(applicationContext, call.arguments as? Map<*, *>)
                    "clear" -> TodayWidget.save(applicationContext, null)
                    else -> return@setMethodCallHandler result.notImplemented()
                }
                result.success(null)
            }
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "initialShare" -> {
                        result.success(pendingShare)
                        pendingShare = null
                    }
                    "pickAudio" -> pickAudio(result)
                    "openWhatsApp" -> {
                        val url = call.argument<String>("url")
                        val pkg = call.argument<String>("package")
                        result.success(
                            url != null && pkg != null &&
                                WhatsAppLauncher.open(this@MainActivity, url, pkg),
                        )
                    }
                    "installedApps" -> result.success(
                        call.argument<List<String>>("packages").orEmpty()
                            .filter { WhatsAppLauncher.isInstalled(this@MainActivity, it) },
                    )
                    "recordStart" -> recordStart(result)
                    "recordLevel" -> result.success(voice.level())
                    "recordStop" -> result.success(voice.stop())
                    "recordCancel" -> {
                        voice.cancel()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val share = readShare(intent) ?: return
        val ch = channel
        if (ch == null) pendingShare = share else ch.invokeMethod("share", share)
    }

    /** "started" | "denied" | "failed"; asks for the microphone once. */
    private fun recordStart(result: MethodChannel.Result) {
        if (micResult != null) {
            result.error("busy", null, null)
            return
        }
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            result.success(if (voice.start()) "started" else "failed")
            return
        }
        micResult = result
        requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), REQ_MIC)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQ_MIC) return
        val result = micResult ?: return
        micResult = null
        val granted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
        result.success(
            when {
                !granted -> "denied"
                voice.start() -> "started"
                else -> "failed"
            },
        )
    }

    override fun onDestroy() {
        voice.cancel()
        super.onDestroy()
    }

    private fun pickAudio(result: MethodChannel.Result) {
        if (pickResult != null) {
            result.error("busy", null, null)
            return
        }
        pickResult = result
        startPicker()
    }

    @Suppress("DEPRECATION")
    private fun startPicker() {
        val pick = Intent(Intent.ACTION_OPEN_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType("audio/*")
        startActivityForResult(pick, PICK_AUDIO)
    }

    @Deprecated("FlutterActivity has no Activity Result API")
    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != PICK_AUDIO) return
        val result = pickResult ?: return
        pickResult = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        result.success(importFile(uri, null))
    }

    /** `{texts, files, rejected}` for SEND / SEND_MULTIPLE, else null. */
    private fun readShare(intent: Intent?): Map<String, Any?>? {
        if (intent == null) return null
        val action = intent.action
        if (action != Intent.ACTION_SEND && action != Intent.ACTION_SEND_MULTIPLE) return null

        val texts = mutableListOf<String>()
        intent.getStringExtra(Intent.EXTRA_TEXT)?.let { texts.add(it.take(MAX_TEXT_CHARS)) }
        intent.getCharSequenceArrayListExtra(Intent.EXTRA_TEXT)
            ?.take(MAX_TEXTS)
            ?.forEach { texts.add(it.toString().take(MAX_TEXT_CHARS)) }

        val uris = streamsOf(intent, action)

        val files = mutableListOf<Map<String, Any?>>()
        var rejected = 0
        for (uri in uris) {
            val file = importFile(uri, intent.type)
            if (file == null) rejected++ else files.add(file)
        }
        // Handled: don't import it again if the intent is redelivered.
        intent.action = null
        return mapOf("texts" to texts, "files" to files, "rejected" to rejected)
    }

    /** Shared file URIs (the typed getters need API 33; minSdk is lower). */
    @Suppress("DEPRECATION")
    private fun streamsOf(intent: Intent, action: String): List<Uri> {
        if (action == Intent.ACTION_SEND) {
            val one: Uri? = intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
            return if (one == null) emptyList() else listOf(one)
        }
        val many: ArrayList<Uri>? = intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)
        return many ?: emptyList()
    }

    /** Copies an allowed audio/image into cache/capture, or null. */
    private fun importFile(uri: Uri, fallbackType: String?): Map<String, Any?>? {
        val mime = (contentResolver.getType(uri) ?: fallbackType ?: return null).lowercase()
        val kind = when {
            mime.startsWith("audio/") -> "audio"
            mime.startsWith("image/") -> "image"
            else -> return null
        }
        val limit = if (kind == "audio") MAX_AUDIO_BYTES else MAX_IMAGE_BYTES
        val declared = sizeOf(uri)
        if (declared != null && declared > limit) return null

        val dir = File(cacheDir, "capture").apply { mkdirs() }
        val ext = when (mime) {
            "audio/ogg", "audio/opus" -> "ogg"
            "audio/mpeg" -> "mp3"
            "audio/mp4", "audio/aac", "audio/m4a", "audio/x-m4a" -> "m4a"
            "audio/wav", "audio/x-wav" -> "wav"
            "image/png" -> "png"
            "image/webp" -> "webp"
            else -> if (kind == "image") "jpg" else "audio"
        }
        val out = File(dir, "${UUID.randomUUID()}.$ext")
        val copied = try {
            contentResolver.openInputStream(uri)?.use { input ->
                out.outputStream().use { output -> copyLimited(input, output, limit) }
            }
        } catch (e: Exception) {
            null
        }
        if (copied == null) {
            out.delete()
            return null
        }

        var durationMs: Long? = null
        if (kind == "audio") {
            durationMs = durationOf(out)
            if (durationMs != null && durationMs > MAX_AUDIO_MS) {
                out.delete()
                return null
            }
        }
        return mapOf(
            "path" to out.absolutePath,
            "mime" to mime,
            "kind" to kind,
            "bytes" to copied,
            "durationMs" to durationMs,
        )
    }

    /** Copies at most [limit] bytes; null (too big) past that. */
    private fun copyLimited(
        input: java.io.InputStream,
        output: java.io.OutputStream,
        limit: Long,
    ): Long? {
        val buf = ByteArray(64 * 1024)
        var total = 0L
        while (true) {
            val n = input.read(buf)
            if (n < 0) break
            total += n
            if (total > limit) return null
            output.write(buf, 0, n)
        }
        return total
    }

    private fun sizeOf(uri: Uri): Long? = try {
        contentResolver.query(uri, arrayOf(OpenableColumns.SIZE), null, null, null)?.use { c ->
            if (c.moveToFirst() && !c.isNull(0)) c.getLong(0) else null
        }
    } catch (e: Exception) {
        null
    }

    private fun durationOf(file: File): Long? {
        val r = MediaMetadataRetriever()
        return try {
            r.setDataSource(file.absolutePath)
            r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull()
        } catch (e: Exception) {
            null
        } finally {
            r.release()
        }
    }

    companion object {
        private const val CHANNEL = "parchi/intake"
        private const val WINDOW_CHANNEL = "parchi/window"
        private const val WIDGET_CHANNEL = "parchi/widget"
        private const val PICK_AUDIO = 4201
        private const val REQ_MIC = 4202
        // Mirrors maxSharedTextChars / maxSharedTexts in intake_channel.dart.
        private const val MAX_TEXT_CHARS = 20_000
        private const val MAX_TEXTS = 20
        private const val MAX_AUDIO_BYTES = 5L * 1024 * 1024
        private const val MAX_IMAGE_BYTES = 15L * 1024 * 1024
        private const val MAX_AUDIO_MS = 3L * 60 * 1000
    }
}
