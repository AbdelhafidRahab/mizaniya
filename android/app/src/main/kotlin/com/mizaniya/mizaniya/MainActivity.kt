package com.mizaniya.mizaniya

import android.app.Activity
import android.content.Intent
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val fileSaverChannel = "com.mizaniya.mizaniya/file_saver"
    private val securityChannel = "com.mizaniya.mizaniya/security"
    private val createDocumentRequestCode = 4102
    private var pendingResult: MethodChannel.Result? = null
    private var pendingContent: ByteArray? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, securityChannel)
            .setMethodCallHandler { call, result ->
                if (call.method != "setSecureFlag") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val enabled = call.argument<Boolean>("enabled") ?: false
                runOnUiThread {
                    if (enabled) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    }
                    result.success(true)
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, fileSaverChannel)
            .setMethodCallHandler { call, result ->
                if (call.method != "saveFile") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                if (pendingResult != null) {
                    result.error("BUSY", "A save dialog is already open.", null)
                    return@setMethodCallHandler
                }

                val fileName = call.argument<String>("fileName") ?: "mizaniya_backup.json"
                val mimeType = call.argument<String>("mimeType") ?: "application/json"
                val content = call.argument<String>("content")

                if (content == null) {
                    result.error("INVALID_ARGS", "Missing file content.", null)
                    return@setMethodCallHandler
                }

                pendingResult = result
                pendingContent = content.toByteArray(Charsets.UTF_8)

                val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "*/*"
                    putExtra(
                        Intent.EXTRA_MIME_TYPES,
                        arrayOf(mimeType, "text/plain", "application/octet-stream"),
                    )
                    putExtra(Intent.EXTRA_TITLE, fileName)
                }

                try {
                    @Suppress("DEPRECATION")
                    startActivityForResult(intent, createDocumentRequestCode)
                } catch (e: Exception) {
                    pendingResult = null
                    pendingContent = null
                    result.error("LAUNCH_FAILED", e.message, null)
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)

        if (requestCode != createDocumentRequestCode) return

        val result = pendingResult ?: return
        val bytes = pendingContent
        pendingResult = null
        pendingContent = null

        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null || bytes == null) {
            result.success(false)
            return
        }

        try {
            contentResolver.openOutputStream(uri)?.use { stream ->
                stream.write(bytes)
                stream.flush()
            } ?: throw IllegalStateException("Could not open output stream.")
            result.success(true)
        } catch (e: Exception) {
            result.error("WRITE_FAILED", e.message, null)
        }
    }
}
