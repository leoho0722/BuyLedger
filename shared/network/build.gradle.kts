plugins {
    alias(libs.plugins.shared.module)
    alias(libs.plugins.parity.fixtures)
}

kotlin {
    sourceSets {
        androidMain.dependencies {
            // 公開的能力介面與 `SecretText`
            api(projects.capabilities)
            // 幣別清單的快取
            api(projects.data)
            // 建構參數的 HTTP engine
            api(libs.ktor.client.core)
            implementation(libs.kotlinx.serialization.json)
            // 解開後端以 HPKE 密封的金鑰
            implementation(libs.tink.android)
        }
        getByName("androidHostTest").dependencies {
            implementation(libs.ktor.client.mock)
        }
    }
}

// 測試讀取契約的樣本，編譯結果沒有改變時也要重新執行
tasks.withType<Test>().configureEach {
    inputs
        .dir("../backend-contract")
        .withPropertyName("backendContract")
        .withPathSensitivity(PathSensitivity.RELATIVE)
}
