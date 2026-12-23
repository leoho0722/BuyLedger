## Summary

以 Kotlin 重寫 Swift 的領域模型與財務公式 (訂單摘要、費用計算與帶入、收入歸屬、開團摘要與自動收單、總覽、分析、報價、客戶列，以及訂單值的合併與改名)，用 `01` 錄製的 10 個對照主題加上本 change 新增的 2 個，在 Android host 與 iOS 模擬器兩種 target 驗證結果與 Swift 相同；Phase 1 依固定收尾順序出 2.6.0，並量測 App 體積與啟動時間。iOS 畫面仍使用 Swift 公式。

## Motivation

計畫的 Phase 1 要讓「公式在 Kotlin」成為之後所有階段的基礎：`05` 的資料庫 repository 要用 Kotlin 的訂單合併與改名規則寫入，`07` 的影子期雙寫要讓 Kotlin 對同一個操作算出相同結果，`09` 起 iOS 畫面改用 Kotlin 公式。公式若在這一步沒有對齊，之後每一階段的比對不符都分不清是資料問題還是公式問題。

本 change 也處理幾個 Swift 與 Kotlin 不能直接對應的地方：

- Swift `Decimal` 的除法是 38 到 39 位有效數字的截斷值，位數隨運算元改變，Kotlin 用任何單一 `DecimalMode` 都重現不了。`01` 已依使用者決定 (2026-12-22) 在 Swift 公式層明訂捨入 (合併費率以百分比捨入到兩位、只顯示的比例捨入到小數 10 位)，並再決定三項修正 (2026-12-23：費率相同的合併沿用原費率、主檔表單的費率捨入到百分比兩位、報價的外幣換算改成相加後除以匯率一次)；Kotlin 照同一組規則實作，加減乘精確，除法只經寫明位數與捨入方式的共用函式。
- 名稱排序用 `localizedStandardCompare`，結果隨系統語系改變，Kotlin 共用程式碼沒有對應的在地化排序。
- 月份、週、熱度圖與開團自動收單依賴 `Calendar` 與時區。
- 名稱是否相同：Swift 的字串比較採 Unicode 正規等價，Kotlin 比 code unit，混用組合與分解寫法的名稱分組結果會不同；共用程式碼以一個共用函式採同一條規則。
- 去頭尾空白：Kotlin 的 `trim()` 與 Swift 的 `.whitespacesAndNewlines` 沒有文件保證是同一組字元。

資料安全條件：Kotlin 公式在本 change 不被 App 的任何畫面或寫入路徑呼叫，也不對 Swift 可見 (`:bridge` 以隱藏的 `implementation` 相依引用 `:domain`)。2.6.0 另帶 `01` 的 Swift 公式捨入、月目標百分比、報價換算與排序規則：之後合併的訂單與在主檔表單新輸入的費率只保留 4 位小數，寫入的值與 2.5.0 不同；2.6.0 不改 schema，不需要安裝前的裝置備份 (使用者決定 (2026-12-22))；既有訂單不改寫。回退方式：從 TestFlight 裝回 2.5.0 (422) (開工閘門確認它在觀察期內不會過期)，2.6.0 期間新合併的訂單與新輸入的主檔費率最多 4 位小數，2.5.0 照常讀取。

## Proposed Solution

