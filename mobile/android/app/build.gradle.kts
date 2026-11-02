import java.util.Properties
import java.util.Base64

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val dartConfig = (project.findProperty("dart-defines") as? String).orEmpty()
    .split(',').filter { it.isNotBlank() }.associate {
        val pair = String(Base64.getDecoder().decode(it), Charsets.UTF_8).split('=', limit = 2)
        pair[0] to pair.getOrElse(1) { "" }
    }
val pushEnabled = dartConfig["PUSH_ENABLED"] == "true"
if (pushEnabled) {
    listOf("FIREBASE_PROJECT_ID", "FIREBASE_API_KEY", "FCM_APP_ID", "FCM_SENDER_ID").forEach {
        require(!dartConfig[it].isNullOrBlank()) { "Missing public FCM build configuration: $it" }
    }
}
val signingFile = rootProject.file("key.properties")
val releaseKeys = Properties().apply { if (signingFile.exists()) signingFile.inputStream().use { load(it) } }

android {
    buildFeatures { buildConfig = true }
    namespace = "id.ac.ui.hebat"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "id.ac.ui.hebat"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // Android pilot minimum; secure storage requires API 23 or later.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        buildConfigField("boolean", "PUSH_ENABLED", pushEnabled.toString())
        resValue("string", "google_app_id", dartConfig["FCM_APP_ID"].orEmpty())
        resValue("string", "gcm_defaultSenderId", dartConfig["FCM_SENDER_ID"].orEmpty())
        resValue("string", "google_api_key", dartConfig["FIREBASE_API_KEY"].orEmpty())
        resValue("string", "project_id", dartConfig["FIREBASE_PROJECT_ID"].orEmpty())
    }

    signingConfigs {
        if (signingFile.exists()) create("participant") {
            keyAlias = releaseKeys.getProperty("keyAlias")
            keyPassword = releaseKeys.getProperty("keyPassword")
            storeFile = rootProject.file(releaseKeys.getProperty("storeFile"))
            storePassword = releaseKeys.getProperty("storePassword")
        }
    }
    buildTypes {
        release {
            // M0 debug builds only. Release signing must be configured explicitly
            // in the delivery slice; never silently sign a release with debug keys.
            if (signingFile.exists()) signingConfig = signingConfigs.getByName("participant")
        }
    }
}

dependencies {
    // Native messaging only; authentication continues to use the existing REST flow.
    implementation(platform("com.google.firebase:firebase-bom:34.0.0"))
    implementation("com.google.firebase:firebase-messaging")
}

flutter {
    source = "../.."
}
