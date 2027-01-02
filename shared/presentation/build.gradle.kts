plugins {
    alias(libs.plugins.shared.module)
    // `OrderDraft` 轉成 JSON 需要的編譯器外掛
    id("org.jetbrains.kotlin.plugin.serialization")
}

kotlin {
    sourceSets {
        commonMain.dependencies {
            // 建立 Store 的函式與畫面狀態使用這三個模組的型別
            api(projects.capabilities)
            api(projects.coreModel)
            api(projects.data)
            implementation(projects.domain)
            // `Store` 與 `StoreRuntime` 的公開介面使用 `StateFlow` 與 `CoroutineDispatcher`
            api(libs.kotlinx.coroutines.core)
            // 訂單表單的草稿以 JSON 保存
            implementation(libs.kotlinx.serialization.json)
        }
        androidMain.dependencies {
            // 提供 `makeStoreRuntime` 使用的 `Dispatchers.Main`；沒有它時 App 一啟動就失敗
            implementation(libs.kotlinx.coroutines.android)
        }
        commonTest.dependencies {
            implementation(libs.kotlinx.coroutines.test)
        }
    }
}
