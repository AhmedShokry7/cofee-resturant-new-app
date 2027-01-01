package com.example.new_coffee

import android.content.Intent
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.drawable.Icon
import android.os.Build
import android.os.PersistableBundle
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.net.URL
import java.util.concurrent.Executors
import javax.net.ssl.HttpsURLConnection

/** Only the optional pinned shortcut is changed. Never prompt during a sync. */
internal object BrandShortcut {
    private const val ID = "customer.brand"
    private val worker = Executors.newSingleThreadExecutor()

    fun register(activity: MainActivity, messenger: BinaryMessenger) {
        MethodChannel(messenger, "customer/brand_shortcut").setMethodCallHandler { call, result ->
            if (Build.VERSION.SDK_INT < 26) {
                result.success(false)
                return@setMethodCallHandler
            }
            val manager = activity.getSystemService(ShortcutManager::class.java)
            val pin = call.method == "pin"
            if (call.method == "supported") {
                result.success(manager?.isRequestPinShortcutSupported == true)
                return@setMethodCallHandler
            }
            val name = call.argument<String>("name")?.trim().orEmpty()
            val url = call.argument<String>("image")?.trim().orEmpty()
            if (manager == null || name.isBlank() || (!pin && call.method != "sync")) {
                result.success(false)
                return@setMethodCallHandler
            }
            worker.execute {
                val ok = runCatching {
                    val existing = manager.pinnedShortcuts.firstOrNull { it.id == ID }
                    if (existing == null && !pin) return@runCatching false
                    val stamp = url.hashCode()
                    if (existing != null && existing.shortLabel?.toString() == name &&
                        existing.extras?.getInt("image") == stamp) return@runCatching true
                    val icon = if (url.isBlank()) Icon.createWithResource(activity, R.mipmap.launcher_icon)
                        else Icon.createWithBitmap(loadBitmap(url))
                    val launch = Intent(activity, MainActivity::class.java)
                        .setAction(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED)
                    val info = ShortcutInfo.Builder(activity, ID)
                        .setShortLabel(name).setLongLabel(name).setIcon(icon)
                        .setIntent(launch)
                        .setExtras(PersistableBundle().apply { putInt("image", stamp) })
                        .build()
                    if (existing != null) manager.updateShortcuts(listOf(info))
                    else manager.isRequestPinShortcutSupported &&
                        !activity.isFinishing && !activity.isDestroyed &&
                        manager.requestPinShortcut(info, null)
                }.getOrDefault(false)
                activity.runOnUiThread { result.success(ok) }
            }
        }
    }

    private fun loadBitmap(source: String): Bitmap {
        val url = URL(source)
        require(url.protocol == "https" && url.userInfo == null)
        val connection = url.openConnection() as HttpsURLConnection
        val bytes = try {
            connection.connectTimeout = 5000
            connection.readTimeout = 5000
            connection.instanceFollowRedirects = false
            require(connection.responseCode == 200)
            connection.inputStream.use { input ->
                val out = ByteArrayOutputStream()
                val buffer = ByteArray(8192)
                while (true) {
                    val count = input.read(buffer)
                    if (count < 0) break
                    require(out.size() + count <= 5 * 1024 * 1024)
                    out.write(buffer, 0, count)
                }
                out.toByteArray()
            }
        } finally {
            connection.disconnect()
        }
        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
        require(options.outWidth > 0 && options.outHeight > 0)
        options.inJustDecodeBounds = false
        while (maxOf(options.outWidth, options.outHeight) / options.inSampleSize.coerceAtLeast(1) > 384) {
            options.inSampleSize = options.inSampleSize.coerceAtLeast(1) * 2
        }
        val image = requireNotNull(BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options))
        val size = minOf(image.width, image.height)
        return Bitmap.createBitmap(image, (image.width - size) / 2, (image.height - size) / 2, size, size)
    }
}
