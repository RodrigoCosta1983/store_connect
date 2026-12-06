package com.storeeconnect.app

import android.app.Activity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Text-only, single request channel. Native implementation exists only in HML. */
class ProductCodeScannerChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "store_connect/product_code_scanner")
    private var pending: MethodChannel.Result? = null
    private var closed = false
    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method != "scanCode128") {
                result.notImplemented()
            } else if (closed || (BuildConfig.FLAVOR != "hml" && (BuildConfig.FLAVOR != "prod" || call.argument<String>("storeId") !in setOf("MKbZSI6ncHYZAEmFvCv9", "yeq1EoG6PNUseAEojwa8")))) {
                result.error("SCANNER_UNAVAILABLE", "Scanner unavailable", null)
            } else if (pending != null) {
                result.error("SCAN_BUSY", "Scan already active", null)
            } else {
                pending = result
                try {
                    ProductCodeScannerPlatform.scan(activity,
                        { value -> complete(result, value, null) },
                        { error -> complete(result, null, error) })
                } catch (_: Exception) { complete(result, null, "SCAN_FAILED") }
            }
        }
    }
    private fun complete(expected: MethodChannel.Result, code: String?, error: String?) {
        if (pending !== expected) return
        pending = null
        if (error == null) expected.success(code) else expected.error(error, "Scanner unavailable", null)
    }
    fun close() {
        closed = true
        channel.setMethodCallHandler(null)
        pending?.let { complete(it, null, null) }
    }
}
