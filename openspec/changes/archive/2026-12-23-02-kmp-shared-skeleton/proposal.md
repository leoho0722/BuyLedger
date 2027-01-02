## Summary

建立 `shared/` 的 Kotlin Multiplatform Gradle 建置與 iOS 的接法：Swift Export 經 Xcode Run Script 產生 Swift 模組、Koin 組裝共用依賴、CI 加跑共用模組測試，讓 2.6.0 的 App 第一次連結 Kotlin runtime，但資料與畫面完全不變。

## Motivation

計畫的 Phase 1 要把共用邏輯搬到 Kotlin，前提是 repo 裡先有一個能在本機、Xcode 與 CI 都建得起來的 KMP 專案。這一步牽動的是建置流程而不是功能：Xcode build 從此要跑 Gradle、CI 要裝 JDK、`shared/` 從只有 fixture 變成一個 Gradle build。把它單獨做成一個 change，讓建置問題 (Run Script 沙盒、JDK 版本、Gradle 快取) 在沒有任何資料邏輯的時候先被解決，後面 `03` 的互通驗證與 `04` 的公式搬移才不會混在建置問題裡。

資料安全條件：本 change 的 Kotlin 程式碼不讀寫任何資料，iOS 照常以 SwiftData 讀寫；App 啟動時只多呼叫一次 Koin 初始化。回退方式：從 TestFlight 裝回 2.5.0 (422)，資料不受影響。

## Proposed Solution

- `shared/` 成為獨立 Gradle build (自己的 `settings.gradle.kts`、wrapper 與 version catalog)，Kotlin 釘在 2.5.x。先建兩個模組：`:core-model` (第一份真內容：`BigDecimal` 與正規化十進位字串互轉，規則與 `01` 的 fixture 相同；注入用的 `Clock` 與識別碼產生器介面) 與 `:bridge` (組裝根與決定 Swift 看得到什麼的模組，Swift 模組名 `BuyLedgerShared`，`iosMain` 放 `initKoin()`、給 Swift 的取用函式與測試用的獨立環境入口)。target 為 `iosArm64`、`iosSimulatorArm64` 與 Android library (只跑 host 單元測試)。
- 規格寫下完整的模組分層表 (之後各 change 加入的 `:domain`、`:capabilities`、`:interop-probe`、`:data`、`:migration`、`:presentation`、`:network` 都先列出允許的依賴)，以 Gradle 任務在建置時檢查；對 Swift 公開的是 `:bridge` 的公開 API 與它提到的宣告，`:domain`、`:network` 與第三方套件設為隱藏；涵蓋每個產生模組的 Swift 介面摘要提交進 repo，並由可離開 Xcode 執行的 Gradle 任務檢查不含 `BigDecimal`、`StateFlow` 與泛型。
- iOS App target 加一個在編譯前、每次建置都執行的 Run Script，呼叫 `./gradlew :bridge:embedSwiftExportForXcode`；`BuyLedgerApp.init` 呼叫 `initKoin()`。同一個 target 只用 Swift Export，不連結 Objective-C 匯出的 framework。
- Koin 的共用 module 在 Android host 測試以 `verify()` 檢查；iOS 端以模擬器測試呼叫 `initKoin()` 後逐一呼叫取用函式；測試以 `koinApplication` 建立的獨立環境取得共用物件，不碰全域容器。
- CI 新增共用模組的 job (Android host 測試與 iOS 模擬器測試)，既有 iOS job 加裝釘選版本的 JDK。
- 新增 `shared/CLAUDE.md` 與 `shared/README.md`，更新 root 與 `apps/ios` 的 README 建置說明。

## Non-Goals (optional)

寫在 design.md 的 Goals / Non-Goals。

## Alternatives Considered (optional)

- **Gradle 根放在 repo 根目錄**：Android App 與共用模組可以同一個 build，但 repo 根目錄依 `monorepo-layout` 只放平台中立內容，Gradle 設定檔會讓根目錄偏向 Android；改由 `apps/android` 以組合建置 (`includeBuild`) 引用 `shared/`。
- **先只做 `jvm()` target 跑測試，Android target 等 Phase 5**：Android 可能晚於 3.0.0，期間 `androidMain` 的實作 (資料庫驅動、照片目錄、SHA-256) 沒有編譯就會累積問題；從一開始就宣告 Android target，CI 的 ubuntu runner 本來就有 Android SDK。
- **Objective-C 匯出加 XCFramework**：計畫已決定以 Swift Export 為預設，Objective-C 匯出只當備案 (見 `03`)。

## Impact

- Affected specs: `kmp-shared-module` (新)、`ci-guardrails`、`kmp-migration-governance` (下一個 change 不等前一個 PR 合併)
- Affected code:
  - Modified: `apps/ios/BuyLedger.xcodeproj/project.xcproj`、`apps/ios/BuyLedger/App/BuyLedgerApp.swift`、`.github/workflows/ci.yml`、`.gitignore`、`CLAUDE.md`、`README.md`、`apps/ios/README.md`、`apps/ios/BuyLedger/App/AppLaunchConfigurator.swift`
  - New: `shared/settings.gradle.kts`、`shared/build.gradle.kts`、`shared/gradle/libs.versions.toml`、`shared/gradlew` 與 wrapper、`shared/build-logic/`、`apps/ios/scripts/embed-kotlin-shared.sh`、`shared/core-model/`、`shared/bridge/`、`shared/CLAUDE.md`、`shared/README.md`、`shared/bridge/api/BuyLedgerShared.swift-api.txt`、`apps/ios/BuyLedgerTests/SharedBridge/SharedBridgeTests.swift`
  - Removed: 無
