pluginManagement {
    val flutterSdkPath = run {
        val properties = java.util.Properties()
        file("local.properties").inputStream().use { properties.load(it) }
        val flutterSdkPath = properties.getProperty("flutter.sdk")
        require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
        flutterSdkPath
    }

    // F10 approved toolchain: stop before loading a different Flutter SDK.
    val sdkMetadata = file("$flutterSdkPath/bin/cache/flutter.version.json").readText()
    require(Regex("\"frameworkVersion\"\\s*:\\s*\"3\\.32\\.6\"").containsMatchIn(sdkMetadata) &&
        Regex("\"dartSdkVersion\"\\s*:\\s*\"3\\.8\\.1\"").containsMatchIn(sdkMetadata)) {
        "Store&Connect requires Flutter 3.32.6 / Dart 3.8.1. Select the approved SDK; do not migrate dependencies."
    }
    val approvedLock = file("../pubspec.lock").readText().replace("\r\n", "\n").toByteArray(Charsets.UTF_8)
    val lockHash = java.security.MessageDigest.getInstance("SHA-256").digest(approvedLock)
        .joinToString("") { "%02x".format(it.toInt() and 0xff) }
    require(lockHash == "00222efda04c56ec1f9d36e9e7c1e555a9da8e66987b95249f662c33c242cf77") { "The approved pubspec.lock changed. Stop and review; do not upgrade automatically." }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "8.7.3" apply false
    // START: FlutterFire Configuration
    id("com.google.gms.google-services") version("4.3.15") apply false
    // END: FlutterFire Configuration
    id("org.jetbrains.kotlin.android") version "2.1.0" apply false
}

include(":app")
