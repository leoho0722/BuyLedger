---
paths:
  - "apps/ios/BuyLedger/Features/**"
  - "apps/ios/BuyLedger/Shared/**"
  - "apps/ios/BuyLedger/Core/{Domain,Networking}/**"
  - "apps/ios/BuyLedger/**/*.xcstrings"
  - "apps/ios/BuyLedgerTests/Guards/LocalizationCatalog/*.swift"
  - "apps/ios/BuyLedgerTests/Guards/Scanning/*+SourceLiteralScan.swift"
  - "apps/ios/BuyLedgerTests/Guards/AccessibilityConventionScanTests.swift"
  - "apps/ios/BuyLedgerTests/Guards/DesignSystemSourceScan/**"
---

# iOS 無障礙與本地化

## Dynamic Type 與無障礙

- **無障礙字級改版面結構，不用縮放係數把字壓回去**：以 `dynamicTypeSize.isAccessibilitySize` 判斷 (不逐級列舉 case)，解除單行限制並降維 (多欄變單欄、橫排變堆疊)。
    - 不用 `minimumScaleFactor`／`lineLimit(1)` 抵銷使用者的字級設定。
    - 例外只有金額：改排到獨占一行後仍放不下時，用 `.blSingleLineAmount()` 維持單行並縮小，下限是放大後字級的一半；換行會把一個數字拆成兩段，比縮小更容易讀錯。能改排的先改排，不自行另寫縮放係數 (圓環圖的總額受圓環大小限制，由 `BLDonutChart` 自己設定，輔助使用字級的下限和它相同)。和文字寫在同一句的金額可以在文字之間換行，不套用。
    - 一般字級和名稱並排的金額也用 `.blSingleLineAmount()`，另加 `.layoutPriority(1)`：名稱太長時由名稱換行，金額不縮小 (參考 `InsightsCategoryCard`)。
    - `NavigationSplitView` 的欄寬由版面分配決定 (如訂單清單欄維持系統預設)，不套 `@ScaledMetric`，是下一條的例外：隨字級加寬會擠壓相鄰欄。欄寬因此不隨字級變大，欄內固定在捲動區外的區塊 (如 iPad 訂單清單欄的篩選區) 在輔助字級會被壓縮而重疊，要在 `isAccessibilitySize` 時併入捲動區 (參考 `OrdersRegularListColumn`)。
- **「名稱 + `Spacer` + 金額」橫列在輔助字級改為上下排列**：以 `AnyLayout` 在 `HStackLayout` 與 `VStackLayout` 間切換，間距用 token (參考 `CustomerListRow.detailLayout`)。
    - 改排之後朗讀順序跟著變時，以 `accessibilitySortPriority` 維持一般字級的順序 (參考 `CustomerTopCard.header`)。
    - 不以 `fixedSize` 讓金額單行：金額本身寬於卡片時會超出並被 `LKCard` 裁切。
    - `VStackLayout` 內的 `Spacer` 會撐出多餘高度：排列容器加 `.fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)`，`Spacer` 本身不加修飾 (包 `.frame(height:)` 會在 `HStack` 中搶空間)。
    - 只在輔助字級才需要的對齊 (如 `.multilineTextAlignment(.center)`) 以字級條件設定，標準字級維持預設 `.leading`：即使是單行文字，置中也會改變逗號字距，讓標準字級基準不符。
- **固定點數的尺寸一律 `@ScaledMetric`** (圖示、格高、欄寬、圖表直徑)：它需要 view 實例，`static let` 尺寸常數要改成實例屬性。
    - 元件參數本身已是 `@ScaledMetric` 時 (`BLSparkline.height`、`BLBarChart.height`)，呼叫端傳基準點數，不再包一層 `@ScaledMetric`：合成 `init` 會把傳入值當成基準再縮放一次，尺寸被乘上兩次縮放倍率。
    - 由 `DesignSystemSourceScanTests` 的規則十二守門，只辨識以單一識別字傳入的引數；傳入運算式或成員存取時人工確認。規則十二不接受 `// design-system-scan-exempt` 豁免標記，帶理由的標記也一樣失敗。
