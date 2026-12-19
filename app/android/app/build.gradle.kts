import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

val resolvedStoreFile: String? =
    (keystoreProperties["storeFile"] as String?) ?: System.getenv("AMAN_KEYSTORE_PATH")
val resolvedStorePassword: String? =
    (keystoreProperties["storePassword"] as String?) ?: System.getenv("AMAN_KEYSTORE_PASSWORD")
val resolvedKeyAlias: String? =
    (keystoreProperties["keyAlias"] as String?) ?: System.getenv("AMAN_KEY_ALIAS")
val resolvedKeyPassword: String? =
    (keystoreProperties["keyPassword"] as String?) ?: System.getenv("AMAN_KEY_PASSWORD")

val hasReleaseSigning = !resolvedStoreFile.isNullOrBlank() &&
    !resolvedStorePassword.isNullOrBlank() &&
    !resolvedKeyAlias.isNullOrBlank() &&
    !resolvedKeyPassword.isNullOrBlank() &&
    file(resolvedStoreFile).exists()

android {
    namespace = "ma.emsi.aman_senior"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "ma.emsi.aman_senior"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = file(resolvedStoreFile!!)
                storePassword = resolvedStorePassword
                keyAlias = resolvedKeyAlias
                keyPassword = resolvedKeyPassword
            }
        }
    }

    buildTypes {
        release {
            // REL-01: Uses key.properties or AMAN_KEYSTORE_* env vars when present;
            // falls back cleanly to debug signing on zero-secret developer clones.
            signingConfig = if (hasReleaseSigning) {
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
