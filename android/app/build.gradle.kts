import com.android.build.gradle.internal.api.ApkVariantOutputImpl
import org.jetbrains.kotlin.konan.properties.Properties

val isDevBuild = project.hasProperty("dev")
val liquidArgument = project.findProperty("liquid")?.toString()
if (liquidArgument != null && liquidArgument != "1") {
    throw GradleException("The liquid project property only accepts liquid=1.")
}
val isLiquidBuild = liquidArgument == "1"
val rendererDiagArgument = project.findProperty("piliRendererDiag")
    ?.toString()
    ?.lowercase()
val rendererDiagBackends = setOf("vulkan", "opengles")
if (rendererDiagArgument != null && rendererDiagArgument !in rendererDiagBackends) {
    throw GradleException(
        "The piliRendererDiag project property only accepts vulkan or opengles.",
    )
}
val requestedTasks = gradle.startParameter.taskNames
val isDebugTask = requestedTasks.any { it.contains("debug", ignoreCase = true) }
val isProfileTask = requestedTasks.any { it.contains("profile", ignoreCase = true) }
val isReleaseTask = requestedTasks.any { it.contains("release", ignoreCase = true) }

if (rendererDiagArgument != null &&
    (!isLiquidBuild || !isProfileTask || isDebugTask || isReleaseTask)
) {
    throw GradleException(
        "piliRendererDiag requires liquid=1 and a Profile-only build.",
    )
}
if (isLiquidBuild && (isDebugTask || (isProfileTask && rendererDiagArgument == null))) {
    throw GradleException("The PiliPlus Liquid configuration is supported for release builds only.")
}

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val agpMajorVersion = com.android.Version.ANDROID_GRADLE_PLUGIN_VERSION
    .substringBefore('.')
    .toInt()
val builtInKotlinProperty = providers.gradleProperty("android.builtInKotlin").orNull
val isBuiltInKotlinEnabled = agpMajorVersion >= 9 &&
        (builtInKotlinProperty == null || builtInKotlinProperty.toBoolean())
if (!isBuiltInKotlinEnabled) {
    apply(plugin = "org.jetbrains.kotlin.android")
}

android {
    namespace = "com.example.piliplus"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.example.piliplus"
        minSdk = flutter.minSdkVersion
        targetSdk = 37
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["enableImpeller"] = isLiquidBuild.toString()
        manifestPlaceholders["impellerBackend"] = rendererDiagArgument ?: ""
        manifestPlaceholders["enableDeepLinks"] = "true"
        resValue(
            type = "string",
            name = "shortcut_action",
            value = "com.example.piliplus.SHORTCUT",
        )
        resValue(
            type = "string",
            name = "shortcut_target_package",
            value = "com.example.piliplus",
        )
    }

    packagingOptions.jniLibs.useLegacyPackaging = true

    val keyProperties = Properties().also {
        val properties = rootProject.file("key.properties")
        if (properties.exists())
            it.load(properties.inputStream())
    }

    val config = keyProperties.getProperty("storeFile")?.let {
        signingConfigs.create("release") {
            storeFile = file(it)
            storePassword = keyProperties.getProperty("storePassword")
            keyAlias = keyProperties.getProperty("keyAlias")
            keyPassword = keyProperties.getProperty("keyPassword")
            enableV1Signing = true
            enableV2Signing = true
        }
    }

    buildFeatures {
        resValues = true
    }

    buildTypes {
        all {
            signingConfig = config ?: signingConfigs["debug"]
        }
        release {
            if (isDevBuild) {
                applicationIdSuffix = ".dev"
                resValue(
                    type = "string",
                    name = "app_name",
                    value = "PiliPlus dev",
                )
            }
//            proguardFiles(
//                getDefaultProguardFile("proguard-android-optimize.txt"),
//                "proguard-rules.pro"
//            )
        }
        debug {
            applicationIdSuffix = ".debug"
        }
    }

    applicationVariants.all {
        val variant = this
        variant.outputs.forEach { output ->
            (output as ApkVariantOutputImpl).versionCodeOverride = flutter.versionCode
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
    // Bundled model: face masking must also work without Google Play Services.
    implementation("com.google.mlkit:face-detection:16.1.7")
    implementation("com.google.mlkit:segmentation-selfie:16.0.0-beta6")
    testImplementation("junit:junit:4.13.2")
}
