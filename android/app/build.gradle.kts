plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

val scanRuntime = layout.projectDirectory.dir("build/scan-runtime")
val deviceQa = providers.environmentVariable("OMNI_DEVICE_QA").orNull == "1"
val appNamespace = "ai.artofficecraft.artofficecraft_mobile"

android {
    namespace = appNamespace
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = if (deviceQa) "$appNamespace.qa3" else appNamespace
        manifestPlaceholders["omniAppLabel"] = if (deviceQa) "Omnialldoc QA 3" else "Omnialldoc"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // The Dart bridge loads the C API directly.
    packaging.jniLibs.excludes.add("**/libsherpa-onnx-cxx-api.so")

    sourceSets.named("main") {
        jniLibs.srcDir(scanRuntime.dir("jniLibs"))
    }

    buildTypes {
        release {
            isDebuggable = false
            // The isolated publication job signs the unsigned release APK.
        }
    }
}

dependencies {
    implementation(files(scanRuntime.file("onnxruntime-java.jar")))
    implementation("androidx.camera:camera-camera2:1.5.3")
    implementation("androidx.camera:camera-lifecycle:1.5.3")
    implementation("androidx.camera:camera-view:1.5.3")
}

tasks.named("preBuild") {
    doFirst {
        check(scanRuntime.file("onnxruntime-java.jar").asFile.isFile) {
            "Stage Android OCR with python tools/scan_runtime.py"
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
