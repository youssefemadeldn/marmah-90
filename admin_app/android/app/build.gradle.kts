import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing. CI writes android/key.properties and the keystore it points at from repository
// secrets (KEYSTORE_BASE64_ADMIN, KEYSTORE_PASSWORD_ADMIN, KEY_ALIAS_ADMIN); neither file is committed.
// Without key.properties the release build keeps signing with the debug key, so local builds still work.
val uploadKeyPropertiesFile = rootProject.file("key.properties")
val uploadKeyProperties = Properties().apply {
    if (uploadKeyPropertiesFile.exists()) {
        FileInputStream(uploadKeyPropertiesFile).use { load(it) }
    }
}

android {
    namespace = "com.marmah90.admin"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.marmah90.admin"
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
    }

    lint {
        // AGP's release lint crashes on firebase_core with JDK 17 (lint bug,
        // List.removeLast NoSuchMethodError). Analyze-level lint still runs in CI.
        checkReleaseBuilds = false
        abortOnError = false
    }


    // Two flavors so staging and production can be installed side by side:
    // prod keeps com.marmah90.admin, staging gets com.marmah90.admin.staging. CI writes each flavor's
    // google-services.json to android/app/src/<flavor>/google-services.json.
    buildFeatures {
        // AGP 9 turns resValues off by default; the flavors set the app name with resValue.
        resValues = true
    }

    flavorDimensions += "env"
    productFlavors {
        create("prod") {
            dimension = "env"
            applicationId = "com.marmah90.admin"
            resValue("string", "app_name", "Marmah 90 Admin")
        }
        create("staging") {
            dimension = "env"
            applicationId = "com.marmah90.admin.staging"
            resValue("string", "app_name", "Marmah 90 Admin Staging")
        }
    }

    signingConfigs {
        if (uploadKeyPropertiesFile.exists()) {
            create("release") {
                storeFile = file(uploadKeyProperties.getProperty("storeFile"))
                storePassword = uploadKeyProperties.getProperty("storePassword")
                keyAlias = uploadKeyProperties.getProperty("keyAlias")
                keyPassword = uploadKeyProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Signed with the Play upload key when key.properties is present (CI), otherwise with the
            // debug key so `flutter run --release` keeps working locally.
            signingConfig = if (uploadKeyPropertiesFile.exists()) {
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

// Crash reporting is enabled only when CI provides google-services.json. The file is never committed.
val googleServicesFiles = listOf(
    file("google-services.json"),
    file("src/prod/google-services.json"),
    file("src/staging/google-services.json"),
)
if (googleServicesFiles.any { it.exists() }) {
    apply(plugin = "com.google.gms.google-services")
    apply(plugin = "com.google.firebase.crashlytics")
}
