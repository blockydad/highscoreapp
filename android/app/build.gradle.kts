plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.blockydad.highscoreapp"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.blockydad.highscoreapp"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // RevenueCat and Google Sign-In need Android 7.0 (API 24) or newer.
        minSdk = maxOf(flutter.minSdkVersion, 24)
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Release builds are signed with the project's permanent key when CI
    // provides it (env vars below), so each new APK installs as an update and
    // keeps the user's data. Without them (local builds) we fall back to the
    // debug key so `flutter run --release` still works.
    val releaseKeystore = System.getenv("HIGHSCORE_KEYSTORE_PATH")
    val releasePassword = System.getenv("HIGHSCORE_KEYSTORE_PASSWORD")
    val hasReleaseKey = !releaseKeystore.isNullOrEmpty() && !releasePassword.isNullOrEmpty()

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                storeFile = file(releaseKeystore!!)
                storePassword = releasePassword
                keyAlias = System.getenv("HIGHSCORE_KEY_ALIAS") ?: "highscore"
                keyPassword = releasePassword
            }
        }
    }

    buildTypes {
        // Debug builds use the release key too when CI provides it, so one
        // SHA-1 in Firebase covers Google sign-in in both.
        debug {
            if (hasReleaseKey) signingConfig = signingConfigs.getByName("release")
        }
        release {
            // Google Play's DEX requirement (25% optimization coverage from
            // Feb 15, 2027): R8 shrinks, optimizes and obfuscates release
            // builds. Flutter turns this on by default; it is stated here so
            // nobody switches it off by accident.
            isMinifyEnabled = true
            isShrinkResources = true
            signingConfig = if (hasReleaseKey) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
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

// Game Rooms: Firebase reads its project settings from google-services.json.
// Without the file (every build until the Firebase project exists) the
// plugin is skipped and the app runs with Game Rooms hidden.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}
