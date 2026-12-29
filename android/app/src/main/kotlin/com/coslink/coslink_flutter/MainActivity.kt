package com.coslink.coslink_flutter

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaMetadataRetriever
import android.provider.OpenableColumns
import android.net.Uri
import android.os.Bundle
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Flutter 宿主：提供 Keystore 加密会话存储、系统相册选图（本地压缩为 JPEG）、视频选择
 * 与外观偏好的 MethodChannel（`coslink/native`）。
 */
class MainActivity : FlutterActivity() {
    private var pendingPick: MethodChannel.Result? = null
    private var pendingVideoPick: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        pendingPick = null
        pendingVideoPick = null
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "pickImage" -> pickImage(result)
                "pickVideo" -> pickVideo(result)
                "readSession" -> result.success(readSession(call.argument<String>("origin").orEmpty()))
                "writeSession" -> result.success(
                    writeSession(
                        call.argument<String>("origin").orEmpty(),
                        call.argument<String>("access").orEmpty(),
                        call.argument<String>("refresh").orEmpty(),
                    ),
                )
                "clearSession" -> {
                    clearSession()
                    result.success(null)
                }
                "openUrl" -> result.success(openUrl(call.argument<String>("url").orEmpty()))
                "getThemeMode" -> result.success(prefs().getInt("theme_mode", 0))
                "setThemeMode" -> {
                    prefs().edit().putInt("theme_mode", (call.argument<Int>("mode") ?: 0).coerceIn(0, 2)).apply()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    // ---------- 外部链接（官方链接 / 地图） ----------

    private fun openUrl(url: String): Boolean {
        return try {
            val uri = Uri.parse(url)
            if (uri.scheme != "http" && uri.scheme != "https") return false
            startActivity(Intent(Intent.ACTION_VIEW, uri))
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun prefs() = getSharedPreferences("coslink_flutter_appearance", Context.MODE_PRIVATE)

    private fun authPrefs() = getSharedPreferences("coslink_flutter_auth", Context.MODE_PRIVATE)

    // ---------- 加密会话存储（AES/GCM，AAD 绑定 API origin，无明文回退） ----------

    private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey(KEY_ALIAS, null) as? SecretKey)?.let { return it }
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        generator.init(
            KeyGenParameterSpec.Builder(
                KEY_ALIAS,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .build(),
        )
        return generator.generateKey()
    }

    private fun readSession(origin: String): String? {
        val saved = authPrefs().getString("session", null) ?: return null
        return try {
            val bytes = Base64.decode(saved, Base64.NO_WRAP)
            require(bytes.size > 12)
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, bytes, 0, 12))
            cipher.updateAAD(origin.toByteArray(Charsets.UTF_8))
            val plain = cipher.doFinal(bytes, 12, bytes.size - 12)
            JSONObject(String(plain, Charsets.UTF_8)).toString()
        } catch (_: Exception) {
            clearSession()
            null
        }
    }

