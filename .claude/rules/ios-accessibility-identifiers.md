---
paths:
  - "apps/ios/BuyLedger/Features/**/*{View,Sheet,Layout,Row,Content,Column,Card,Section,Tile,Tiles,List,Banner,Menu,Field,Destination}.swift"
  - "apps/ios/BuyLedger/Features/**/Components/**"
  - "apps/ios/BuyLedger/Shared/DesignSystem/Components/**"
  - "apps/ios/BuyLedgerAccessibilityIDs/**"
  - "apps/ios/BuyLedgerUITests/**"
  - "apps/ios/BuyLedgerTests/Guards/AccessibilityIdentifier/**"
---

# iOS 無障礙識別碼 (accessibilityIdentifier)

App 端加 identifier 與 UI 測試定位兩端共用的規則；XCUITest 的查詢例外、等待與 Page Object 見 `ios-ui-tests.md`。

## 定位與常數

- **一律以 `accessibilityIdentifier` 定位，不用顯示文字或 `accessibilityLabel`**：App 支援中英切換，文字定位在英文模式整批失效。
    - 常數集中在 `BuyLedgerAccessibilityIDs/` (同時編入 App 與 UITests)，`BLAccessibilityID` 依區域分檔為 `BLAccessibilityID+<區域>.swift`，兩端引用常數、不寫字面值。
    - 在 `BuyLedgerAccessibilityIDs/` 定義常數時，固定 identifier 寫完整字串字面值；需要組出的只能由 `option`、`row`、`indexed` 在字面值前綴之後接最後一段變動值，不在中段插入參數，也不在變動值之後再接固定片段，UI 測試失敗訊息印出的值才能以前綴搜到定義；UI 測試也以空字串呼叫這些函式取得 `BEGINSWITH` 前綴。
    - 固定值與前綴用 2 至 4 段 lowerCamelCase，第一段是所屬巢狀型別名稱 (如 `AISummary` → `aiSummary`)；定義形式、宣告位置、形狀、只含 ASCII、值不重複、不落在其他前綴之下都由 `AccessibilityIdentifierScanTests` 掃描守門，掃描不認得的新寫法先修改 spec `ui-test-element-identity` 的接受清單，並擴充掃描規則與案例再用。系統指定、App 無法改名的 identifier 不進 `BuyLedgerAccessibilityIDs/`，集中在 UI 測試 `Support/SystemAccessibilityID.swift`，其他檔不寫這些值的字面值 (同一組掃描守門)。

## 掛載與朗讀

- **identifier 只掛在本身就是無障礙元素的東西上**：按鈕、輸入欄、捲動容器、`accessibilityElement(children: .combine/.contain)` 後的容器。
    - 掛在純 `VStack` 等版面容器會把子元素併吞成單一字串；容器需要 identifier 時先加 `.accessibilityElement(children: .contain)`。
- **合併朗讀的列以 `accessibilityValue` 承載主要數值**，不為了測試把 `.combine` 拆開。
    - `LabeledContent` 的內建 value 讀不到，要顯式加 `.accessibilityElement(children: .combine)` + `.accessibilityValue(...)`。
- **`Menu` 的 identifier 掛在 `Menu` 本身，不是 label 內的 `Label`**：選單項目掛在各 `Button`。
- **分段控制項的 identifier 掛在 `Picker`**：選項不另掛，UI 測試依宣告順序取。
- **數字鍵盤完成鍵掛 `Common.keyboardDoneButton`**：UI 測試的 `dismissNumericKeyboard` 以它找完成鍵，換成其他 identifier 會讓收鍵盤失敗。
- **原生根分頁由 `RootNavigationLayout` 在每個 `Tab` 上掛 `BLAccessibilityID.Root.tab(_:)`**：分頁列與側邊欄共用同一組 identifier。
