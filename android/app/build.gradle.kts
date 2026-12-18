plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "pe.kipu.kipu"
    // Los recordatorios (flutter_local_notifications) piden al menos 36.
    compileSdk = maxOf(flutter.compileSdkVersion, 36)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Necesario para los recordatorios programados.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Ojo: no se puede cambiar después de la primera subida a Google Play.
        applicationId = "pe.kipu.kipu"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        // Google Play pide Android 16 (API 36) desde agosto de 2026.
        targetSdk = maxOf(flutter.targetSdkVersion, 36)
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Llave fija del APK: la ponen los secretos de GitHub (KIPU_KEYSTORE_*).
    // Sin ellos (por ejemplo en una PC) se firma con la llave de pruebas.
    val llave = System.getenv("KIPU_KEYSTORE_PATH")
    signingConfigs {
        if (llave != null && file(llave).exists()) {
            create("kipu") {
                storeFile = file(llave)
                storePassword = System.getenv("KIPU_KEYSTORE_PASSWORD")
                keyAlias = System.getenv("KIPU_KEY_ALIAS")
                keyPassword = System.getenv("KIPU_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("kipu")
                ?: signingConfigs.getByName("debug")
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
