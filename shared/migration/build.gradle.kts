plugins {
    alias(libs.plugins.shared.module)
}

kotlin {
    sourceSets {
        iosMain.dependencies {
            // 匯入收下的帳本值型別與狀態裡的筆數都是這個模組的型別
            api(projects.data)
            implementation(libs.kotlinx.coroutines.core)
            implementation(libs.kotlinx.io.core)
        }
        iosTest.dependencies {
            implementation(libs.kotlinx.coroutines.test)
        }
    }
}
