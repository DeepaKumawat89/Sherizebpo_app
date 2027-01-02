import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
gradle.taskGraph.whenReady {
    if (allTasks.any { it.project == project && it.name.contains("release", ignoreCase = true) }) {
        require(keystorePropertiesFile.exists()) {
            "Missing android/key.properties. Copy key.properties.example and add the company upload-key details."
        }
    }
}

if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use(keystoreProperties::load)
}

// Meta's client token is injected from the local Android config or the build
// environment. It is compiled into the app resource as required by the SDK,
// but is never checked into source control.
val facebookProperties = Properties()
val facebookPropertiesFile = rootProject.file("facebook.properties")
if (facebookPropertiesFile.exists()) {
    FileInputStream(facebookPropertiesFile).use(facebookProperties::load)
}
val facebookClientToken = providers.environmentVariable("FACEBOOK_CLIENT_TOKEN")
    .orElse(facebookProperties.getProperty("facebookClientToken") ?: "")
    .get()

android {
    namespace = "in.sherize.app"
    // Pin the production contract instead of inheriting values that can move
    // with a developer's Flutter installation.
    compileSdk = 36
    ndkVersion = "28.2.13676358"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        applicationId = "in.sherize.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        resValue("string", "facebook_client_token", facebookClientToken)
    }

    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
            isMinifyEnabled = true
            isShrinkResources = true
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
    implementation("com.google.android.gms:play-services-location:21.2.0")
    // Meta (Facebook) Android Core SDK for App Install & App Launch tracking
    implementation("com.facebook.android:facebook-core:19.1.0")
}
