KMP 遷移第 3 個 change (Phase 1 第二段)，分支 `kmp/phase-1-shared-foundation-03` 從 `02` 的 PR 分支切出，不等前面的 PR 合併。驗證結果是 Phase 2 與 Phase 4 的進場條件 (`kmp-migration-governance`)。

**分工**：實作者為主對話；composite build 的驗證由子代理在 repo 外的副本執行。審查者為未參與實作的子代理。App 體積的量測移到 `04` (2.6.0 由 `04` 合併後才出)。

**平行組**：2.x 與 3.x 改同一組檔案 (`shared/interop-probe/`、`apps/ios/BuyLedgerTests/SharedBridge/`)，依序進行；3.6 與 3.7 不改 repo，可與其他任務平行；4.1 只改 `shared/build-logic/`，4.2 只新增守門測試，兩者的檔案不重疊，但 4.2 讀 4.1 產生的摘要格式。

**提交與 PR**：審查與受影響的測試通過後，提交、推送與開 PR 直接進行；合併 PR 由使用者進行。代選的決定寫進本目錄的 `decisions.md`。

## 1. 開工閘門

- [x] 1.1 核對前提：分支從 `02` 已 archive 的提交切出；`SharedBridgeTests` 在目前分支 0 失敗；`shared/bridge/api/BuyLedgerShared.swift-api.txt` 存在。驗證：紀錄列出 commit 與測試結果。

## 2. 驗證模組

- [x] 2.1 [after: 1.1] (在同一條分支上改) 依 design「驗證模組只在 Debug 建置連結」讓 `ModuleLayers` 決定每個模組的平台，並新增只有 iOS 的 `:interop-probe`；進入點放在 `:bridge` 的 `src/iosDebugMain/kotlin`，只在 `buyledger.debugBridge=true` 時加入。驗證：`ModuleLayersTest` 通過；不帶屬性時 `:bridge` 的依賴不含 `:interop-probe`，`checkSwiftInterface` 通過。
- [x] 2.2 [after: 2.1] (驗證要 `import` 2.1 的模組) `embed-kotlin-shared.sh` 在 `CONFIGURATION` 為 `Debug` 時傳入 `buyledger.debugBridge=true`。驗證：測試能 `import BuyLedgerSharedInteropProbe`；測試 bundle 沒有自己定義 Kotlin runtime 的符號；以 Release 設定對實機目標建置成功，產物沒有 `BuyLedgerSharedInteropProbe`。

## 3. 互通驗證

- [x] 3.1 [after: 2.2] (Debug 建置才看得到驗證模組) 依 design「驗證結果決定介面形狀」撰寫例外、取消、`Sendable` 與 `StateFlow` 的測試，並以手動實驗確認取消與送出、取消與回傳同時發生時的結果。驗證：測試執行數大於 0 且全部通過；讓 spec「Kotlin exceptions do not cross into Swift」、「Swift-facing streams are declared as Flow with a current-value accessor」、「One-time outputs stay in Kotlin until Swift takes them」、「Kotlin objects cross Swift concurrency domains only through declared wrappers」的依據成立。
- [x] 3.2 [after: 3.1] (同一組檔案) 依 design「Swift 往 Kotlin 的串流與併發邊界」與「Kotlin 呼叫平台成員時的取消與失敗」撰寫 Swift 實作同步成員、`suspend` 成員、回呼形式與串流的測試，含錯誤與取消。驗證：同 3.1；讓 spec「Swift implementations of shared interfaces report failures as values」、「Kotlin code that calls platform members handles late results and cancellation」與「Swift pushes stream values into Kotlin through a Kotlin-provided type」的依據成立。
- [x] 3.3 [after: 3.2] (同一組檔案) 撰寫型別對應與字串來回的測試，並以手動實驗確認同名型別、Kotlin 新增 case 與隱藏模組的結果，實驗後還原。驗證：同 3.1；`git status --short` 沒有實驗留下的檔案。
- [x] 3.4 [after: 3.3] (同一組檔案) 依 design「二進位內容以檔案路徑跨界」撰寫二進位內容與 5,000 筆集合的測試並輸出時間。驗證：同 3.1；讓 spec「Binary content crosses the boundary as file paths」的依據成立。
- [x] 3.5 [after: 3.4] (避免暫時程式碼混進其他測試) 依 design「會讓行程終止的行為以手動實驗驗證」以手動實驗確認非 `suspend` 函式拋出未接住的例外時行程終止。驗證：紀錄寫明步驟、結果、Kotlin 版本與日期；暫時程式碼已移除。
- [x] 3.6 [after: 1.1] (只查文件，不改檔) 依 design「維持直接整合，不改用 Swift package」查證 Swift Export 產生的 Swift package 是否適用於 App target。驗證：紀錄寫明文件來源與結論。
- [x] 3.7 [after: 1.1] (在 repo 外的副本執行) 驗證 Android App 以 composite build 使用 `shared` 的必要設定。驗證：`:app:assembleDebug` 與 `assembleRelease` 成功，設定寫進 `14-android-app-foundation`。
- [x] 3.8 [after: 3.4] (用到同一組探測檔) 依 design「Kotlin 2.5.0 不會釋放交給 Swift 的物件，建置時補上標註」新增 `FixSwiftRuntimeHeader` 與 `lifetime_*` 測試。驗證：`SwiftRuntimeHeaderTest` 通過；`lifetime_*` 通過，拿掉修正時三項都失敗；讓 spec「Objects that cross the boundary are released after their last use」成立。

