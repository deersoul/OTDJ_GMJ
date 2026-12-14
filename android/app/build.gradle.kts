import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val signingFile = rootProject.file("key.properties")
val upload = Properties().apply {
    if (signingFile.isFile) signingFile.inputStream().use { load(it) }
}

android {
    namespace = "kr.ontongmap.ontong_map"
    compileSdk = 36
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    packaging {
        jniLibs {
            // Some plugins ship x86 libraries, but Flutter has no 32-bit x86 release engine.
            excludes += "lib/x86/*.so"
            // Compress the universal APK. Android extracts the selected ABI at install time.
            useLegacyPackaging = true
        }
    }

    defaultConfig {
        applicationId = "kr.ontongmap.ontong_map"
        minSdk = 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("upload") {
            storeFile = upload.getProperty("storeFile")?.let { rootProject.file(it) }
            storeType = upload.getProperty("storeType", "JKS")
            storePassword = upload.getProperty("storePassword")
            keyAlias = upload.getProperty("keyAlias")
            keyPassword = upload.getProperty("keyPassword")
        }
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("upload")
        }
    }
}

tasks.matching { it.name == "preReleaseBuild" }.configureEach {
    doFirst {
        check(listOf("keyAlias", "keyPassword", "storePassword", "storeFile")
            .all { !upload.getProperty(it).isNullOrBlank() }) {
            "Release signing requires local android/key.properties"
        }
    }
}

flutter {
    source = "../.."
}
