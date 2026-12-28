plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.nafim.ar_tryon_view_example"

    ndkVersion = flutter.ndkVersion

    compileSdk = flutter.compileSdkVersion

    defaultConfig {
        applicationId = "com.nafim.ar_tryon_view_example"

        // ✅ minSdk mismatch fix (plugin needs 24)
        minSdk = 24

        targetSdk = flutter.targetSdkVersion
        versionCode = 1
        versionName = "1.0"
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}
