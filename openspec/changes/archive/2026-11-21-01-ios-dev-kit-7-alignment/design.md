## Context

ios-dev-kit 7.0.0 (skills-registry commit `62b3eaf`，2026-11-20 發布，已安裝) 定案 BuyLedger 在 `02-fee-items-and-lookups` 期間回報的 17 項條文缺口。kit 的發布訊息說明，這次升大版號，是因為兩處既有寫法會變成違規：`<Type>+<Feature>.swift` 的區名，以及 `Action.notice` 的位置。2026-11-20 由 t17 (`opus-xhigh-reviewer`，正式程式碼與規則文件) 與 t1p (`fable-arch-reviewer`，測試) 依 `git diff 2fd0df0 62b3eaf -- ios-dev-kit` 唯讀盤點 HEAD `16bb829b`，主對話比對盤點前後的 `git status`，兩位都沒有改檔。

盤點結果 (都是讀檔與腳本比對，沒有 build；數字是實際計數)：

| 條文 | 正式程式碼 | 測試 |
| --- | --- | --- |
| 1 帶 `state:` 的 `$store.scope` 綁定 | 30 處、17 檔 | 0 |
| 2 無 case enum 以成員為單位 | 68 個成員必修，判斷不明 8 組 | 239 個單一呼叫型別成員 |
| 4 closure 展開後的同函式重複 | 6 處 (含 `FeeBackfill`) | 3 組 (待 kit) |
| 5 `guard` 的 `else` return 業務呼叫 | 4 處，判斷不明 13 處 | 0 |
| 6 行程內不變的衍生值 | 1 處 | 1 處 |
| 8 `Action` 與 `core` 順序 | 3 個 Feature | 0 |
| 9 doc 摘要 | 53 處 | 38 處 |
| 10 `<Type>+<Feature>.swift` 區名 | 2 檔 | 26 檔 |
| 12 Page Object 的 `@MainActor` | 不適用 | 24 個 Page Object、`ScreenProtocol`、`AppNavigator` |
| 13 alert 固定資料 | 不適用 | `static var` 4 處、放錯 TestSupport 5 組、重複 `static func` 2 組 |
| 14 `Destination.Action: Equatable` | 1 處 | 0 |
| 15 測試固定資料寫法 | 不適用 | 15 處 |

條文 3、7、11、16 兩端都沒有違規。

## Goals / Non-Goals

**Goals:**

- 已定案、範圍明確的條文 (1、4、5、6、8、9、10、12、13、14、15) 在全 repo 對齊 7.0.0，畫面與資料行為不變。
- 規則文件中與 7.0.0 矛盾的描述改成與 kit 一致。

**Non-Goals:**

- 條文 2 的成員搬遷：移到 `02-ios-dev-kit-7-namespace-members`。
- 送 kit 待定案的 13 個缺口；7.0.0 以前就有的違規；`AppLaunchConfigurator`、`BLUITestHarness`、`carriedNames` 的整理。詳見 proposal 的 Non-Goals。

## Decisions

### 拆成兩個 change，都在 03 之前完成

使用者 2026-11-20 選擇。條文 2 光正式程式碼就有 68 個成員要搬，其中 Orders 有 51 個會收回 `OrderListFeature` 等 Feature，而且有 7 個缺口在等 kit。其餘條文都已定案，可以立即開工。所以本 change 只做已定案的條文，條文 2 交給 `02-ios-dev-kit-7-namespace-members`，兩個都完成後才開始 `03-order-quote-fee-entries`。

考慮過的替代方案：
- 條文 2 排在 03 之後：03 會更早開工，但 03 新增在 Orders 的程式可能要再搬一次。
- 不拆，等 kit 全部定案：任務會超過 15 項。

### 替非自己的型別加功能的單一功能檔改用固定區名

**Supersedes**: test-suite-convention-alignment / 外部型別 extension 檔依功能分區

使用者 2026-11-20 同意推翻。原決定依當時 kit 原文，把 UI 測試 Support 的這類檔改成以功能名分區。7.0.0 改成：只有一個功能的 `<Type>+<Feature>.swift` 檔，以 Nested Types、Computed Properties、Internal Method、Private Method 等固定區名依存取層級分區；`<Type>+Extensions.swift` 維持依功能分區。本 change 依新條文改 28 檔 (正式程式碼 2 檔、測試 26 檔)。

同一個 extension 裡混放不同存取層級或成員種類的，依區名拆成多個 extension。同一種區名的多段 extension 合併成一段。

### Page Object 的 init 規則改成 kit 的寫法

主對話代定。`.claude/rules/ios-ui-tests.md` 寫「Page Object 的 init 只保存 `app`」，比 kit 嚴格，而 `RootNavigationScreen` 的 init 已經保存了 `AppNavigator(app:)`。7.0.0 允許 init 保存不操作畫面的輔助值，所以規則文件改成 kit 的寫法，程式不動。

