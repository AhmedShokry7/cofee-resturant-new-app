package com.example.admin_app

import android.app.ActivityManager
import android.os.BatteryManager
import android.os.Build
import android.os.Debug
import android.os.PowerManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "admin/device_ai")
            .setMethodCallHandler { call, result ->
                if (call.method == "sample") {
                    val memory = Debug.MemoryInfo()
                    Debug.getMemoryInfo(memory)
                    val power = getSystemService(POWER_SERVICE) as PowerManager
                    val battery = getSystemService(BATTERY_SERVICE) as BatteryManager
                    val thermal = if (Build.VERSION.SDK_INT >= 29) {
                        power.currentThermalStatus
                    } else -1
                    result.success(mapOf(
                        "pss_kb" to memory.totalPss,
                        "native_heap_bytes" to Debug.getNativeHeapAllocatedSize(),
                        "java_heap_used_bytes" to (Runtime.getRuntime().totalMemory() - Runtime.getRuntime().freeMemory()),
                        "cpu_ms" to android.os.Process.getElapsedCpuTime(),
                        "threads" to Thread.getAllStackTraces().size,
                        "thermal_status" to thermal,
                        "battery_percent" to battery.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
                    ))
                    return@setMethodCallHandler
                }
                if (call.method != "budget") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val activity = getSystemService(ACTIVITY_SERVICE) as ActivityManager
                val memory = ActivityManager.MemoryInfo()
                activity.getMemoryInfo(memory)
                val power = getSystemService(POWER_SERVICE) as PowerManager
                val battery = getSystemService(BATTERY_SERVICE) as BatteryManager
                val capacity = battery.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
                val hot = Build.VERSION.SDK_INT >= 29 &&
                    power.currentThermalStatus >= PowerManager.THERMAL_STATUS_SEVERE
                result.success(mapOf(
                    "available" to (memory.availMem - memory.threshold).coerceAtLeast(0L),
                    "blocked" to (memory.lowMemory || hot || capacity in 0..10),
                    "saving" to power.isPowerSaveMode,
                    "storage" to noBackupFilesDir.usableSpace,
                    "directory" to noBackupFilesDir.absolutePath
                ))
            }
    }
}