## 4. 結果與規則

- [x] 4.1 [after: 2.1] (同樣改 `shared/build-logic/`) 依 design「介面摘要與檢查規則」讓摘要的套件模組只列型別名稱，並禁止 Kotlin 陣列與 `SharedFlow`；讓 `kmp-shared-module` 規格「Only the bridge module is visible to Swift」的修改成立。驗證：`SwiftInterfaceTest` 通過，重新產生的摘要自己的模組宣告不變。
- [x] 4.2 [after: 3.3, 4.1] (3.3 的同名結論；4.1 的摘要格式) 依 design「名稱不與 App 型別相撞」在 `apps/ios/BuyLedgerTests/Guards/` 新增兩項檢查：頂層型別名不與 App 型別相同、每個進入點與 `:bridge` 型別的方法都有 `SharedBridge` 測試呼叫。讓 spec「Short Swift names do not collide with app type names」與「Every Swift-visible bridge function has a Swift test」成立。驗證：目前程式碼通過且比對的數量大於 0；摘要暫時加入 `LedgerOrder` 頂層型別與沒有測試的函式時各自失敗，還原後通過。
- [x] 4.3 [after: 3.5, 3.6, 3.7, 3.8, 4.2] (要等全部結果) 依 design「結果的三個落點」寫 `shared/README.md` 的結果表與升級 Kotlin 的步驟、`shared/CLAUDE.md` 的規則、`apps/ios/CLAUDE.md` 的指向。讓 spec「Swift-facing APIs carry no generic type parameters」、「Monetary values cross the boundary as canonical decimal strings」、「Long-lived shared work ends through an explicit call」、「Values from shared calls update UI state on the main actor」與「Interop findings are recorded and re-verified on Kotlin upgrades」可被照做。驗證：表中每一列都有證據。

## 5. 驗收與合併

- [x] 5.1 [after: 4.3] (全部完成後才驗收) 主對話跑 `SwiftExportCoroutineTests`、`SwiftExportPlatformTests`、`SwiftExportValueTests`、`SwiftExportLifetimeTests`、`SharedBridgeTests`、`Guards` 的新測試、`TestSuiteIntegrityTests` 與 `cd shared && ./gradlew check`。驗證：全部 0 失敗且執行數大於 0。
- [x] 5.2 [after: 5.1] (審查跑過測試的版本) 由未參與實作的子代理以 `/code-review` 審查完整 diff，`fable-arch-reviewer` 審查架構，範圍從 `02` 的 archive 提交起算。驗證：審查者、發現與處理寫進紀錄。
- [x] 5.3 [after: 5.2] (以審查後的 diff 檢查) 依 root `CLAUDE.md`「文件同步」逐列檢查 `git status --short`。驗證：紀錄寫明結論。
- [x] 5.4 [after: 5.3] (文件同步後才提交) 提交、archive、推送並開 PR (`kmp/phase-1-shared-foundation-03` → `features/kmp-3.0.0`)，寫明要先合併的 PR；由使用者合併。驗證：PR 的 CI 全部通過。
- [x] 5.5 [after: 5.4] (要先有定案的規則) 依實測結果更新暫存中的 `06`、`09` 至 `15`：非同步成員改 `suspend`、一次性輸出改為取走、串流改推送物件、命名規則與 composite build 設定。驗證：每個 change `spectra validate` 通過後放回暫存。

## 執行紀錄

代選的決定寫在 `decisions.md`，互通結果寫在 `shared/README.md`「Swift Export 互通實測」，這裡只記驗證結果。環境都是 Kotlin 2.5.0、iPhone 17 模擬器 (iOS 27.2)、Debug 建置。

