pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "9.3.1" apply false
    id("org.jetbrains.kotlin.android") version "2.4.20" apply false
}

include(":app")

// Android Tachi source host: shares the desktop worker's platform-neutral
// sources; source_runtime_android depends on it. Resolved dynamically from
// `.dart_tool/package_config.json` so `unisource` works as a pub git or path
// dependency without requiring a git submodule.
val tachiSourceHostDir = run {
    val pkgConfig = file("../.dart_tool/package_config.json")
    require(pkgConfig.exists()) { "Missing ${pkgConfig.absolutePath}; run `flutter pub get` first." }
    val match = Regex(""""name"\s*:\s*"source_runtime_android"[^}]*?"rootUri"\s*:\s*"([^"]+)"""")
        .find(pkgConfig.readText())
        ?: error("Package `source_runtime_android` not found in ${pkgConfig.absolutePath}")
    val rootUri = match.groupValues[1]
    val pkgDir = if (rootUri.startsWith("file:")) {
        file(java.net.URI(rootUri))
    } else {
        file("../.dart_tool/$rootUri")
    }
    pkgDir.resolve("../../../tools/tachi-source-runner/android").canonicalFile
}
include(":tachi_source_host")
project(":tachi_source_host").projectDir = tachiSourceHostDir
