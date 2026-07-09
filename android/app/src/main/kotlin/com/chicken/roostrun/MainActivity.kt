package com.chicken.roostrun

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// Dependency-free WebView file upload bridge.
//
// The site's <input type="file"> triggers WebViewFlutter's file
// selector callback, which hops here over a MethodChannel and returns
// the picked content:// URIs back to Dart. Keeping this in the host
// activity means the app does NOT pull in file_picker (see
// .cursor/rules/gray_part_pitfalls.md §1 — file_picker 10+ is Kotlin-
// only and breaks the Kotlin Gradle Plugin wiring for Flutter).
class MainActivity : FlutterActivity() {
    // Must match the channel name in lib/curtain/portal_screen.dart —
    // both sides fingerprint together.
    private val uploadChannel = "roost_run/upload"
    private val pickRequestCode = 0x5F2A
    private var pendingResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, uploadChannel)
            .setMethodCallHandler { call, result ->
                if (call.method == "pick") {
                    val multiple = call.argument<Boolean>("multiple") ?: false
                    val mimes = call.argument<List<String>>("mimeTypes") ?: emptyList()
                    launchChooser(multiple, mimes, result)
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun launchChooser(
        multiple: Boolean,
        mimes: List<String>,
        result: MethodChannel.Result,
    ) {
        // Any earlier request that was never resolved gets closed out
        // with an empty pick so the WebView is not left waiting.
        pendingResult?.success(emptyList<String>())
        pendingResult = result

        val validMimes = mimes.filter { it.contains("/") }
        val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, multiple)
            when {
                validMimes.isEmpty() -> type = "*/*"
                validMimes.size == 1 -> type = validMimes[0]
                else -> {
                    type = "*/*"
                    putExtra(Intent.EXTRA_MIME_TYPES, validMimes.toTypedArray())
                }
            }
        }

        try {
            startActivityForResult(Intent.createChooser(intent, null), pickRequestCode)
        } catch (e: Exception) {
            pendingResult = null
            result.success(emptyList<String>())
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != pickRequestCode) return

        val awaiting = pendingResult
        pendingResult = null
        if (awaiting == null) return

        if (resultCode != Activity.RESULT_OK || data == null) {
            awaiting.success(emptyList<String>())
            return
        }

        val uris = ArrayList<String>()
        val clip = data.clipData
        if (clip != null) {
            for (i in 0 until clip.itemCount) {
                uris.add(clip.getItemAt(i).uri.toString())
            }
        } else {
            data.data?.let { uris.add(it.toString()) }
        }
        awaiting.success(uris)
    }
}
