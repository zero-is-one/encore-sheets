import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The folder with the release key, passed as -PreleaseKey=<folder>
// (docs/releasing.md). Without it, release builds use the debug key, so
// `flutter run --release` works everywhere.
val releaseKey = (project.findProperty("releaseKey") as String?)?.trim()
    ?.takeIf { it.isNotEmpty() }?.let { File(it) }

android {
    namespace = "com.encoresheets.encore_sheets"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.encoresheets.encoreSheets"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // Android 9: Google's MediaPipe library (face gestures) needs it.
        minSdk = 28
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["appLabel"] = "Encore Sheets"
        // Google Drive sign-in comes back to the reversed client id, passed
        // with --dart-define=ENCORE_GOOGLE_ID.
        val dartDefines = (project.findProperty("dart-defines") as String?)
            ?.split(",")
            ?.map { d: String -> String(Base64.getDecoder().decode(d)) }
            ?.associate { it.substringBefore("=") to it.substringAfter("=") }
            ?: emptyMap()
        val googleId = dartDefines["ENCORE_GOOGLE_ID"].orEmpty()
        manifestPlaceholders["googleRedirectScheme"] =
            if (googleId.isEmpty()) "encore" else googleId.split(".").reversed().joinToString(".")

        // A build from a git worktree (tool/dev.ps1 / tool/dev.sh pass
        // -Pworktree=<folder>) installs as its own app beside the main
        // one, named after the worktree, so several can be on a tablet.
        // A build with the release key is always the real app.
        val worktree = (project.findProperty("worktree") as String?)?.trim()
        if (!worktree.isNullOrEmpty() && releaseKey == null) {
            val id = worktree.lowercase().replace(Regex("[^a-z0-9]"), "_")
            applicationIdSuffix = ".wt_$id"
            manifestPlaceholders["appLabel"] = "$worktree · Encore"
        }
    }

    lint {
        // Lint crashes on Java 17 while checking file_selector_android
        // (List.removeLast is Java 21), which stops release builds.
        checkReleaseBuilds = false
    }

    signingConfigs {
        if (releaseKey != null) {
            create("release") {
                val secret = releaseKey.resolve("password.txt").readText().trim()
                storeFile = releaseKey.resolve("encore-release.p12")
                storePassword = secret
                keyAlias = "encore"
                keyPassword = secret
            }
        }
    }

    // The APK people download from GitHub, built with -PdownloadApk=true: only
    // for 64-bit ARM, which is nearly every tablet and phone, and with its
    // native code compressed. Google Play makes its own small APKs from the
    // app bundle. `flutter build --target-platform` alone isn't enough: the
    // plugins' libraries for the other processors would stay in.
    if (project.findProperty("downloadApk") == "true") {
        packaging.jniLibs {
            useLegacyPackaging = true
            excludes += listOf("lib/armeabi-v7a/**", "lib/x86/**", "lib/x86_64/**")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(
                if (releaseKey != null) "release" else "debug",
            )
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

dependencies {
    // Reads titles and contents pages (TextReader.kt). Apache 2.0, with
    // Tesseract (Apache 2.0), Leptonica (BSD), libpng and libjpeg inside.
    // From JitPack (build.gradle.kts, one folder up).
    implementation("cz.adaptech.tesseract4android:tesseract4android:4.9.0")
}
