plugins {
    alias(libs.plugins.shared.module)
    alias(libs.plugins.parity.fixtures)
}

kotlin {
    sourceSets {
        commonMain.dependencies {
            // 能力的值型別與偏好規則使用 `:core-model` 的型別
            api(projects.coreModel)
            // 串流包裝與偏好設定的公開介面使用 `Flow`
            api(libs.kotlinx.coroutines.core)
        }
        commonTest.dependencies {
            implementation(libs.kotlinx.coroutines.test)
        }
    }
}
