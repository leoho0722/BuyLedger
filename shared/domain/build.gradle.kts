plugins {
    alias(libs.plugins.shared.module)
    alias(libs.plugins.parity.fixtures)
}

kotlin {
    sourceSets {
        commonMain.dependencies {
            // 公式的參數與結果使用 `:core-model` 的值型別
            api(projects.coreModel)
        }
    }
}
