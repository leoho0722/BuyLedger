# 共用模組

iOS 與 Android 共用的 Kotlin Multiplatform 程式碼，是一個獨立的 Gradle build。iOS App 每次由 Xcode 建置時都會編譯它，並以 Swift Export 產生 Swift 模組。

## 前置需求

| 項目 | 版本 | 用途 |
| --- | --- | --- |
| JDK | 25 (例如 [Temurin](https://adoptium.net/temurin/releases/?version=25)) | 執行 Gradle；建置 iOS App 也需要 |
| Xcode | 27 以上 | 編譯 iOS target 與產生 Swift 介面 |
| Android SDK | Platform 37 | 編譯與測試 Android target；只建置 iOS App 時不需要 |

Android SDK 的位置寫在 `shared/local.properties` (不提交)：

```properties
sdk.dir=/Users/<你的帳號>/Library/Android/sdk
```

## 建置與測試

```bash
cd shared
./gradlew check                        # 所有測試、模組分層與 Swift 介面檢查
./gradlew testAndroidHostTest          # 只跑 JVM 上的測試，最快
./gradlew iosSimulatorArm64Test        # 在 iOS 模擬器上跑
./gradlew checkModuleLayers            # 只檢查模組依賴方向
./gradlew :bridge:checkSwiftInterface  # 只檢查 Swift 介面
```

第一次執行會下載 Kotlin/Native 編譯器 (放在 `~/.konan`)，需要幾分鐘。

## 結構

```text
shared/
├── settings.gradle.kts             # 模組清單
├── gradle/libs.versions.toml       # 所有版本
├── build-logic/                    # 各模組共用的設定與檢查任務
├── core-model/                     # 領域值型別、正規化十進位字串、識別碼介面
├── bridge/                         # 依賴組裝與 Swift 入口；api/ 是 Swift 介面摘要
└── fixtures/parity/                # 金額計算的對照資料
```

模組只能依賴較低層的模組：

| 層 | 模組 | 平台 | 內容 |
| --- | --- | --- | --- |
| 0 | `:core-model` | iOS、Android | 領域值型別與基礎介面 |
| 4 | `:bridge` | iOS、Android | 組裝所有模組，提供 Swift 的入口；Android App 建立時加入它的入口 |

第 1 到 3 層的模組隨功能搬移陸續加入，完整的表見 `openspec/` 的 `kmp-shared-module` 規格。

## Swift 端怎麼使用

```swift
import BuyLedgerShared

let result = initKoin()                                        // App 啟動時呼叫一次
let now = sharedClock().now().toEpochMilliseconds()            // 取用全域物件
let environment = makeSharedEnvironment(clockEpochMillis: 0)   // 測試用的獨立環境
```

- Swift 看得到的是 `:bridge` 的公開宣告，以及這些宣告提到的其他模組型別。後者在各自的 Swift 模組，使用時要另外 `import`，例如 `:core-model` 的型別在 `BuyLedgerSharedCoreModel`；Kotlin 標準函式庫的型別 (例如 `sharedClock()` 回傳的 `Clock`) 在 `KotlinStdlib`。
- 公開宣告的清單提交在 [`bridge/api/BuyLedgerShared.swift-api.txt`](bridge/api/BuyLedgerShared.swift-api.txt)。改動公開宣告或升級 Kotlin 之後執行 `./gradlew :bridge:updateSwiftInterface` 更新，審查時看這份檔案的差異就知道 Swift 端會受到什麼影響。

## 接到 iOS App 的方式

Xcode 的 App target 在編譯 Swift 之前執行 `apps/ios/scripts/embed-kotlin-shared.sh`，由它呼叫 `./gradlew :bridge:embedSwiftExportForXcode`。Xcode 每次建置都會執行這個步驟，要不要重新編譯由 Gradle 判斷。

- **建置時間**：`shared/` 沒有改動時幾乎不變。iPhone 17 模擬器的 Debug 建置各量三次取中位數，沒有任何改動時由 14.8 秒變成 15.0 秒，改一個 Swift 檔時由 36.3 秒變成 36.4 秒。第一次建置要完整編譯 Kotlin，這一步約 30 秒，另加下載編譯器的時間。
- **SwiftUI Preview**：Xcode 需要重新建置時會執行這個步驟，只重新整理畫面時不會。
- **只有一份 Kotlin runtime**：共用程式碼靜態連結進 App，測試 bundle 使用 App 裡的那一份。測試 bundle 若自己也連結一份，兩邊的全域容器會不同，測試結果不可信，`SharedBridgeTests` 會失敗。要找出原因時以下列指令檢查測試 bundle，結果應為 0：

  ```bash
  nm <建置輸出>/BuyLedger.app/PlugIns/BuyLedgerTests.xctest/BuyLedgerTests | grep -v ' U ' | grep -c 'kfun:'
  ```

## 持續整合

`.github/workflows/ci.yml` 的 `shared-tests` job 每次都在 Linux 執行 Android host 測試與模組分層檢查；`shared-ios-tests` job 在 macOS 執行 iOS 模擬器測試與 Swift 介面檢查，只在改到 `shared/` 或 `.github/` 時執行 (由 `changes` job 判斷)。都不使用 repository secret。

JDK 的版本只寫在 `gradle/gradle-daemon-jvm.properties`，CI 與 Xcode 的建置步驟都讀這個檔。

## 排錯

| 現象 | 處理 |
| --- | --- |
| Xcode 顯示「找不到 JDK 25」 | 安裝 JDK 25，以 `/usr/libexec/java_home -v 25` 確認找得到 |
| Gradle 顯示 `SDK location not found` | 建立 `shared/local.properties` |
| `checkSwiftInterface` 顯示介面和摘要不同 | 確認改動是預期的，再執行 `updateSwiftInterface` 並提交摘要 |
| `checkModuleLayers` 失敗 | 依賴方向反了，把共用的型別移到較低層的模組 |
| 出現數百個 `could not open '…(libkotlin….a.o)'` 警告 | 可以忽略：Kotlin 標準函式庫預先編好的物件檔沒有 `dsymutil` 讀得到的除錯資訊，不影響執行，也不影響自己程式碼的除錯。只在 Debug 重新連結時出現，Release 沒有 |
