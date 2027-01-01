package com.example.new_coffee

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var notificationPermissionResult: MethodChannel.Result? = null
    private var requestingFirstLaunchPermissions = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        BrandShortcut.register(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NOTIFICATION_PERMISSION_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "request", "requestFirstLaunch" -> {
                        if (notificationPermissionResult != null) {
                            result.error("in_progress", "Permission request is already running", null)
                        } else {
                            notificationPermissionResult = result
                            requestingFirstLaunchPermissions = call.method == "requestFirstLaunch"
                            if (requestingFirstLaunchPermissions &&
                                checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) != PackageManager.PERMISSION_GRANTED &&
                                checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) != PackageManager.PERMISSION_GRANTED
                            ) {
                                requestPermissions(
                                    arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION),
                                    LOCATION_PERMISSION_REQUEST,
                                )
                            } else {
                                requestNotificationPermissionOrFinish()
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun requestNotificationPermissionOrFinish() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        ) {
            finishPermissionRequest(true)
        } else {
            requestPermissions(
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                NOTIFICATION_PERMISSION_REQUEST,
            )
        }
    }

    private fun finishPermissionRequest(granted: Boolean?) {
        notificationPermissionResult?.success(granted)
        notificationPermissionResult = null
        requestingFirstLaunchPermissions = false
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == LOCATION_PERMISSION_REQUEST && requestingFirstLaunchPermissions) {
            // A declined location request must not suppress notification consent.
            // Let Android finish closing the location sheet before opening the
            // next request; otherwise it can reject overlapping permission UI.
            Handler(Looper.getMainLooper()).postDelayed({
                if (requestingFirstLaunchPermissions && notificationPermissionResult != null) {
                    requestNotificationPermissionOrFinish()
                }
            }, 350)
        } else if (requestCode == NOTIFICATION_PERMISSION_REQUEST) {
            finishPermissionRequest(
                grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED,
            )
        }
    }

    override fun onDestroy() {
        finishPermissionRequest(null)
        super.onDestroy()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createNotificationChannel()
    }

    /**
     * Creates the channel the push notifications are shown in.
     *
     * Android 8 and later need a channel before a notification can be shown,
     * and the channel decides how loud it is and which screen it belongs to.
     * The id is the one the push message asks for and the one the manifest
     * names as the default, so a notification that arrives while the app is
     * closed lands in this channel instead of a fallback one.
     *
     * Creating a channel twice is harmless: the second call only updates it.
     */
    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        val channel = NotificationChannel(
            CHANNEL_ID,
            getString(R.string.app_name),
            // A picture rides only an expanded banner, and a banner that lands
            // straight in the shade is never expanded. High importance is what
            // puts the notification on the screen; which kinds reach the phone
            // at all stays the customer's switch in the app.
            NotificationManager.IMPORTANCE_HIGH,
        )
        channel.description = getString(R.string.notification_channel_description)
        manager.createNotificationChannel(channel)
    }

    companion object {
        const val CHANNEL_ID = "default_notification_channel"
        private const val NOTIFICATION_PERMISSION_CHANNEL = "new_coffee/notification_permission"
        private const val NOTIFICATION_PERMISSION_REQUEST = 42041
        private const val LOCATION_PERMISSION_REQUEST = 42042
    }
}
