import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Kunci Maps dari android/kunci.properties (tidak masuk git; local.properties ditulis ulang oleh Flutter).
val propertiLokal = Properties().apply {
    rootProject.file("kunci.properties").takeIf { it.exists() }?.inputStream()?.use { load(it) }
}

android {
    namespace = "id.ciis.ciis_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "id.ciis.app"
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
        manifestPlaceholders["kunciMaps"] = propertiLokal.getProperty("MAPS_API_KEY", "")
    }

    // Dua aplikasi dari satu proyek (ARCHITECTURE bagian 1): flutter run --flavor ciis -t lib/main_ciis.dart
    flavorDimensions += "aplikasi"
    productFlavors {
        create("ciis") {
            dimension = "aplikasi"
            applicationId = "id.ciis.app"
            manifestPlaceholders["namaAplikasi"] = "Ciis"
        }
        create("mitra") {
            dimension = "aplikasi"
            applicationId = "id.ciis.mitra"
            manifestPlaceholders["namaAplikasi"] = "Ciis Mitra"
        }
    }

    buildTypes {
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
