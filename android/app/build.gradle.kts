import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release builds are signed with the key described in android/key.properties.
// Without that file they use the debug key, which is fine for trying the app on
// a phone but is not accepted by the Play Store. See "Before you publish it" in
// README.md.
val keyFile = rootProject.file("key.properties")
val keyDetails = Properties().apply {
    if (keyFile.exists()) keyFile.inputStream().use { load(it) }
}

android {
    namespace = "app.sundial.school_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "app.sundial.school_app"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Both come from the version line in pubspec.yaml.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (keyFile.exists()) {
            create("release") {
                storeFile = file(keyDetails.getProperty("storeFile"))
                storePassword = keyDetails.getProperty("storePassword")
                keyAlias = keyDetails.getProperty("keyAlias")
                keyPassword = keyDetails.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(
                if (keyFile.exists()) "release" else "debug",
            )
        }
    }
}

// Flutter puts the app in for the processors named in --target-platform, but
// plugins bring their own files for all of them. A phone with one of the others
// would accept such a file and crash when opening it, so those are left out.
val builtFor = (findProperty("target-platform") as String?)?.split(",")
val notBuiltFor = mapOf(
    "android-arm" to "armeabi-v7a",
    "android-arm64" to "arm64-v8a",
    "android-x64" to "x86_64",
).filterKeys { builtFor != null && it !in builtFor }.values

androidComponents {
    onVariants(selector().withBuildType("release")) { variant ->
        with(variant.packaging.jniLibs) {
            // Packs the app's code, which makes an APK less than half as large.
            // The phone unpacks it once, while installing. What the Play Store
            // sends out stays as it was, because app bundles have a switch of
            // their own. In the android block this line would change both.
            useLegacyPackaging.set(true)
            excludes.addAll(notBuiltFor.map { "lib/$it/**" })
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
