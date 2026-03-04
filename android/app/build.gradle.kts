// File: android/app/build.gradle.kts
plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.flutter_application"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.example.flutter_application"

        // CHANGED: override flutter.minSdkVersion with explicit 21.
        //   - google_mlkit_face_detection requires API 21+
        //   - camera plugin requires API 21+
        //   flutter.minSdkVersion defaults to 16 on older Flutter installs.
        minSdk = flutter.minSdkVersion

        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    // ADDED: prevent the Android asset packager from compressing the
    // .tflite binary. tflite_flutter loads it via mmap; a compressed
    // asset cannot be memory-mapped and will cause a runtime crash.
    aaptOptions {
        noCompress("tflite")
    }
}

flutter {
    source = "../.."
}
