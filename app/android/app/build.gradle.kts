import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Written by build_android.sh from the WRS_KEYSTORE_* variables and
// deleted again afterwards, so nothing secret ever lies in the repository.
// Without it the debug key is used, so everybody can build the app.
val keyFile = rootProject.file("key.properties")
val key = Properties().apply {
    if (keyFile.exists()) keyFile.inputStream().use { load(it) }
}

android {
    namespace = "de.criby.wrs_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "de.criby.weltraumschlacht"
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

    // An encrypted list only Google can read. F-Droid refuses it.
    dependenciesInfo {
        includeInApk = false
        includeInBundle = false
    }

    signingConfigs {
        create("release") {
            if (keyFile.exists()) {
                storeFile = file(key.getProperty("storeFile"))
                storePassword = key.getProperty("storePassword")
                keyAlias = key.getProperty("keyAlias")
                keyPassword = key.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            val signer = signingConfigs.getByName(if (keyFile.exists()) "release" else "debug")
            // F-Droid drops this line, as it signs on its own. Keep it that simple.
            signingConfig = signer
        }
    }
}

// F-Droid builds one APK for each kind of processor and expects the code as
// versionCode * 10 plus a digit. Its client takes the highest code a device can
// run, so the digits climb with capability. Flutter would add thousands.
extra["force-version-code-ignoring-abi"] = "true"

val abiDigits = mapOf("armeabi-v7a" to 1, "arm64-v8a" to 2, "x86_64" to 3)

@Suppress("DEPRECATION")
(extensions.getByName("android") as com.android.build.gradle.AppExtension)
    .applicationVariants.all {
        val baseCode = versionCode
        outputs.all {
            val output = this as com.android.build.gradle.api.ApkVariantOutput
            val abi = output.getFilter(com.android.build.VariantOutput.FilterType.ABI)
            val digit = abiDigits[abi] ?: return@all
            output.versionCodeOverride = baseCode * 10 + digit
        }
    }

// Libraries that plugins compile from C (libdartjni.so) would carry an ID that
// depends on where the NDK lies. Without it, F-Droid builds the same bytes and
// can take over our signature.
rootProject.subprojects {
    plugins.withId("com.android.library") {
        @Suppress("DEPRECATION")
        (extensions.getByName("android") as com.android.build.gradle.LibraryExtension)
            .defaultConfig.externalNativeBuild.cmake
            .arguments("-DCMAKE_SHARED_LINKER_FLAGS=-Wl,--build-id=none")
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
