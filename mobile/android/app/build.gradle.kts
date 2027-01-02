plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "br.dev.erick.soldout"
    // The notices need one more than Flutter does
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // The hour of a notice is a java.time, that Android 7 does not have
        isCoreLibraryDesugaringEnabled = true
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
            // Where the login page goes back to (lib/data/services/login_page_service.dart)
            manifestPlaceholders["appAuthRedirectScheme"] = "br.dev.erick.soldout"
        }
        create("demo") {
            dimension = "app"
            applicationIdSuffix = ".demo"
            // It opens no page, and cannot answer in place of the real one
            manifestPlaceholders["appAuthRedirectScheme"] = "br.dev.erick.soldout.demo"
        }
    }

    buildTypes {
        release {
            // Signed with the debug key of whoever builds it: no store takes it, and the one of
            // another computer does not install over it
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

// The demo goes straight from GitHub to the phone, with no store to compress it on the way
androidComponents {
    onVariants(selector().withFlavor("app" to "demo")) {
        it.packaging.jniLibs.useLegacyPackaging.set(true)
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
