import java.io.File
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

val resolvedStorePath: String? =
    (keystoreProperties["storeFile"] as String?) ?: System.getenv("AMAN_KEYSTORE_PATH")
val resolvedStoreFileObj: File? = resolvedStorePath?.takeIf { it.isNotBlank() }?.let { p ->
    val direct = File(p)
    if (direct.isAbsolute) direct else rootProject.file(p)
}
val resolvedStorePassword: String? =
    (keystoreProperties["storePassword"] as String?) ?: System.getenv("AMAN_KEYSTORE_PASSWORD")
val resolvedKeyAlias: String? =
    (keystoreProperties["keyAlias"] as String?) ?: System.getenv("AMAN_KEY_ALIAS")
val resolvedKeyPassword: String? =
    (keystoreProperties["keyPassword"] as String?) ?: System.getenv("AMAN_KEY_PASSWORD")

val hasReleaseSigning = resolvedStoreFileObj != null &&
    resolvedStoreFileObj.exists() &&
    !resolvedStorePassword.isNullOrBlank() &&
    !resolvedKeyAlias.isNullOrBlank() &&
    !resolvedKeyPassword.isNullOrBlank()

android {
    namespace = "ma.emsi.aman_senior"
    compileSdk = maxOf(flutter.compileSdkVersion, 36)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "ma.emsi.aman_senior"
        // flutter_tts >= 4.2 requires minSdk >= 24
        minSdk = maxOf(flutter.minSdkVersion, 24)
        targetSdk = maxOf(flutter.targetSdkVersion, 35)
        multiDexEnabled = true
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    lint {
        checkReleaseBuilds = false
        abortOnError = false
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = resolvedStoreFileObj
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
