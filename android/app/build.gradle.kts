import java.util.Properties
import java.io.FileInputStream

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")

if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

val requiredSigningProperties = listOf("keyAlias", "keyPassword", "storeFile", "storePassword")
val missingSigningProperties = requiredSigningProperties.filter {
    keystoreProperties.getProperty(it).isNullOrBlank()
}
val releaseKeystoreFile = keystoreProperties.getProperty("storeFile")
    ?.takeIf { it.isNotBlank() }
    ?.let { file(it) }
val hasReleaseSigning = missingSigningProperties.isEmpty() && releaseKeystoreFile?.isFile == true

// Debug/CI builds must not require distribution credentials. Release builds
// still fail explicitly rather than silently falling back to a debug signature.
val validateReleaseSigning = tasks.register("validateReleaseSigning") {
    doLast {
        check(missingSigningProperties.isEmpty()) {
            "Release signing is not configured. Set ${missingSigningProperties.joinToString()} in android/key.properties. Never commit signing credentials."
        }
        check(releaseKeystoreFile?.isFile == true) {
            "Release keystore is missing. Check storeFile in android/key.properties."
        }
    }
}
tasks.matching { it.name == "preReleaseBuild" }.configureEach {
    dependsOn(validateReleaseSigning)
}

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val clientEnvironment = Properties()
val clientEnvironmentFile = rootProject.file("../.env")
if (clientEnvironmentFile.exists()) {
    clientEnvironmentFile.inputStream().use { clientEnvironment.load(it) }
}
val kakaoNativeAppKey = clientEnvironment.getProperty("KAKAO_NATIVE_APP_KEY", "")
    .trim().removeSurrounding("\"").removeSurrounding("'")
require(kakaoNativeAppKey.isEmpty() || kakaoNativeAppKey.matches(Regex("[0-9a-fA-F]{32}"))) {
    "KAKAO_NATIVE_APP_KEY must be a 32-character hexadecimal client key in .env"
}

android {
    namespace = "co.digniche.muntum"
    compileSdk = 36
    ndkVersion = "28.2.13676358"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        manifestPlaceholders["kakaoLoginScheme"] =
            if (kakaoNativeAppKey.isEmpty()) "kakaounconfigured" else "kakao$kakaoNativeAppKey"
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "co.digniche.muntum"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = releaseKeystoreFile
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseSigning) signingConfigs.getByName("release") else null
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