- **驗證特定字級用啟動參數，不改系統設定**：`--launch-args '-UIPreferredContentSizeCategoryName' --launch-args 'UICTContentSizeCategoryAccessibilityXXXL'`。
    - 常數名拼錯會靜默無效，套用後先截圖確認字級真的變了。
- **送出之後才出現的表單錯誤以 `blFormProblemFeedback(_:)` 捲到那一列並朗讀，套用在整個表單**，不放在顯示原因的列：放大字級時列還在畫面外，不會建立，使用者只會知道表單沒有關閉。
    - 說明由畫面值的 `problemNotice(locale:)` 交出 `BLFormProblemNotice`；顯示說明的列以 `BLFormProblemNotice.Row` 設定 `id(_:)`，否則捲不到。
    - 套用在同一個 `NavigationStack` 之內。表單會被讀取中的畫面整個換掉時，套用在不會被換掉的外層，換掉的期間給 `nil` (參考 `CampaignEditView`)。
    - 公告的優先順序設為 `.high`：儲存鍵同時恢復可用，預設的公告可能被它的朗讀打斷。
- **複合列 (訂單列、開團列、KPI 格) 加 `.accessibilityElement(children: .combine)` 合併為單一朗讀單位**，合併前把純裝飾元素標 `.accessibilityHidden(true)`。
    - 可重用元件以參數表達是否裝飾 (`LKAvatar` 的 `isDecorative`)，不在呼叫端外層硬蓋。
    - 帶標題的進度列整列以 `.accessibilityElement(children: .combine)` 合併 (參考 `CampaignProgressItem`)，可見文字不隱藏：父層合併朗讀讀的是實際畫出的文字；隱藏文字再給 `ProgressView` 加 `.accessibilityLabel`／`.accessibilityValue`，合併朗讀會缺目前值 (由 `CampaignsProgressAccessibilityUITests` 守住)。
- **格狀資料每格的 label 帶列與欄座標**；空值格排除於無障礙樹，整張圖另給一句摘要。
- **可選取的列於選取時加 `.accessibilityAddTraits(.isSelected)`**，條件式勾號本身標 `.accessibilityHidden(true)`。
    - `AccessibilityConventionScanTests` 以「`.buttonStyle(.plain)` 加條件式勾號」的程式碼形狀守門；改用其他 button style 或非 `Button` 呈現選取時掃描涵蓋不到，要人工複核。
    - 加上 `.accessibilityLabel(...)` 不能取代選取特徵：動作描述無法提供 rotor 需要的標準選取語意。
- **新增動畫先判斷減少動態效果**：`accessibilityReduceMotion` 為真時傳 `nil` 給 `.animation(_:value:)`。
    - 判斷放在動畫來源 (元件內，或可測的 `static func`，如 `BLPhotoViewer.zoomAnimation(reduceMotion:)`)，不散在呼叫端。
    - 掃描守門涵蓋 `.animation(` 與 `withAnimation`；新增 `.transition`／`.symbolEffect` 時要人工確認。
- **圖表元件呼叫 `.accessibilityChartDescriptor(_:)` 提供原生圖表導覽**，新增圖表元件比照。
    - `AXChartDescriptor` 的標題與序列名是 `String`，不隨 App 內語言切換翻譯；`BLBarChart`／`BLDonutChart`／`BLSparkline` 因此開放為建構參數，由呼叫端以 `AppLanguage.resolve(_:)` 傳入已解析的字串，未傳入 (`nil`) 時元件依環境 `locale` 解析預設文字。
    - Design System 元件不持有 `AppLanguage` 是既有慣例 (不是分層限制)；不持有語言狀態的 view (如 `OrderDetailContentView`) 以 `@Environment(\.locale)` 取得 App 語言。
    - 這些字面值同樣要進 `Localizable.xcstrings`。

## 本地化

