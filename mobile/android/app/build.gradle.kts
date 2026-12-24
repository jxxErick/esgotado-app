plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "br.dev.erick.soldout"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "br.dev.erick.soldout"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Two apps that fit on the same phone; the demo only changes its name and the color of its ticket
    flavorDimensions += "app"
    productFlavors {
        create("soldout") {
            dimension = "app"
            isDefault = true
        }
        create("demo") {
            dimension = "app"
            applicationIdSuffix = ".demo"
        }
    }

    buildTypes {
        release {
            // Signed with this computer's debug key: it installs by cable, and no store takes it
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
