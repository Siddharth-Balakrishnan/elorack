package com.example.elorack

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Provides zero-permission Android Storage Access Framework (SAF) document
 * saving and JSON backup picking so exports write directly to user-accessible
 * storage (Downloads, Drive, etc.) instead of private app directories.
 */
class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "app.elorack/files"
        private const val REQ_SAVE_FILE = 4101
        private const val REQ_OPEN_JSON = 4102
        private const val REQ_PICK_IMAGE = 4103
        private const val REQ_PICK_PHOTO = 4104
    }

    private var pendingResult: MethodChannel.Result? = null
    private var pendingBytes: ByteArray? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveFile" -> {
                        val fileName = call.argument<String>("fileName") ?: "elorack_backup.json"
                        val mimeType = call.argument<String>("mimeType") ?: "application/octet-stream"
                        val content = call.argument<String>("content") ?: ""
                        if (pendingResult != null) {
                            result.error("BUSY", "Another file operation is in progress.", null)
                            return@setMethodCallHandler
                        }
                        pendingResult = result
                        pendingBytes = content.toByteArray(Charsets.UTF_8)
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = mimeType
                            putExtra(Intent.EXTRA_TITLE, fileName)
                        }
                        startActivityForResult(intent, REQ_SAVE_FILE)
                    }
                    "openJsonFile" -> {
                        if (pendingResult != null) {
                            result.error("BUSY", "Another file operation is in progress.", null)
                            return@setMethodCallHandler
                        }
                        pendingResult = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "application/json"
                        }
                        startActivityForResult(intent, REQ_OPEN_JSON)
                    }
                    "pickImageFile" -> {
                        if (pendingResult != null) {
                            result.error("BUSY", "Another file operation is in progress.", null)
                            return@setMethodCallHandler
                        }
                        pendingResult = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "image/*"
                        }
                        startActivityForResult(intent, REQ_PICK_IMAGE)
                    }
                    "pickPhotoFromGallery" -> {
                        if (pendingResult != null) {
                            result.error("BUSY", "Another file operation is in progress.", null)
                            return@setMethodCallHandler
                        }
                        pendingResult = result
                        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            Intent(MediaStore.ACTION_PICK_IMAGES).apply {
                                type = "image/*"
                            }
                        } else {
                            Intent(Intent.ACTION_PICK, MediaStore.Images.Media.EXTERNAL_CONTENT_URI)
                        }
                        startActivityForResult(intent, REQ_PICK_PHOTO)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        val callback = pendingResult ?: return
        pendingResult = null

        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            pendingBytes = null
            callback.success(null) // User cancelled
            return
        }

        val uri: Uri = data.data!!
        when (requestCode) {
            REQ_SAVE_FILE -> {
                val bytes = pendingBytes ?: ByteArray(0)
                pendingBytes = null
                try {
                    contentResolver.openOutputStream(uri)?.use { out ->
                        out.write(bytes)
                        out.flush()
                    }
                    callback.success(uri.toString())
                } catch (e: Exception) {
                    callback.error("WRITE_ERROR", e.localizedMessage ?: "Failed to save file.", null)
                }
            }
            REQ_OPEN_JSON -> {
                try {
                    val text = contentResolver.openInputStream(uri)?.bufferedReader(Charsets.UTF_8)?.use {
                        it.readText()
                    }
                    callback.success(text)
                } catch (e: Exception) {
                    callback.error("READ_ERROR", e.localizedMessage ?: "Failed to read file.", null)
                }
            }
            REQ_PICK_IMAGE, REQ_PICK_PHOTO -> {
                try {
                    var ext = "jpg"
                    contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
                        if (c.moveToFirst()) {
                            val name = c.getString(0) ?: ""
                            val dot = name.lastIndexOf('.')
                            if (dot > 0 && dot < name.length - 1) {
                                ext = name.substring(dot + 1).lowercase().take(5)
                            }
                        }
                    }
                    val tmpFile = File.createTempFile("elorack_scan_", ".$ext", cacheDir)
                    contentResolver.openInputStream(uri)?.use { input ->
                        tmpFile.outputStream().use { out ->
                            input.copyTo(out)
                        }
                    } ?: run {
                        tmpFile.delete()
                        callback.error("READ_ERROR", "Unable to open selected image.", null)
                        return
                    }
                    callback.success(tmpFile.absolutePath)
                } catch (e: Exception) {
                    callback.error("READ_ERROR", e.localizedMessage ?: "Failed to read image.", null)
                }
            }
            else -> callback.success(null)
        }
    }
}