- **String Catalog 英文結構化 key 統一為 `<domain>.<component>.<elementType>.<descriptor>` 四段點記號** (如 `orders.edit.button.save`、`common.action.button.delete`)：`LocalizationCatalogTests` 的 regex 也放行三段，既有少數 key 是三段 (如 `common.action.cancel`)。
  - 各段全小寫開頭，複合單詞一律採用 `lowerCamelCase`。
  - `descriptor` 優先使用精簡單詞 (如 `save`、`cancel`、`delete`、`pending`)，同元件內需要消除歧義時才使用複合駝峰詞 (如 `saveAndContinue`、`pendingPayment`)。
- **不以 `+` 拼接 `Text`，複合訊息在 String Catalog 定義單一帶參數的格式字串**：拼接的片段各自翻譯，其他語言無法調整詞序 (如 `Text("篩選") + Text(": ") + summary`)；`LocalizationCatalogSourceGuardsTests` 的 `textConcatenation_…` 守門。
- **兩個以上參數的格式字串用位置標記 (`%1$lld`、`%2$@`)**：語言調換詞序時，沒有位置標記會讓參數型別錯位。
- **英文單複數交給 `.xcstrings` 的 `plural` 定義 (Substitutions)**，不在程式碼以 `if count == 1` 切換文案：其他語言的複數規則不只單、複兩種。
- **catalog key 一律以 `LocalizedStringResource` 攜帶**：State、共享值、列舉屬性、回傳值與元件參數都不以 `String` 攜帶 key；字面值呼叫端才會被編譯器抽取、讓 Xcode 追蹤 key 的使用。
  - `LocalizedStringKey` 只以字串字面值建構 (`Text("orders.list.title")`)，`LocalizedStringKey(變數)` 等同以 `String` 攜帶，`LocalizationCatalogSourceGuardsTests` 守門。
  - 帶參數用明確 key＋defaultValue：`LocalizedStringResource("<key>", defaultValue: "\(count)\(amount)")`，插值順序就是參數序號，必須對齊 catalog 值的位置標記；數量以 `Int` 插值 (維持單複數)，金額、百分比、日期先格式化成 `String` 再插值。
    - 例外：總覽「進行中訂單」的件數以 `String` 帶入 (`DashboardKPITiles.activeOrderNote`)，和同一格的大字一樣不加千分位；`Int` 插值會由系統加上。
  - `Text(someString)` (型別 `String`) 走 verbatim：使用者資料 (主檔名稱、`customer.name`、商品類別) 與格式化後的數字、日期以 `Text(verbatim:)` 或 `String` 呈現，即使等於某個 key 也不查表。
  - 共用元件同時接收 key 與使用者資料時分成 resource 與 `verbatim:` 兩種輸入；混用的值以 enum 區分 (參考 `CustomerTier.DisplayTitle`)。
  - LeoKit 的元件只收 `String`：本地化文字先以 `AppLanguage.resolve(_:locale:)` 取出，使用者資料直接傳入 (參考 `OrderRowView`)。
- **resource 轉 `String` 只經 `AppLanguage.resolve(_:)`／`AppLanguage.resolve(_:locale:)`**：`String(localized:` 只能出現在 `AppLanguage.swift` (守門)，畫面一般文字直接 `Text(resource)` (跟隨畫面的 `\.locale`，即 App 語言)。
  - 讀 `@Environment(\.locale)` 的畫面用 `resolve(_:locale:)`；傳給系統對話框的文字 (如 Face ID 理由) 依系統語言，共用 Store 只傳驗證的用途，由 `SharedBiometricAuthenticator` 以注入的系統 `locale` 經 `resolve(_:locale:)` 解析。
  - `LocalizedStringResource` 的相等比較含 defaultValue 與參數：帶參數的 resource 在測試中以 `.key` 斷言 key，再以 `resolve` 斷言兩種語言的完整文字；不顯示的識別值可由 `.key` 衍生。
- **元件參數接收 catalog key 時型別用 `LocalizedStringResource`**：`String` 參數收到的字面值抽不到，Xcode IDE 建置後會被標 stale。
  - 這類元件的 `#Preview` 不傳中文示範文字 (會被抽成新條目)，改用 App 程式碼也在用的 key；沒有時用 `verbatim:` 輸入或 `Text(verbatim:)`。
  - 不為預覽新增 catalog key：只在 `#Preview` 引用的 key，即使編譯器抽得到，Xcode 仍會標 stale。
