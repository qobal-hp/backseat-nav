import java.util.Base64

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

// The Maps API key comes from --dart-define=MAPS_API_KEY=... (or the
// MAPS_API_KEY environment variable) so it never lives in the repository.
fun findDartDefineValue(key: String): String? {
    val encoded = project.properties["dart-defines"] as? String ?: ""
    return encoded.split(",").mapNotNull {
        try {
            val parts = String(Base64.getDecoder().decode(it), Charsets.UTF_8).split("=", limit = 2)
            if (parts.size == 2) parts[0] to parts[1] else null
        } catch (e: IllegalArgumentException) {
            null
        }
    }.toMap()[key]
}

android {
    namespace = "app.backseat.nav"
    compileSdk = flutter.compileSdkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "app.backseat.nav"
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
        manifestPlaceholders["MAPS_API_KEY"] =
            System.getenv("MAPS_API_KEY") ?: findDartDefineValue("MAPS_API_KEY") ?: ""
    }

    buildTypes {
        release {
            // Debug signing until a release key is set up.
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

dependencies {
    implementation("androidx.car.app:app:1.7.0")
    implementation("androidx.car.app:app-projected:1.7.0")
    implementation("com.google.android.libraries.navigation:navigation:8.1.0")
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs_nio:2.1.5")
}
