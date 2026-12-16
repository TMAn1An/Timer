plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "app.tactus.tactus"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {

        applicationId = "app.tactus"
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
    }

    // One fixed key for every build, committed in the repo (tactus-dev.jks),
    // so a new APK always installs over the previous one, whichever machine
    // built it. It is a sideload key: anyone with the repo can sign with it.
    // For the Play Store, use a private key kept outside the repo.
    signingConfigs {
        create("tactusDev") {
            storeFile = file("tactus-dev.jks")
            storePassword = "tactus-dev"
            keyAlias = "tactus"
            keyPassword = "tactus-dev"
        }
    }

    buildTypes {
        debug {
            signingConfig = signingConfigs.getByName("tactusDev")
        }
        release {
            signingConfig = signingConfigs.getByName("tactusDev")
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
