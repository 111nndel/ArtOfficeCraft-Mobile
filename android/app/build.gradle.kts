plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
    id("org.jetbrains.kotlin.plugin.serialization")
}

val structuredOcr = layout.projectDirectory.dir("build/structured-ocr")
val deviceQa = providers.environmentVariable("OMNI_DEVICE_QA").orNull == "1"
val appNamespace = "ai.artofficecraft.artofficecraft_mobile"

android {
    namespace = appNamespace
    compileSdk = 37
    ndkVersion = flutter.ndkVersion
    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = if (deviceQa) "$appNamespace.qa7" else appNamespace
        manifestPlaceholders["omniAppLabel"] = if (deviceQa) "Omnialldoc QA 7" else "Omnialldoc"
        minSdk = flutter.minSdkVersion
        // On Android 17, older targets inherit local network access from INTERNET.
        targetSdk = 37
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // The Dart bridge loads the C API directly.
    packaging.jniLibs.excludes.add("**/libsherpa-onnx-cxx-api.so")

    sourceSets.named("main") {
        kotlin.srcDir(structuredOcr.dir("kotlin"))
        assets.srcDir(structuredOcr.dir("assets"))
        jniLibs.srcDir(structuredOcr.dir("jniLibs"))
    }

    buildTypes {
        release {
            isDebuggable = false
            // The isolated publication job signs the unsigned release APK.
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
    implementation(files(structuredOcr.file("onnxruntime-java.jar")))
    implementation("org.opencv:opencv:4.13.0")
    implementation("androidx.camera:camera-camera2:1.5.3")
    implementation("androidx.camera:camera-lifecycle:1.5.3")
    implementation("androidx.camera:camera-view:1.5.3")
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.11.0")
}

tasks.named("preBuild") {
    doFirst {
        check(structuredOcr.file("assets/structured-ocr/index.json").asFile.isFile) {
            "Stage Android OCR with python tools/structured_ocr.py"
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
