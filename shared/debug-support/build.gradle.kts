plugins {
    alias(libs.plugins.shared.module)
}

kotlin {
    sourceSets {
        commonMain.dependencies {
            // 種子寫入這個模組的資料庫，故障替身包裝它的介面
            api(projects.data)
            implementation(libs.kotlinx.io.core)
        }
        commonTest.dependencies {
            implementation(libs.kotlinx.coroutines.test)
        }
    }
}
