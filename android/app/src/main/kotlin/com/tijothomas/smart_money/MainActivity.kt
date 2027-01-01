package com.tijothomas.smart_money

import android.content.ContentValues
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Extends FlutterFragmentActivity for local_auth biometrics and registers a
 * zero-permission Scoped Storage MediaStore writer for daily backups inside
 * `Documents/Smart Money/Backup/`.
 */
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.tijothomas.smart_money/documents_backup"
        ).setMethodCallHandler { call, result ->
            if (call.method == "saveToDocuments") {
                val folder = call.argument<String>("folder") ?: "Smart Money/Backup"
                val fileName = call.argument<String>("fileName") ?: "backup.json"
                val content = call.argument<String>("content") ?: ""
                val mimeType = call.argument<String>("mimeType") ?: "application/json"
                try {
                    val savedPath = writeDocumentFile(folder, fileName, content, mimeType)
                    result.success(savedPath)
                } catch (e: Exception) {
                    result.error("BACKUP_WRITE_FAILED", e.message, null)
                }
            } else {
                result.notImplemented()
            }
        }
    }

    private fun writeDocumentFile(
        folder: String,
        fileName: String,
        content: String,
        mimeType: String
    ): String {
        val bytes = content.toByteArray(Charsets.UTF_8)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val relativePath = "${Environment.DIRECTORY_DOCUMENTS}/$folder"
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
                put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
                put(MediaStore.MediaColumns.RELATIVE_PATH, relativePath)
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
            val collection = MediaStore.Files.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
            val uri = contentResolver.insert(collection, values)
                ?: throw IllegalStateException("MediaStore could not create backup file.")
            contentResolver.openOutputStream(uri)?.use { stream ->
                stream.write(bytes)
                stream.flush()
            } ?: throw IllegalStateException("Could not open backup output stream.")
            values.clear()
            values.put(MediaStore.MediaColumns.IS_PENDING, 0)
            contentResolver.update(uri, values, null, null)
            return "$relativePath/$fileName"
        } else {
            val baseDir = File(
                getExternalFilesDir(Environment.DIRECTORY_DOCUMENTS),
                folder
            )
            if (!baseDir.exists()) baseDir.mkdirs()
            val outFile = File(baseDir, fileName)
            outFile.writeBytes(bytes)
            return outFile.absolutePath
        }
    }
}
