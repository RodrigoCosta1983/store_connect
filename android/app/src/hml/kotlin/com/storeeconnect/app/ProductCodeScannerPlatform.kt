package com.storeeconnect.app

import android.app.Activity
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import com.google.mlkit.common.MlKitException
import com.google.mlkit.vision.barcode.common.Barcode
import com.google.mlkit.vision.codescanner.GmsBarcodeScannerOptions
import com.google.mlkit.vision.codescanner.GmsBarcodeScanning

object ProductCodeScannerPlatform {
    fun scan(activity: Activity, success: (String?) -> Unit, failure: (String) -> Unit) {
        if (GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(activity) != ConnectionResult.SUCCESS) {
            failure("PLAY_SERVICES_UNAVAILABLE")
            return
        }
        val options = GmsBarcodeScannerOptions.Builder()
            .setBarcodeFormats(Barcode.FORMAT_CODE_128, Barcode.FORMAT_QR_CODE, Barcode.FORMAT_EAN_13, Barcode.FORMAT_EAN_8, Barcode.FORMAT_UPC_A, Barcode.FORMAT_UPC_E)
            .enableAutoZoom()
            .build()
        GmsBarcodeScanning.getClient(activity, options).startScan()
            .addOnSuccessListener { code ->
                if (code.format in setOf(Barcode.FORMAT_CODE_128, Barcode.FORMAT_QR_CODE, Barcode.FORMAT_EAN_13, Barcode.FORMAT_EAN_8, Barcode.FORMAT_UPC_A, Barcode.FORMAT_UPC_E) && !code.rawValue.isNullOrBlank()) success(code.rawValue)
                else failure("INVALID_CODE")
            }
            .addOnCanceledListener { success(null) }
            .addOnFailureListener { error ->
                // Public ML Kit scanner error codes: 200 module, 201 cancel,
                // 202 Play services camera permission, 204 busy, 207 old GMS.
                when ((error as? MlKitException)?.errorCode) {
                    200 -> failure("SCANNER_UNAVAILABLE")
                    201 -> success(null)
                    202 -> failure("CAMERA_PERMISSION")
                    204 -> failure("SCAN_BUSY")
                    207 -> failure("PLAY_SERVICES_UNAVAILABLE")
                    else -> failure("SCAN_FAILED")
                }
            }
    }
}
