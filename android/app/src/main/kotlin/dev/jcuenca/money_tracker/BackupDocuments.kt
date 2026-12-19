package dev.jcuenca.money_tracker

import android.app.Activity
import android.content.Intent
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import kotlin.concurrent.thread

internal class BackupDocuments(private val activity: Activity) {
    private var pending: MethodChannel.Result? = null
    private var bytesToSave: ByteArray? = null

    fun register(channel: MethodChannel) {
        channel.setMethodCallHandler { call, result ->
            if (pending != null) {
                result.error("busy", "A document operation is already running.", null)
                return@setMethodCallHandler
            }
            val intent = when (call.method) {
                "open" -> Intent(Intent.ACTION_OPEN_DOCUMENT).setType("*/*")
                "save" -> {
                    val bytes = call.argument<ByteArray>("bytes")
                    if (bytes == null) {
                        result.error("invalid", "No export data.", null)
                        return@setMethodCallHandler
                    }
                    bytesToSave = bytes
                    Intent(Intent.ACTION_CREATE_DOCUMENT)
                        .setType(call.argument<String>("mime") ?: "application/octet-stream")
                        .putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
                }
                else -> {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
            }
            pending = result
            try {
                activity.startActivityForResult(intent.addCategory(Intent.CATEGORY_OPENABLE), REQUEST)
            } catch (_: Exception) {
                finish(null, failed = true)
            }
        }
    }

    fun receive(request: Int, code: Int, intent: Intent?): Boolean {
        if (request != REQUEST) return false
        val uri = intent?.data
        if (code != Activity.RESULT_OK || uri == null) {
            finish(null)
            return true
        }
        val export = bytesToSave
        thread {
            try {
                val resolver = activity.contentResolver
                val value = if (export != null) {
                    checkNotNull(resolver.openOutputStream(uri, "wt"))
                        .use { it.write(export) }
                    true
                } else {
                    checkNotNull(resolver.openInputStream(uri)).use { input ->
                        val output = ByteArrayOutputStream()
                        val buffer = ByteArray(8192)
                        while (true) {
                            val count = input.read(buffer)
                            if (count < 0) break
                            require(output.size() + count <= MAX_BACKUP_BYTES)
                            output.write(buffer, 0, count)
                        }
                        output.toByteArray()
                    }
                }
                activity.runOnUiThread { finish(value) }
            } catch (_: Exception) {
                activity.runOnUiThread { finish(null, failed = true) }
            }
        }
        return true
    }

    private fun finish(value: Any?, failed: Boolean = false) {
        val result = pending
        pending = null
        bytesToSave = null
        if (failed) result?.error("document_io", "Could not read or write the document.", null)
        else result?.success(value)
    }

    private companion object {
        const val REQUEST = 31821
        const val MAX_BACKUP_BYTES = 16 * 1024 * 1024
    }
}
