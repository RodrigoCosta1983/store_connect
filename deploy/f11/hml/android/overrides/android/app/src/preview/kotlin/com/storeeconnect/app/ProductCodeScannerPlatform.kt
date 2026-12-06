package com.storeeconnect.app
import android.app.Activity
/** Offline preview remains without camera integration. */
object ProductCodeScannerPlatform {
    fun scan(activity: Activity, success: (String?) -> Unit, failure: (String) -> Unit) {
        failure("SCANNER_UNAVAILABLE")
    }
}
