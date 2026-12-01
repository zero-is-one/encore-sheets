plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.encoresheets.encore_sheets"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    // For debug builds' dev_slot_color (the launcher icon's slot band).
    buildFeatures {
        resValues = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.encoresheets.encore_sheets"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["appLabel"] = "Encore Sheets"
    }

    buildTypes {
        debug {
            // Each dev session installs its own copy so sessions don't overwrite
            // each other on the shared test tablet. tool/tablet.ps1 sets
            // ENCORE_DEV_SLOT (e.g. "main", "reader-ui").
            val slot = System.getenv("ENCORE_DEV_SLOT")
                ?.lowercase()
                ?.replace(Regex("[^a-z0-9]"), "_")
                ?.trim('_')
                ?.takeIf { it.isNotEmpty() }
            applicationIdSuffix = if (slot != null) ".dev.$slot" else ".dev"
            // Launcher name (branch first, since launchers cut long names)
            // and the colour of the band on the icon (src/debug/res).
            manifestPlaceholders["appLabel"] = System.getenv("ENCORE_DEV_LABEL")
                ?.takeIf { it.isNotBlank() }
                ?: if (slot != null) "Encore ($slot)" else "Encore (dev)"
            val color = System.getenv("ENCORE_DEV_COLOR")
                ?.takeIf { Regex("#[0-9A-Fa-f]{6}").matches(it) }
                ?: "#9E9E9E"
            resValue("color", "dev_slot_color", color)
        }
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
