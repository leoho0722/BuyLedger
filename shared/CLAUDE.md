# 共用模組 (shared) 協作指引

跨平台通用規範見根目錄 [`CLAUDE.md`](../CLAUDE.md)；建置指令、模組清單與排錯見 [`README.md`](README.md)。完整需求見 `openspec/` 的 `kmp-shared-module` 規格。

## 模組與依賴

- **模組只能依賴較低層的模組**，`./gradlew checkModuleLayers` 會擋下違規。
  - 新增模組時同時改三處：`settings.gradle.kts`、`build-logic` 的 `ModuleLayers`、`kmp-shared-module` 規格的模組表。
- **模組一律套用 `buyledger.shared-module` 外掛**，target、SDK 版本與 Swift 模組名稱都由它決定，各模組不自行設定。
  - 套件是 `com.leoho.buyledger.shared.<模組名去掉連字號>`，Swift 模組名是 `BuyLedgerShared<模組名的大駝峰>`，例如 `:core-model` 是 `BuyLedgerSharedCoreModel`；`:bridge` 是 `BuyLedgerShared`。
- **Kotlin、Gradle 與 AGP 版本釘在 `gradle/libs.versions.toml` 與 wrapper，三者要一起升**：Kotlin 每個版本只支援特定範圍的 Gradle 與 AGP。
  - Swift Export 還是 Beta，Kotlin 的修補版也可能改變產生的 Swift 介面，所以升級另開 PR，並檢查介面摘要的差異。

## 對 Swift 公開的介面

- **只有 `:bridge` 決定 Swift 看得到什麼**：它的公開宣告，加上這些宣告提到的其他模組型別。
  - `:bridge` 以 `implementation` 依賴其他模組；改成 `api` 會把整個模組匯出。
  - `commonMain` 與 `iosMain` 中不給 Swift 用的宣告寫 `internal`，包含只給 `androidMain` 或測試用的。
- **`:bridge` 只放 Koin 定義、轉呼叫的入口與組態值型別**：跨平台介面、值型別與對映放在擁有該概念的模組，不為了讓 Swift 測試比對結果而新增入口，兩端的一致性以 `fixtures/` 的對照資料各自驗證。
- **公開介面不可出現 `BigDecimal`、`StateFlow`、泛型、`Any`、Koin 或其他第三方型別**，不論宣告在哪個模組；`checkSwiftInterface` 會擋下。
  - 金額、費率與比例以 `CanonicalDecimal` 的字串交給 Swift，由 Swift 轉成 `Decimal`；`BigDecimal` 到 Swift 是無法使用的空型別。
  - 參數型別帶泛型的函式 (例如 `Box<String>`) 不會報錯，只會從 Swift 介面消失，新增入口後要確認摘要裡有它。
- **`:bridge` 直接依賴的第三方套件 (coroutines 除外) 與 `:domain` 設為 `HIDDEN`**，`xcodeIntegration` 與 `swiftPackageIntegration` 兩邊都要設：只設一邊時，檢查讀到的介面和 App 實際編譯的不同。
- **改動公開介面時執行 `./gradlew :bridge:updateSwiftInterface`，摘要 `bridge/api/BuyLedgerShared.swift-api.txt` 一起提交**，不手動修改。
- **例外不可跨到 Swift**：沒有接住的 Kotlin 例外會讓 App 直接終止，失敗以結果型別或 `null` 表達。

## 依賴注入

- **Koin 只出現在 `:bridge`**：其他模組以建構子接收依賴，module 定義都放在 `:bridge`。
  - module 寫成函式，不寫成 `val`：Koin 的單例存在 `Module` 物件裡，重複使用同一個 `Module` 會讓測試環境和全域容器共用單例。
- **Swift 只透過不帶泛型的函式取用物件**：App 用 `initKoin()` 建立一次全域容器，測試用 `makeSharedEnvironment` 建立自己的環境，不重設全域容器。
- **對外提供的型別都要加進 `CoreModuleVerifyTest` 的 `ExposedTypes`**：Koin 的 `verify()` 只檢查建構子參數，沒有列進去的型別漏註冊時測試不會失敗。
- **時間與識別碼一律注入 `Clock` 與 `IdGenerator`**：`Clock.System` 與 `Uuid.random()` 只出現在 `CoreModule.kt`。
  - 識別碼用大寫 UUID，和 Swift 的 `UUID().uuidString` 相同，兩端寫進同一份資料時才比得起來。

## 測試

- 兩個平台都要成立的行為寫在 `commonTest`；Koin 的 `verify()` 只能在 JVM 執行，放 `androidHostTest`。
- 測試命名與結構比照 iOS：`方法_情境_預期結果`，本體分 Given / When / Then。
