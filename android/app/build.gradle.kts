plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.gym_tracker"
    // THE FIX #1: Use the required SDK version from the error log
    compileSdk = 36 

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_1_8
        targetCompatibility = JavaVersion.VERSION_1_8
    }

    kotlinOptions {
        jvmTarget = "1.8"
    }

    sourceSets {
        getByName("main") {
            java.srcDirs("src/main/kotlin")
        }
    }

    defaultConfig {
        applicationId = "com.example.gym_tracker"
        minSdk = flutter.minSdkVersion
        // It's good practice to keep targetSdk aligned with compileSdk
        targetSdk = 36 
        versionCode = 1
        versionName = "1.0"
        
        multiDexEnabled = true
    }

    buildTypes {
        getByName("release") {
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    // THE FIX #2: Use the required desugaring library version from the error log
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
