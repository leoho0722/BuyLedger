plugins {
    id("com.android.test")
}

android {
    namespace = "com.leoho.buyledger.optimizedtest"
    compileSdk = sharedLibs.versions.androidCompileSdk
        .get()
        .toInt()
    compileSdkMinor = appLibs.versions.androidCompileSdkMinor
        .get()
        .toInt()
    targetProjectPath = ":app"
    // 測試在自己的行程執行，App 被結束時測試不會跟著結束
    experimentalProperties["android.experimental.self-instrumenting"] = true

    defaultConfig {
        minSdk = sharedLibs.versions.androidMinSdk
            .get()
            .toInt()
        targetSdk = sharedLibs.versions.androidCompileSdk
            .get()
            .toInt()
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }

    buildTypes {
        create("optimized") {
            isDebuggable = true
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    // Kotlin 的 jvmTarget 沒有另外設定時沿用 targetCompatibility
    compileOptions {
        sourceCompatibility(sharedLibs.versions.jvmTarget.get())
        targetCompatibility(sharedLibs.versions.jvmTarget.get())
    }
}

// 只測縮減過的 App；其他 build type 的測試在 `:app`
androidComponents {
    beforeVariants { variant -> variant.enable = variant.buildType == "optimized" }
}

dependencies {
    implementation(appLibs.androidx.test.uiautomator)
    implementation(sharedLibs.androidx.test.runner)
}
