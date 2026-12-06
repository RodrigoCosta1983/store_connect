package com.storeeconnect.app
import android.app.Activity
/** No scanner dependency or implementation in the production flavor. */
object ProductCodeScannerPlatform {
    fun scan(activity: Activity, success: (String?) -> Unit, failure: (String) -> Unit) {
        failure("SCANNER_UNAVAILABLE")
    }
}
