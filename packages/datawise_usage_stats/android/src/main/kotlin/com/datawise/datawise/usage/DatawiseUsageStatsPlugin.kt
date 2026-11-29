package com.datawise.datawise.usage

import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodChannel

/**
 * Plugin Android DATAWISE untuk channel 'datawise/usage'.
 *
 * Karena terdaftar sebagai plugin (bukan channel buatan MainActivity), channel
 * ini ikut terpasang pada engine background yang dibuat WorkManager. Dengan
 * begitu pemeriksaan Data Limit Warning dapat membaca NetworkStats walaupun
 * aplikasi sedang ditutup.
 */
class DatawiseUsageStatsPlugin : FlutterPlugin {
    private var channel: MethodChannel? = null
    private var handler: UsageStatsHandler? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val usageHandler = UsageStatsHandler(binding.applicationContext)
        handler = usageHandler
        channel = MethodChannel(binding.binaryMessenger, "datawise/usage").also {
            it.setMethodCallHandler(usageHandler)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
        handler?.shutdown()
        handler = null
    }
}
