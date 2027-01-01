import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val releasePropertiesFile = rootProject.file("key.properties")
val releaseProperties = Properties().apply {
    if (releasePropertiesFile.isFile) {
        releasePropertiesFile.inputStream().use { load(it) }
    }
}
val releaseSigningKeys = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
val missingReleaseSigning = releaseSigningKeys.filter { releaseProperties.getProperty(it).isNullOrBlank() }
val releaseKeystore = releaseProperties.getProperty("storeFile")?.takeIf { it.isNotBlank() }?.let { rootProject.file(it) }

android {
    signingConfigs {
        create("release") {
            if (missingReleaseSigning.isEmpty()) {
                storeFile = releaseKeystore
                storePassword = releaseProperties.getProperty("storePassword")
                keyAlias = releaseProperties.getProperty("keyAlias")
                keyPassword = releaseProperties.getProperty("keyPassword")
            }
        }
    }
    namespace = "com.shehnat.shehnat_investor"
    // flutter_local_notifications needs 37.
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.shehnat.shehnat_investor"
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

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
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

// Debug builds remain usable without a release key. Any release build must
// have explicit signing configuration; never silently fall back to debug.
val releaseDartDefines = providers.gradleProperty("dart-defines").orElse("")
val releasePreflight = rootProject.file("../scripts/native_preflight.py")
val verifyReleaseSigning = tasks.register("verifyInvestorReleaseSigning") {
    doLast {
        check(missingReleaseSigning.isEmpty() && releaseKeystore?.isFile == true) {
            "Investor release signing is not configured. Set android/key.properties using the example; do not commit credentials."
        }
        val preflight = providers.exec {
            commandLine("python3", releasePreflight.absolutePath, "android", "--encoded")
            environment("DART_DEFINES", releaseDartDefines.get())
            isIgnoreExitValue = true
        }
        check(preflight.result.get().exitValue == 0) {
            preflight.standardError.asText.get().trim()
        }
        logger.lifecycle(preflight.standardOutput.asText.get().trim())
    }
}
tasks.matching { it.name == "preReleaseBuild" }.configureEach {
    dependsOn(verifyReleaseSigning)
}
