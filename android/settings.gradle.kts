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

// AGP 9 removed the default rules requested by flutter_inappwebview_android
// 1.1.3. Adapt only its build script without editing the shared pub cache.
findProject(":flutter_inappwebview_android")?.let { plugin ->
    val source = plugin.projectDir
    val script = source.resolve("build.gradle").readText()
    if ("'proguard-android.txt'" in script) {
        val dir = rootDir.resolve(".gradle/encore-webview")
        dir.mkdirs()
        val path = source.invariantSeparatorsPath.replace("'", "\\'")
        val adapted = script.replace("'proguard-android.txt'", "'proguard-android-optimize.txt'")
            .replace("'proguard-rules.pro'", "'$path/proguard-rules.pro'") +
            "\nandroid.sourceSets.main.setRoot('$path/src/main')\n"
        val file = dir.resolve("build.gradle")
        if (!file.exists() || file.readText() != adapted) file.writeText(adapted)
        plugin.projectDir = dir
    }
}