- **manual 只留給編譯器抽不到的 key** (如只在 `#if DEBUG` 編譯的 key，Release 抽不到)：在 catalog 標 `"extractionState" : "manual"`；沒標時 Xcode 會標 stale，它提供的「Remove from catalog」會刪掉仍在使用的翻譯。
  - 以 `LocalizedStringResource` 字面值建構後存進 State 或由函式回傳的 key 會被抽取，不標 manual；是否抽得到以 `.stringsdata` 為準，不以引用位置判斷。
  - 判斷是否被抽取看 DerivedData 的 `.stringsdata`，排除 `GeneratedStringSymbols_*` 來源：manual 條目會產生符號再被抽一次。
  - 只有 Xcode IDE 建置會依抽取結果改寫 catalog，命令列 (`mobilebuildmcp`) 建置不會；IDE 建置後 catalog 出現變動代表抽取狀態不一致，修正程式碼或條目，不整檔還原。
  - `LocalizationCatalogTests` 守門 catalog 不得有 stale 條目。
- **翻譯值不寫死百分比數字**：各語言的百分比格式不同，數字以 `FormatStyle` 依 App 語言的 locale 格式化後，以明確 key＋defaultValue 帶入位置參數；`LocalizationCatalogTests` 守門。
  - 不用 `Text("key \(value, format: .percent)")`：編譯器會抽出帶空白的 key，違反結構化 key 規範。
- **根分頁標題用 `rootNavigationTitle(_:language:)`**：`navigationTitle` 不會隨 `\.locale` 可靠地重新解析 String Catalog，它接 `LocalizedStringResource` 並經 `AppLanguage.resolve` 先解析。
  - Orders 的多選三態標題由 `OrderListViewState.navigationTitle` 衍生；根分頁的 `Tab(LocalizedStringResource, …)` 不需要此處理。
- **改 `Localizable.xcstrings` 的文字或鍵名時，一起改 Android 的 `values/strings.xml` 與 `values-en/strings.xml`**：同名的文字由 Android 的 `CrossPlatformTextTest` 比對，只改一邊時 CI 的 `android` job 失敗。
- **新增任何 UI 字串 (含提示與確認框的文字、`accessibilityLabel`) 都補 `Localizable.xcstrings` 的 `en`**，否則英文模式露出中文。
  - 手動補 catalog 用文字插入展開格式的 entry，不整檔 `json.dump` 重寫：`.xcstrings` 是 Xcode 自訂序列化，重寫會產生巨量 diff。
  - 插入的條目依 key 字母序放在正確位置：位置不對時 Xcode IDE 建置會重排條目。
  - `LocalizationCatalogTests` 會掃描程式碼中的使用者可見字面值；型別呼叫自動涵蓋，但文字類 modifier (如 `.help`) 與 display property 是列舉清單，新增這兩類時同步補 `LocalizationCatalogLiteralScan.swift` `visibleLiteralStarts` 內的 `visiblePatterns`，以及 `String+SourceLiteralScan.swift` `isDisplayScopeDeclaration` 內的 `displayProperties`。
  - 直接作為型別呼叫引數的多行 `"""` 字面值掃描抓不到，要人工確認已進 catalog。
  - 回傳 `LocalizedStringKey`／`LocalizedStringResource` 的函式與屬性，本體內的字面值 (含插值) 都會被當成目錄 key 檢查：組出 verbatim 文字 (金額、百分比、`MoM` 等) 的格式化寫成 `FormatStyle` (`format(_:)` 回傳 `String`)，由呼叫端以 verbatim 呈現 (參考 `MonthOverMonthFormatStyle` 與 `DashboardKPITile`)。
  - 純插值的字面值 (例如 defaultValue `"\(a)\(b)"`) 不含可翻譯文字，掃描器不列為待收錄。