- **1.1 (2026-12-23)**：分支自 `02` 的 archive 提交 `ca820c91` 切出；`SharedBridgeTests` 3 個測試 0 失敗；介面摘要存在。
- **2.1 (2026-12-23)**：不帶屬性時，編譯與連結用的設定都沒有 `:interop-probe`；只有 Gradle 內部列出整個 build 所有專案的 `swiftPMDependenciesForLockFilesMetadataClasspath` 提到它。介面摘要不含驗證模組。
- **2.2 (2026-12-23)**：測試 bundle 自己定義的 Kotlin 函式符號 0 個，`KotlinBase` 是外部參照。以 Release 設定對實機目標建置成功，建置時沒有加入驗證模組，App 執行檔與產物都找不到 `InteropProbe`，`KotlinBase.h` 的兩個方法都有補上的標註。
- **3.1 至 3.4 (2026-12-23)**：四個 `SwiftExport*Tests` 共 31 個測試 0 失敗，其中併發與釋放的 22 個重複 20 次仍通過。三項處理各自拿掉時，對應的測試失敗：`NonCancellable`、分辨 Swift 自行拋出的取消、取消時通知 Swift 的回呼工作。
  - 取消與回傳並行 500 次：函式內切換 dispatcher 時 Kotlin 產生 486 個值、Swift 收到 484 個；沒有切換時兩邊都是 302 個。
  - 沒有 `await` 也沒有 `autoreleasepool` 的迴圈讀取 200 次狀態，迴圈結束後 200 個物件都還在，主執行緒與背景相同；加上 `await` 時只留 1 個。
- **3.1 至 3.4 編譯不過的寫法與訊息**：
  - 在 `Task` 直接捕捉 Kotlin 物件：`sending value of non-Sendable type '() async throws -> Void' risks causing data races`。
  - 包裝型別用儲存屬性，`@MainActor` 類別持有它並呼叫 `async` 函式：`sending 'self.probe.object' risks causing data races`；改成計算屬性後通過。
  - `:bridge` 宣告 `LedgerOrder`，測試檔同時 `import` 兩個模組：`ambiguous use of 'LedgerOrder'`。
  - Kotlin 列舉加一個 case：`switch must be exhaustive`。
- **3.5 (2026-12-23)**：從 Swift 呼叫內容只有 `error("sync boom")` 的非 `suspend` 函式，log 出現 `Uncaught Kotlin exception: kotlin.IllegalStateException: sync boom`，行程終止。把 `:core-model` 設為 `HIDDEN`：沒有進入點提到它時建置成功；有進入點提到它的型別時仍可編譯，呼叫時以 `Fatal error` 終止。實驗後與實驗前的檔案快照比對，內容相同。
- **3.6 (2026-12-23)**：依 Kotlin 官方文件 (Context7)，匯出的 Swift package 可以加進 App target，最低 iOS 18。
- **3.7 (2026-12-23)**：由子代理在 repo 外的副本實際執行 Gradle；沒有驗證 Linux 主機、Compose、KSP 與 R8。
- **3.8 (2026-12-23)**：修正前 200 個各 1 MB 的物件全部沒有釋放，記憶體由 43 MB 升到 237 MB；沒有交給 Swift 的對照組 200 個全部釋放。修正後 200 個全部釋放，記憶體回到 43 MB。拿掉修正時 `lifetime_*` 三項都失敗。
- **4.1 (2026-12-23)**：`build-logic` 25 個測試通過，新增與修改的測試先失敗再通過；重新產生的摘要只有標準函式庫那一段改變。
- **4.2 (2026-12-23)**：`SharedBridgeInterfaceTests` 6 個測試通過；摘要加入 `LedgerOrder` 頂層型別、`untestedEntry()`、`SharedEnvironment.untestedMember()`，以及和驗證模組測試同名的 `SharedEnvironment.cancel()` 時，檢查各自失敗並列出名稱，還原後內容相同。
- **5.1 (2026-12-23)**：審查修正之後重跑。`./gradlew check` 45 個測試 0 失敗；四個 `SwiftExport*Tests`、`SharedBridgeTests`、`SharedBridgeInterfaceTests` 與 `TestSuiteIntegrityTests` 共 46 個測試 0 失敗 (複查的修正之後再跑一次，結果相同)。以 Release 設定對實機目標封存 (不簽章) 成功，標頭檔檢查通過，App 執行檔與封存內容都找不到 `InteropProbe`；停用標頭檔修正時，建置以「KotlinBase.h 沒有 KT-90382 的修正」失敗。
- **5.2 (2026-12-23)**：範圍為 `ca820c91` 之後的全部改動，審查者都沒有參與實作。
  - `/code-review high` (general-purpose 子代理)：15 項 (中 5、低 10)，沒有正式程式碼的錯誤，全部處理。主要的有：「Swift 讀不到 Kotlin 陣列」的結論是錯的 (缺少 `import KotlinStdlib`)，規則改為避免逐元素跨界；Kotlin 逾時或取消後仍會等 Swift 結束並收到結果，補上規則與測試 (`decisions.md` I4)；Swift 自行拋出取消會被當成取消，補上分辨方式；守門測試只比對進入點，補上 `:bridge` 型別的方法；標頭檔檢查只看得到方法、看不到整個宣告，改為比對宣告。
  - `fable-arch-reviewer` 子代理 (xhigh)：必修 2 項，同步成員的呼叫執行緒與 `09`、`10` 的規劃矛盾 (`decisions.md` I5)、部分結論沒有寫進結果表；建議 8 項全部採用，屬於之後 change 的寫進暫存中的規劃。
  - 修正後由同一位程式碼審查者複查：15 項都已處理，修正沒有帶進新的程式碼錯誤；另提出 6 項 (中 1、低 5)，全部處理。不可取消的呼叫要連同記錄放在一起，規則原本沒寫；守門測試把驗證模組測試裡的 `task.cancel()` 當成 `:bridge` 的方法已有測試，改為不看 `SwiftExport*` 檔，並補上 `open`、`final` 與反引號名稱的函式；畫面的 Store 只能提供同步函式與 `Flow`；其餘是兩處 `switch` 排版、一個等待時間太短的測試與一處註解。
