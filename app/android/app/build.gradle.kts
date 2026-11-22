import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing with the app's own key, which stays out of the repository (docs/guides/phone-testing.md).
// From android/key.properties (gitignored) or YX_SIGNING_* environment variables (CI, cloud sessions).
// Without either, release builds use this machine's debug key, and can't update an install signed with the app's key.
val signingProps = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}
fun signingValue(key: String, env: String): String? = signingProps.getProperty(key) ?: System.getenv(env)
val releaseStoreFile = signingValue("storeFile", "YX_SIGNING_STORE_FILE")

// A test build (YX_DEV_BUILD=1 at build time) installs next to the stable app instead of replacing it:
// its own application ID, name and data. See docs/guides/phone-testing.md.
val devBuild = System.getenv("YX_DEV_BUILD") == "1"

android {
    namespace = "net.lunyx.yxreader"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "net.lunyx.yxreader"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24 // webview_all needs Android 7.0+
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        if (devBuild) applicationIdSuffix = ".dev"
        manifestPlaceholders["appLabel"] = if (devBuild) "yx reader dev" else "yx reader"
    }

    signingConfigs {
        if (releaseStoreFile != null) {
            create("release") {
                storeFile = file(releaseStoreFile)
                storePassword = signingValue("storePassword", "YX_SIGNING_STORE_PASSWORD")
                keyAlias = signingValue("keyAlias", "YX_SIGNING_KEY_ALIAS")
                keyPassword = signingValue("keyPassword", "YX_SIGNING_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (releaseStoreFile != null) {
                signingConfigs.getByName("release")
            } else {
                logger.warn("No release signing key (android/key.properties or YX_SIGNING_STORE_FILE): signing with this machine's debug key. The APK can't update an install signed with the app's key.")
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