- `:core-model` 加入領域值型別 (訂單、客戶、商品項目、費用、費用項目、訂單來源、付款方式、開團、匯率快照與各列舉，列舉值與 Swift 的 raw value 相同；`CurrencyCode` 是開放集合的值型別，不是列舉)、`LedgerDecimal` (公式層明訂的除法與捨入) 與共用的去空白函式；新增 `:domain` 模組放公式與訂單值的變換 (含 `Campaign.evaluatingAutoClose`)。
- 名稱排序經注入的 `NameCollator` 介面：Kotlin 測試用與 fixture 名稱相容的實作，iOS 在本 change 以 iosMain 呼叫 `localizedStandardCompare` 實作 (與 Swift 同一個 API，不需要 Swift 類別)，Android 在 `14` 以 ICU 實作。客戶列、分析類別與開團毛利排行依金額排序，同分時以注入的 `NameCollator` 比較名稱 (使用者決定 (2026-12-22、2026-12-23)，`01` 先改 Swift)。
- 新增兩個 fixture 主題 `order-mutation` 與 `fee-entry-editing` (由 Swift 現行實作錄製，沿用 `01` 的錄製機制)，涵蓋備註合併的四個分支、照片順序與去空白，讓 `05` 的寫入語意有共同基準。
- `shared/build-logic/` 的 convention plugin 依「主題對模組」的對應表，把 `shared/fixtures/parity/*.json` 轉成各模組的 `commonTest` 原始碼 (`:core-model` 取 `decimal-arithmetic`，`:domain` 取其餘 11 個)，每個檔案只能對應一個模組，大檔分段內嵌以避開 JVM 單一字串常數的長度上限；Kotlin 對照測試在 Android host 與 `iosSimulatorArm64` 都執行，CI 的 `shared-tests` job 一併跑。
- `:bridge` 以 `implementation` 依賴 `:domain` 並設為隱藏，`checkSwiftInterface` 確認 Swift 介面沒有多出任何宣告。
- Phase 1 收尾依 `kmp-migration-governance` 的固定順序：版號 2.6.0 隨本 change 的 PR 合併 → 從 feature branch 以發版腳本上傳並標 tag → 檢查 App Store Connect 的隱私清單回報 → 使用者實機確認 (2.6.0 不需安裝前備份) → 量測 2.5.0 對 2.6.0 的 App 體積與啟動時間 → 最後 archive。

## Non-Goals (optional)

寫在 design.md 的 Goals / Non-Goals。

## Alternatives Considered (optional)

- **Kotlin 測試在執行時讀 repo 裡的 JSON 檔**：Android host 測試可以，但 iOS 模擬器上的 Kotlin/Native 測試行程讀不到 repo 路徑；改由 Gradle 在建置時把 JSON 內嵌成測試原始碼，兩種 target 讀到同一份內容。
- **Kotlin 端用 `Double` 計算金額**：會讓對照測試在小數位上失敗，也違反計畫「金額用 `BigDecimal`」的決定。
- **在 Kotlin 用固定字元順序排序名稱，iOS 接受順序不同**：清單順序會在 `09` 換成共用 Store 時改變，使用者看得到；改由平台提供排序實作。
- **Kotlin 以單一 `DecimalMode` 模擬 Swift `Decimal`** (本 change 原本的做法)：實測 Swift 的除法位數隨運算元改變，模擬不出來；改由 `01` 在公式層明訂捨入 (使用者決定 (2026-12-22))。
- **fixture 產生器只服務 `:domain`**：`05` 在同一目錄加的主題會被 `:domain` 誤收，`:data` 也取不到；改成依對應表分給各模組。

## Impact

- Affected specs: `financial-formula-parity` (加 Kotlin 端需求)、`kmp-shared-module` (加 `:domain` 模組與領域值型別的規則)、`kmp-migration-governance` (合併進 feature branch 的 PR 不再詢問使用者)
- Affected code:
  - Modified: `shared/settings.gradle.kts`、`shared/build.gradle.kts` (註冊 `checkParityFixtures`)、`shared/gradle/libs.versions.toml`、`shared/core-model/`、`shared/bridge/` (相依與 iosMain 的名稱排序註冊)、`shared/README.md`、`shared/CLAUDE.md`、`shared/fixtures/parity/README.md`、`README.md` (`shared/` 的結構)、`apps/ios/BuyLedgerTests/Parity/` (新主題的錄製與比對)、`apps/ios/BuyLedgerTests/SharedBridge/SharedBridgeTests.swift` (移除 `normalizeDecimalString` 的測試)、`apps/ios/BuyLedger.xcodeproj/project.xcproj` (版號 2.6.0)、`apps/ios/BuyLedger/Resources/PrivacyInfo.xcprivacy` (只在 App Store Connect 回報缺少申報時)、`.github/workflows/ci.yml`
  - New: `shared/domain/`、`shared/fixtures/parity/order-mutation.json`、`shared/fixtures/parity/fee-entry-editing.json`、`shared/parity-support/` (讀取與比對 fixture 的測試程式)、`shared/build-logic/` (fixture 轉測試原始碼的 convention plugin 與主題對模組的對應表)
  - Removed: 無