    private fun writeSession(origin: String, access: String, refresh: String): Boolean {
        if (access.isBlank() || refresh.isBlank()) return false
        return try {
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.ENCRYPT_MODE, key())
            cipher.updateAAD(origin.toByteArray(Charsets.UTF_8))
            val iv = cipher.iv
            check(iv.size == 12)
            val payload = JSONObject()
                .put("access", access)
                .put("refresh", refresh)
                .toString()
                .toByteArray(Charsets.UTF_8)
            val sealed = iv + cipher.doFinal(payload)
            authPrefs().edit()
                .putString("session", Base64.encodeToString(sealed, Base64.NO_WRAP))
                .commit()
        } catch (_: Exception) {
            clearSession()
            false
        }
    }

    private fun clearSession() {
        authPrefs().edit().remove("session").commit()
    }

    // ---------- 选择图片（与 Android 端 PhotoPicker 相同的本地压缩策略） ----------

    private fun pickImage(result: MethodChannel.Result) {
        if (pendingPick != null) {
            result.error("E_BUSY", "正在选择图片，请稍候", null)
            return
        }
        pendingPick = result
        try {
            val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "image/*"
            }
            @Suppress("DEPRECATION")
            startActivityForResult(Intent.createChooser(intent, "选择图片"), REQUEST_PICK)
        } catch (_: Exception) {
            pendingPick = null
            result.error("E_NO_PICKER", "设备没有可用的图片选择器", null)
        }
    }

    // ---------- 选择视频：仅复制到 cacheDir，内容与大小由仓库校验 ----------

    private fun pickVideo(result: MethodChannel.Result) {
        if (pendingVideoPick != null) {
            result.error("E_BUSY", "正在选择视频，请稍候", null)
            return
        }
        pendingVideoPick = result
        try {
            val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "video/*"
            }
            @Suppress("DEPRECATION")
            startActivityForResult(Intent.createChooser(intent, "选择视频"), REQUEST_PICK_VIDEO)
        } catch (_: Exception) {
            pendingVideoPick = null
            result.error("E_PICK_VIDEO", "设备没有可用的视频选择器", null)
        }
    }

    private fun copyVideo(uri: Uri): Map<String, Any?> {
        val resolver = contentResolver
        val mime = resolver.getType(uri).orEmpty()
        var displayName = ""
        resolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) {
                val index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (index >= 0) displayName = cursor.getString(index).orEmpty()
            }
        }
        val ext = when (mime) {
            "video/mp4" -> "mp4"
            "video/quicktime" -> "mov"
            "video/webm" -> "webm"
            else -> displayName.substringAfterLast('.', "").lowercase().ifEmpty { "mp4" }
        }
        if (displayName.isBlank()) displayName = "video.$ext"
        val file = File(cacheDir, "picked_video_${System.currentTimeMillis()}.$ext")
        var copied = 0
        try {
            resolver.openInputStream(uri)?.use { input ->
                FileOutputStream(file).use { output ->
                    val buffer = ByteArray(64 * 1024)
                    while (true) {
                        val read = input.read(buffer)
                        if (read < 0) break
                        copied += read
                        if (copied > MAX_VIDEO_BYTES) {
                            throw IllegalArgumentException("E_VIDEO_TOO_LARGE")
                        }
                        output.write(buffer, 0, read)
                    }
                }
            } ?: throw IllegalStateException("E_PICK_VIDEO")
            if (copied == 0) throw IllegalStateException("E_PICK_VIDEO")
        } catch (error: Exception) {
            file.delete()
            if (error is IllegalArgumentException) {
                throw IllegalArgumentException("视频不能超过 20MB")
            }
            throw error
        }
        return mapOf<String, Any?>(
            "path" to file.absolutePath,
            "filename" to displayName,
            "size_bytes" to copied,
            "duration_seconds" to readDuration(file),
        )
    }

    private fun readDuration(file: File): Int? {
        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(file.absolutePath)
            val millis = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull() ?: return null
            if (millis <= 0) null else ((millis + 500) / 1000).toInt()
        } catch (_: Exception) {
            null
        } finally {
            try {
                retriever.release()
            } catch (_: Exception) {
                // 忽略释放失败。
            }
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == REQUEST_PICK) {
            val pending = pendingPick
            pendingPick = null
            if (pending == null) return
            val uri: Uri? = data?.data
            if (resultCode != RESULT_OK || uri == null) {
                pending.success(null)
                return
            }
            Thread {
                try {
                    val bytes = encodeJpeg(uri)
                    runOnUiThread { pending.success(bytes) }
                } catch (_: Exception) {
                    runOnUiThread { pending.error("E_ENCODE", "无法读取照片，请换一张较小的图片", null) }
                }
            }.start()
            return
        }
        if (requestCode == REQUEST_PICK_VIDEO) {
            val pending = pendingVideoPick
            pendingVideoPick = null
            if (pending == null) return
            val uri: Uri? = data?.data
            if (resultCode != RESULT_OK || uri == null) {
                pending.success(null)
                return
            }
            Thread {
                try {
                    runOnUiThread { pending.success(copyVideo(uri)) }
                } catch (error: Exception) {
                    runOnUiThread { pending.error("E_PICK_VIDEO", error.message ?: "无法读取视频，请重试", null) }
                }
            }.start()
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun encodeJpeg(uri: Uri): ByteArray {
        val resolver = contentResolver
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, bounds) }
        require(bounds.outWidth > 0 && bounds.outHeight > 0)
        require(bounds.outWidth.toLong() * bounds.outHeight <= 60_000_000L)

        val options = BitmapFactory.Options()
        var sample = 1
        while (maxOf(bounds.outWidth, bounds.outHeight) / sample > 1800) sample *= 2
        options.inSampleSize = sample

        val bitmap: Bitmap = resolver.openInputStream(uri)?.use {
            BitmapFactory.decodeStream(it, null, options)
        } ?: error("image")
        try {
            val out = ByteArrayOutputStream()
            for (quality in intArrayOf(90, 75, 55)) {
                out.reset()
                check(bitmap.compress(Bitmap.CompressFormat.JPEG, quality, out))
                if (out.size() in 1..2_097_152) return out.toByteArray()
            }
            error("image too large")
        } finally {
            bitmap.recycle()
        }
    }

    override fun onDestroy() {
        val pending = pendingPick
        pendingPick = null
        val pendingVideo = pendingVideoPick
        pendingVideoPick = null
        try {
            pending?.success(null)
            pendingVideo?.success(null)
        } catch (_: Exception) {
            // 页面销毁时忽略回调失败。
        }
        super.onDestroy()
    }

    companion object {
        private const val CHANNEL = "coslink/native"
        private const val KEY_ALIAS = "coslink.flutter.session.v1"
        private const val REQUEST_PICK = 0x0C05
        private const val REQUEST_PICK_VIDEO = 0x0C06
        private const val MAX_VIDEO_BYTES = 20 * 1024 * 1024
    }
}
