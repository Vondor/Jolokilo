// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Started from the template of `flutter create` (The Flutter Authors, BSD-3-Clause).

plugins {
    id("com.android.application")
    // The Flutter plugin comes after the Android and Kotlin plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    // The package of the Kotlin code. Users and stores never see it, so it
    // may stay as it is when the application id below changes.
    namespace = "io.github.vondor.jolokilo"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // The one place that sets the app's id. It is final from the first
        // store release on (docs/DECISIONS.md, Q-013); the checks in tools/
        // read it from the finished APK. The test build for phones adds
        // ".test" (tools/test-build/, D-037).
        applicationId = "io.github.vondor.jolokilo"
        minSdk = 24 // Android 7.0
        targetSdk = 36
        // Both come from `flutter build` (tools/build-version.sh, D-004).
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // Signed with the debug key of whoever builds, so that the build
            // can be installed on an emulator. Never hand such a build out:
            // those for phones are signed again with the test key in
            // .github/workflows/test-build.yml (D-037).
            signingConfig = signingConfigs.getByName("debug")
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