### kit 8.0.0 的同類差異併入本 change

使用者 2026-11-21 決定。原本主對話代定的規則是：送 kit 的缺口若在實作完成後才定案就併入 02。kit 8.0.0 (`08e8de8`) 在本 change 12 項完成、尚未提交時發布，使用者改為把與本 change 已做條文同類、量小的差異併入本 change 再收尾 (4.1 至 4.7)。

分配依 t17、t1p 對 8.0.0 相對 7.0.0 差異的唯讀盤點 (2026-11-21，數字為實際計數)：
- 本 change：
  - `scope` 不帶 `state:` 標籤：正式程式碼 23 處、測試 1 處。
  - 以立即執行的 closure 建立的常數：2 處。
  - 測試內重複的 View builder：3 組。
  - 被作者自行寫成 `static` 的 helper 用到的固定資料：10 個，連同 helper。
  - 不帶參數的固定資料函式中屬純值型別的部分。
  - 開團與訂單編輯的 alert 區域字面值：22 處。
- `03-ios-dev-kit-8-test-fixtures` (暫名) (使用者 2026-11-21 決定)：
  - 一兩行的共用固定資料寫回使用處：約 476 處。
  - 三行以上重複固定資料的合併：166 組 480 處，分布 133 檔。
  - 固定時間相關的重複：161 處。

  量大，而且大多牽涉 TestSupport；排在 02 的命名空間搬遷之後做，才不會被兩個 change 來回改。
- 02 (主對話代定，依 t17 建議)：`FxRateSnapshot.fallback` 也是以立即執行的 closure 建立，但與 02 要搬的 `FxRates.toTWD` 是同一段程式碼，放 02 一起改。
- 回傳含 `@Shared`／`SharedReader` 的 State，或本體用 `withDependencies` 的不帶參數固定資料函式，共 15 個 (主對話代定，送 kit 確認中)：
  - 改成 stored property 會把建構移到測試型別的 init，早於測試內的 `withDependencies`；`@Shared` 也會在同一測試內共用 storage。
  - 所以視為「每次都要新的 reference 型別實例」，維持 `private func`，只把作者自行寫成 `static` 的改回 instance。

`LedgerOrder+Samples.sampleOrders` 維持 `static let` (主對話代定，4.6 審查時 t17 提出)：它由會產生 UUID 的 `LedgerOrderItem` init 與自訂工廠建立，不算字面值常數；但改成 computed 會讓每次存取的商品 id 都不同，`OrdersFeatureLoadAndSummaryTests` 兩次存取要相等的前提與 Preview 資料庫種子都會受影響，屬行為改變，不在本 change「只改寫法」的範圍，列入下次送 kit 的缺口。

`guard` 的 `else` 回傳 `.none`、`.send(.delegate(...))`、`.run { _ in await dismiss() }` 或只回傳這三種的方法，8.0.0 定案為合規，先前判斷不明的 13 處不用改。

### UI 驗收只跑會開關 sheet 或 alert 的資料夾

使用者 2026-11-20 決定。需要 UI 測試驗證的只有綁定寫法：單元測試只驗 reducer，snapshot 只拍靜態畫面，都不會實際開關 sheet 或 alert。其餘改動 (`Action` 順序、`guard`、抽方法、註解摘要、測試固定資料、擴充檔區名) 由單元測試與建置確認；Page Object 的 `@MainActor` 改標由 UI 測試 target 建置與受影響資料夾的執行涵蓋。所以兩台只跑 `apps/ios/BuyLedgerUITests/Tests/` 的 Orders、More、Campaigns、Tools、Forms (約 210 條，實際計數為 2026-11-20 HEAD 的 `func test` 數)，不跑 Customers、Dashboard、Insights、Navigation、Smoke (約 70 條)。iPad 的 sheet 以表單形式呈現、訂單寬版面走另一套版面，所以兩台都跑。

考慮過的替代方案：兩台完整 UI 回歸，多花約四分之一的時間，多涵蓋的資料夾不經過這次改寫的綁定。

### 8.0.0 部分的 UI 驗收：iPhone 完整回歸，iPad 只跑寬版面路徑

使用者 2026-11-21 決定，取代主對話先前代定的兩台都跑完整回歸。iPhone 17 跑完整 UI 回歸 (不含 `LaunchPerformanceTests`)，因為 4.1 的 `store.scope` 改寫涉及根導覽 `RootNavigationLayout` 的五個分頁、`MoreView` 的工具堆疊與訂單編輯的子區段，影響範圍涵蓋所有分頁，不沿用 3.3 的五個資料夾。iPad Air 11-inch (M4) 只跑 iPhone 測不到的寬版面路徑：`RootNavigationLayout`、`OrdersRegularListContent`、`OrdersRegularDetailColumn` 只在寬版面使用，對應 `Tests/Orders/Regular/` 與 `Tests/Navigation/` 兩個資料夾的全部類別；兩台共用的程式由 iPhone 回歸涵蓋，4.2 至 4.4 只改單元測試。起因是 iPad 完整回歸中途模擬器進入每次點擊都等待逾時的狀態 (見 4.7 紀錄)，而本節改動都是寫法調整。

