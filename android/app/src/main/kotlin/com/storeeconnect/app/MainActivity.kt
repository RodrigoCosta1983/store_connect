package com.storeeconnect.app

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterFragmentActivity() {
    private var goldenSky: GoldenSkyDelegate? = null
    private var productCodeScanner: ProductCodeScannerChannel? = null
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (BuildConfig.FLAVOR == "hml") {
            val type = Class.forName("com.storeeconnect.app.GoldenSkyHmlChannel")
            goldenSky = type.getConstructor(MainActivity::class.java, FlutterEngine::class.java)
                .newInstance(this, flutterEngine) as GoldenSkyDelegate
        }
        productCodeScanner = ProductCodeScannerChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "store_connect/firebase_environment")
            .setMethodCallHandler { call, result ->
                if (call.method != "read") {
                    result.notImplemented()
                } else {
                    // Google Services generates these resources for the selected flavor.
                    // Dart verifies both IDs and the flavor before Firebase initialization.
                    val projectId = getString(R.string.project_id)
                    val appId = getString(R.string.google_app_id)
                    if (projectId.isBlank() || appId.isBlank()) {
                        result.error("ENVIRONMENT", "Native Firebase configuration missing.", null)
                    } else {
                        result.success(mapOf(
                            "flavor" to BuildConfig.FLAVOR,
                            "projectId" to projectId,
                            "appId" to appId
                        ))
                    }
                }
            }
    }
    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        goldenSky?.permissionsResult(requestCode)
    }
    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        goldenSky?.close()
        goldenSky = null
        productCodeScanner?.close()
        productCodeScanner = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