- **5.3 (2026-12-23)**：有影響，已同步。`shared/README.md` (結果表、KT-90382、升級步驟、疑難排解)、`shared/CLAUDE.md` (跨語言介面規則)、`apps/ios/CLAUDE.md` (指向)；`.github/workflows/ci.yml` 的時限、root `README.md` 與 `CLAUDE.md` 確認無文件影響。
- **5.4 (2026-12-23)**：PR #29 已開，寫明先合併 #27、#28；CI 的 iOS 單元測試、Android host 測試與 iOS 模擬器測試全部通過。合併由使用者進行。
- **5.5 (2026-12-23)**：分兩輪更新暫存中的 `06`、`07`、`09` 至 `15`，第二輪併入審查的建議。每個 change `spectra validate` 通過；`12`、`13`、`15` 仍有原本就在的 archive 順序提示。
- **沒有自動測試的情境與理由**：
  - spectra-exclude: swift-export-interop / A shared operation fails | 介面設計規則；正式的共用操作由 `06` 起加入，屆時各自測試失敗結果
  - spectra-exclude: swift-export-interop / The Swift implementation hits an error | 同上；正式的平台介面由 `09`、`10` 加入
  - spectra-exclude: swift-export-interop / Designing a new Swift-implemented interface | 設計規則，審查時確認
  - spectra-exclude: swift-export-interop / Exposing a feature state to Swift | 共用 Store 由 `09` 建立；`stateFlow_*` 驗證依據的行為
  - spectra-exclude: swift-export-interop / Exposing a generic store | 同上；失去型別的泛型由 `checkSwiftInterface` 擋下
  - spectra-exclude: swift-export-interop / Reading an order amount in Swift | 訂單的 Swift adapter 由 `07` 建立；`SharedBridgeTests` 已比對兩端的正規化結果
  - spectra-exclude: swift-export-interop / An unparsable amount | 同上
  - spectra-exclude: swift-export-interop / A screen stops listening while an output is produced | 取走輸出的介面由 `09` 建立並測試
  - spectra-exclude: swift-export-interop / A screen owning a shared store disappears | 同上
  - spectra-exclude: swift-export-interop / A stream element arrives | 同上
  - spectra-exclude: swift-export-interop / Upgrading the Kotlin patch version | 開發流程規則，步驟寫在 `shared/README.md`
  - spectra-exclude: swift-export-interop / Archiving a Release build | 建置設定，單元測試只在 Debug 執行；5.1 以封存建置確認
  - spectra-exclude: kmp-shared-module / A domain type is used by a hidden module only | `:domain` 由 `04` 建立，屆時由介面摘要確認
  - spectra-exclude: kmp-shared-module / The bridge API mentions an interface of another module | `:capabilities` 由 `10` 建立；本 change 的測試已經從 Swift 使用 `:interop-probe` 的介面與型別
  - spectra-exclude: kmp-shared-module / A declaration that the bridge API does not mention | `checkSwiftInterface` 比對提交的摘要就會擋下
  - spectra-exclude: kmp-shared-module / Running the interface check outside Xcode | 檢查本身就在終端機與 CI 執行
  - spectra-exclude: kmp-shared-module / Upgrading Kotlin changes the generated interface | `checkSwiftInterface` 比對提交的摘要就會擋下