### 行寬沿用專案以字元計的裁決

主對話代定。條文 9「合併後不超過 100 字元」依專案先前的裁決以字元計，中文字算 1 個字元，與 style 閘門的行寬檢查一致。t1p 標出的 17 處以顯示寬度計會超過 100 欄，照字元數合併。

### alert 固定資料改名去掉 `expected` 前綴

主對話代定，採用 kit 的建議。固定資料也會拿來當 Given 的初始狀態，所以本 change 搬動或合併的 alert 固定資料，名稱去掉 `expected` 前綴。沒有搬動的不改名。

## Implementation Contract

- 能力層級的可觀察行為不變：畫面、資料、文案與 accessibility identifier 都不變，不新增也不刪除 spec 情境。
- 各實作任務的完成條件：
  - 盤點列出的位置已依條文改寫。
  - 改到的檔整檔對齊 kit 7.0.0 與既有 style 閘門。
  - `swiftc -parse` 沒有錯誤。
  - 主對話以 iPhone 17 建置，並跑受影響的測試類別，0 失敗。
- 刪除 `CampaignEditFeature.Destination.Action` 的 `Equatable` 後，`CampaignEditFeature.Action` 宣告的 `Equatable` 合成不出來，要一併拿掉。若刪除後編譯失敗，而且無法以拿掉 `Action: Equatable` 解決，就停下，把錯誤回報 kit 維護 session。
- Page Object 改標 `@MainActor` 後，以完整 UI 測試建置確認沒有隔離錯誤。
- 最終驗收：
  - iPhone 17 (iOS 26.5) 上的完整單元測試 0 失敗。
  - 兩台 (iPhone 17、iPad Air 11-inch (M4)) 跑會開關 sheet 或 alert 的 UI 測試 (`Tests/` 的 Orders、More、Campaigns、Tools、Forms) 0 失敗，環境失敗依既有流程排除後重跑。
  - 兩位未參與實作的審查者逐檔做 style 閘門，必修項目修正。
- 4.1 至 4.7 (kit 8.0.0 的同類差異)：改到的檔整檔對齊 kit 8.0.0；`scope` 改寫後的子 store 行為不變 (TCA 1.26.2 的不帶標籤 overload 是同一個實作改名)；固定資料改成 stored property 時，確認建構不依賴測試內的 `withDependencies` 或 `@Shared` 的 storage，依賴的維持 `private func`。
- 4.7 的最終驗收：完整單元測試 0 失敗；iPhone 完整 UI 回歸與 iPad 寬版面路徑的類別 0 失敗，環境失敗依既有流程排除後重跑。
- 範圍邊界：只改盤點列出的位置與所在檔案的整檔對齊。盤點附帶列出的既有違規不在範圍內，除非它位在本 change 改到的檔案 (整檔對齊)。

## Risks / Trade-offs

- [綁定寫法改成 key path 的 optional chaining 後，sheet 或 alert 的呈現時序可能改變] → 兩台跑受影響資料夾的 UI 測試驗證每個目的地；有差異時先停下回報，不改測試去遷就。
- [Page Object 型別標 `@MainActor` 後，非隔離的呼叫端可能出現編譯錯誤] → 改完先建置 UI 測試 target；呼叫端都在 `@MainActor` 的 `XCTestCase` 內，預期不需改呼叫端，若需要則記在任務紀錄。
- [doc 摘要的精簡可能改掉重要說明] → 第二句的補充改寫成 `- Note:`，不直接刪除；審查者逐處核對。
- [`OrdersPresentationFeatureTestSupport` 整檔搬到 `Support/`，與 `OrdersFeatureTestSupport` 的 `failureNotice` 合併時可能遺漏呼叫端] → 合併後以完整單元測試建置確認；兩份內容先比對相同才合併。

## Migration Plan

不涉及資料或發版。實作順序見 tasks.md；回退以 git 還原本 change 的提交。

## Open Questions

- 2026-11-21 送 kit 的 7 個判斷不明：會 throw 的固定資料函式、掃描結果的 `static` 快取、含 `@Shared` 的 State 固定資料、帶參數的一兩行 helper、UI 種子識別碼、只因排版才三行的短值、引用變數的同形建構。定案前本 change 維持現狀；定案內容屬 `03-ios-dev-kit-8-test-fixtures` (暫名) 範圍的併入該 change。
