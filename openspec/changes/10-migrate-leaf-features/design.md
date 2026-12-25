## Context

- KMP 遷移第 10 個 change，Phase 4 第二段。工作分支 `kmp/phase-4-shared-presentation-10`，自 `09` 的 PR 分支頂端切出；PR 目標是 `features/kmp-3.0.0`，描述寫明要先合併 `09` 的 PR，合併後出下一個 3.0.0 TestFlight build。
- 閘門只擋合併與出 build，不擋開工：`09` 的 PR 還沒合併時可以先實作、測試與審查；`09` 之後的修正都要併入本分支，並重跑受影響的測試。
- `09` 定下的寫法：
  - Store：`send` 在 main thread 同步執行 reducer，輸出有緩衝，Store 以畫面為粒度；一般副作用用 `Effect.Run`，會寫入帳本的用 `Effect.Commit`，費時的計算以 `compute` 交給計算用的派送器；Kotlin 呼叫 Swift 實作的 `suspend` 成員一律經 `callPlatform`。
  - 宿主：每個 feature 一個 `ViewState` 與對映；Store 的壽命等於導覽元素或呈現項目，由 `SharedStoreHandle` 持有，元素的型別是 `SharedStoreElementFeature`，登記在 `RootFeature.State.sharedStores`，離開時由根層最外層的 `onChange` 關閉。每種元素只有一個把輸出轉成父層 action 的函式，父層收到 `.delegate` 與關閉時補送都呼叫它。既有的 case 名稱不變。
  - 建立：每個 feature 自己的 `Features/<Feature>/Presentation/Root/<Feature>StoreFactory.swift`，工廠本體與 `DependencyKey` 註冊是兩個宣告，共用 `sharedEnvironment` 這個依賴。Kotlin 端是 `SharedEnvironment.make<Feature>Store()`，只包住 commonMain 的 `make<Feature>Store` 建好並送出啟動意圖的 `Store`；`:bridge` commonMain 從容器取出它的依賴，每個函式在 commonTest 各執行一次。
  - 共存：三種宿主形狀 (堆疊 path 元素、常駐分頁子狀態、`@Presents` destination) 與四種通道 (子 → 父輸出、父 → 子請求、資料同步、環境訊號)；開啟另一個畫面的輸出是 `Navigate(destination)`，`Destination` 由各 change 加 case；父 → 子請求只能由父層的 effect 呼叫 `handle.host.send(intent)`。帳本每次寫入後變更序號前進，TCA 的訂單、主檔目錄與開團各自重新載入；Kotlin Store 只依賴 `LedgerQuerySource`，由容器的 `LedgerQueries` 取得，`09` 只有訂單一個屬性。
  - 測試接縫：`:bridge` 的 `iosDebugMain` 替換查詢來源；`makeSharedEnvironment(configuration:bindings:requiresWriteBack:)`。
  - `IosPlatformBindings` 目前只有 `storeFaultReporter`；寫回由 `attachWriteBack(_:)` 接上，不是綁定的成員。`NameCollator` 的 iOS 實作在 iosMain。
  - 客戶清單已完成兩步；`VisualTokenScanTests` 以允許清單列出尚未套 LeoKit 的 feature。
- `02` 的模組表已列出 `:capabilities` (層 1，只依賴 `:core-model`，在本 change 建立)；`:network` 在 `15` 加入且只給 Android。`04` 的 `LedgerCalendar` 只有時區與 `firstWeekday`，一律以西曆計算 (使用者決定 (2026-12-22))，總覽與分析換成 Kotlin 時這個行為改變才實際發生。
- iOS 現況 (2026-12-22 讀碼)：
  - 「匯率」與「報價」是「更多」分頁下的工具 (`MoreFeature.Path.fx`、`.quote`)，「設定」也是「更多」的堆疊元素 (`.settings`)；「總覽」與「分析」是 `RootFeature` 以 `Scope` 常駐的分頁子狀態；AI 摘要是 `OrdersPresentationFeature.Destination.aiSummary`，由 `OrdersFeature` 以 `prompt`、`provider`、`model` 建立。
  - `FxFeature` 依賴 `exchangeRateService`、`currencyMetadataService`，畫面內有只帶旗標的幣別選擇器 destination。`QuoteFeature` 以 `Scope` 組合無畫面的 `QuoteRateFeature` (匯率與來源幣別)，另讀 `@SharedReader(.lookupCatalog)`，有幣別、訂單來源、付款方式、費用項目四個只帶旗標的選擇器；報價的計算是 `QuoteFeature.State` 的計算屬性。
  - `DashboardFeature`、`InsightsFeature` 依賴 `@Dependency(\.date)`、`@Dependency(\.calendar)`，公式在 `Features/Dashboard/Domain/`、`Features/Insights/Domain/`，訂單由父層以 `Shared` 傳入；委派有 `refresh`、`campaignTapped`、總覽的 `newOrderTapped`、`viewAllOrdersTapped` 與分析的 `categoryTapped`。Root 在回到前景 (`appLock(.delegate(.didBecomeActive))`) 與重大時間變更 (`launch(.delegate(.significantTimeChanged))`) 時以 `refreshDateContexts` 重寫兩頁的日期脈絡，並在 `onChange(of: \.preferences)` 把月目標寫進總覽。
  - `AISummaryFeature` 依賴 `aiSummaryService`、`continuousClock`、`dismiss`：每個串流片段各送一個 action；整體 30 秒上限由 Feature 以 `continuousClock` 計時，逾時時有內容就保留並顯示截斷訊息、沒有內容就顯示失敗；金鑰由 `aiSummaryService.apiKey(provider)` 讀取，讀不到時記錄 log 並顯示「未設定」的失敗訊息。
  - `SettingsFeature` 依賴 `settingsService` (UserDefaults 的 7 個 key)、`currencyMetadataService`、`biometricAuthService`、`locale`；畫面內的 destination 只有兩種 alert；變更後以 `.delegate(.preferencesChanged(SettingsSnapshot))` 交給 Root，Root 再分送給 App 鎖、「更多」、訂單的預設幣別與 AI 摘要設定。`SettingsService` 的規則包含預設值、「模型等於供應商預設時存空字串並跟隨預設」與「沒有供應商時不採用已存的模型」。
  - `06` 在設定頁加了資料遷移狀態頁 (`MigrationStatusFeature`，TCA，只讀 Swift 的 `MigrationEngine` 並送請求)。
  - 要包成平台實作的 Service：`ExchangeRateService`、`CurrencyMetadataService` (`Core/Currency/`)、`BiometricAuthService` (`Core/Authentication/`)、`UserDefaultsStore` (`Core/Storage/`) 在 Core；`AISummaryService` (`Features/AISummary/Data/`)、`SignificantTimeChangeService` (`Features/App/Data/`) 在 Features。
- `04` 已提供 `QuotePricing`、`DashboardStats`、`InsightsStats` 的 Kotlin 實作並以 fixture 驗證；Swift 版本與 Swift 對照測試仍在。`07` 的公式對照 (`order-financial-formula` 的各項與全期彙總) 在 `09` 合併前作為 Phase 4 的進場證據。

## Goals / Non-Goals

**Goals:**

- 「匯率」、「報價」、「總覽」、「分析」、AI 摘要與「設定」六個畫面由 Kotlin Store 驅動、畫面使用 LeoKit，行為與 2.8.0 相同 (除了 `04` 記錄的西曆計算)。
- 建立 `:capabilities` 模組，第一批平台能力介面定案，Android (`15`) 可直接實作，介面形狀在 iOS 與 Android 都成立。
- 會決定保存值的規則 (偏好設定) 與 AI 摘要的時間上限、截斷與金鑰解析寫在共用程式碼；留在 Swift 的規則 (匯率與幣別清單的快取) 逐條列出並錄成案例表。
- 這些畫面用到的 Swift 公式刪除，只剩 Kotlin 一份。

**Non-Goals:**

- 不改匯率、幣別清單、AI 摘要串流、生物辨識的 iOS 底層行為 (只包成平台能力)；iOS 的網路請求仍由既有 Swift Service 發出。
- 不把資料遷移狀態頁搬成 Kotlin Store (見「資料遷移狀態頁維持 Swift」)。
- 不新增使用者自填金鑰與安全儲存 (屬 `13`)。
- 不搬主檔、開團、訂單 (屬 `11`、`12`)。
- 不改偏好設定的 key 或值的格式。

## Decisions

### 平台能力放在 `:capabilities`，介面只留原始能力

- 理由：介面若放在 `:presentation`，`15` 的 `:network` 要實作匯率就得依賴整個表現層；形狀要在 iOS 與 Android 都成立 (Android 的 DataStore 只有 suspend 與 `Flow`)；會決定保存值的規則寫一次。
- 模組：本 change 建立 `:capabilities` (commonMain，只依賴 `:core-model`，`02` 的模組表已列)。放平台能力介面、它們的值型別 (請求、結果、錯誤類別與推送型別)，以及直接建在能力之上的共用規則 (偏好設定的編碼、AI 供應商目錄、內建金鑰解析)。`:presentation` 與 `15` 的 `:network` 依賴它；`NameCollator` 留在 `:core-model`，`LegacyWriteBack` 留在 `:data`。這些介面與值型別由 `:bridge` 的 `IosPlatformBindings` 提到，從 `:bridge` 的公開 API 走得到，因此 Swift 可以直接實作與建立；Swift 的實作檔案 `import` `:capabilities` 對應的產生模組，`checkSwiftInterface` 的摘要涵蓋它，介面規則 (金額為字串、不帶泛型、不拋例外、不含 `BigDecimal`) 同樣適用 (`03` 已驗證 Swift 能實作非 `:bridge` 模組的介面)。
- 形狀 (依 `swift-export-interop` 的「Swift implementations of shared interfaces report failures as values」與「Swift pushes stream values into Kotlin through a Kotlin-provided type」)：
  - 要等待的成員一律宣告為 `suspend`，Swift 以 `async` 實作並回傳結果值；不用完成回呼，也不回傳可取消的 job。
  - 串流 (AI 摘要、平台推送的事件) 也是 `suspend` 成員，參數是 Kotlin 提供的推送物件，只有 `emit` (返回之前可以從任何執行緒呼叫，返回之後不可再呼叫)；Swift 送完就返回，返回值是整體結果。`:capabilities` 以 `channelFlow` 包成 `Flow` 給 Store 使用。
  - 取消：Store 取消副作用時 Swift 的 `Task` 跟著取消，但 Kotlin 會等 Swift 的實作結束才往下走 (`03` 的結論)。所以每個實作都要在取消後立刻返回，測試要涵蓋；取消之後才回傳的結果由 Kotlin 端丟棄 (寫入前先 `ensureActive()`)；結果一定要記錄的呼叫寫成 `09` 的 `Effect.Commit`，不在 `Effect.Run` 內用 `NonCancellable`，因為 `close()` 之後 `Run` 回報的意圖會被丟棄，結果沒有人收到。本 change 的六個畫面沒有這種呼叫。Swift 只有在自己的 `Task` 被取消時可以拋出 `CancellationError`；副作用一律經 `09` 的 `callPlatform` 呼叫這些成員，把其他情況的取消例外當成失敗，畫面才不會停在載入中。
  - 不必等待的成員用同步 (曆法、偏好設定的讀寫、生物辨識種類、內建金鑰讀取)。它們可能在主執行緒被呼叫 (同步的 `send` 與啟動)，實作不等待也不切換 actor；會阻塞的 I/O 由 Kotlin 在背景 dispatcher 呼叫。
  - Swift 不建構也不回傳 Kotlin `Flow`；外部的偏好變更、前景與時間變更由 `suspend` 的觀察成員送出，觀察到取消為止。
  - 失敗一律是值，分類沿用 `network-error-handling` 等現行分類 (`03`「Swift implementations of shared interfaces report failures as values」)。
- 第一批能力：

| 介面 | 形狀 | iOS 實作 (位置) | Android (`15`) |
| --- | --- | --- | --- |
| `ExchangeRateProvider` | `suspend`：取得匯率表，失敗為網路錯誤類別 | 包 `ExchangeRateService` (`Core/Platform/`) | `:network` |
| `CurrencyCatalogProvider` | `suspend`：讀快取；`suspend`：過期時刷新 | 包 `CurrencyMetadataService` (`Core/Platform/`) | `:network` 加 `:data` 的幣別表 |
| `AiSummaryGenerator` | `suspend fun generate(request, emitter): AiSummaryResult`：片段經 `emitter.emit(chunk)` 送出，返回值是「完成」或「失敗 (代碼)」；同步：`isAvailable()` | 包 `AISummaryService` (`Features/AISummary/Data/`) | `15` (LKAIKit 對應) |
| `BuiltInCredentialReader` | 同步：依金鑰名稱讀內建金鑰，回傳 `SecretText?` | 讀 Info.plist (`Core/Platform/`) | `15` |
| `PreferenceStorage` | 同步的字串、布林、浮點數鍵值讀寫與「是否有值」；`suspend` 觀察：外部變更 | 包 `UserDefaultsStore` (`Core/Platform/`) | `15` (啟動時預載 DataStore) |
| `BiometricAuthenticator` | 同步：可用種類、現在能不能驗證；`suspend`：驗證結果 (成功、失敗、使用者取消) | 包 `BiometricAuthService` (`Core/Platform/`) | `15` |
| `LedgerCalendarSource` | 同步：目前的時區識別碼與週起始日，回傳只含字串與整數的值型別 (每次計算時讀) | 讀 `TimeZone.current` 與 `Calendar.current.firstWeekday` (`Core/Platform/`) | `15` |
| `AppEnvironmentEvents` | `suspend` 觀察：回到前景、重大時間變更 | 包 `SignificantTimeChangeService` 與前景通知 (`Features/App/Data/`) | `15` |

- `SecretText`：`:capabilities` 的類別，`toString()` 回傳遮蔽字串，只有明確呼叫的讀取函式取得原文；內建金鑰只出現在副作用內建立的請求；金鑰不進 Store 的狀態與輸出，`StoreTester` 的差異輸出不會帶出金鑰。使用者自填的金鑰 (`13`、`15`) 只在儲存意圖以 `SecretText` 送入 Store 一次，之後同樣不留在狀態或輸出。
- `LedgerCalendarSource` 不回傳 `LedgerCalendar`：它的屬性是 `kotlinx.datetime.TimeZone`，這個型別不能出現在 Swift 介面，`checkSwiftInterface` 會擋下。`:core-model` 加一個由這個值型別建立 `LedgerCalendar` 的函式：時區以 `TimeZoneContext.System.getOrNull` 查，查不到或週起始日不在 1 到 7 時回傳失敗，Store 保留上一次的曆法並記錄，不改用 UTC。
- **平台實作只在被呼叫時取用底層的 Service**：綁定在 `initKoin` 時建立，這時依賴注入可能還沒準備好；建立時就取用，UI 測試拿到的會是正式的 Service。
- 綁定：`09` 的 `IosPlatformBindings` 在 `storeFaultReporter` 之外依能力加三組 (網路：匯率、幣別清單；AI：產生器、內建金鑰；裝置：偏好設定、生物辨識、曆法、環境事件)，`initKoin(configuration:bindings:)` 與 `makeSharedEnvironment(configuration:bindings:requiresWriteBack:)` 都收同一個型別；Koin `verify()` 涵蓋。
  - 沒有帳本這一組：共用容器比 SwiftData 早啟動，寫回的實作這時還不存在，所以由 `09` 的 `attachWriteBack(_:)` 在遷移組裝時接上。同理，這三組的實作不可以依賴 SwiftData 或遷移狀態檔。
  - Android 的綁定：`14` 為 Android 的每個能力先綁「回報不可用」的實作 (使用者決定)。
- 規則的歸屬：
  - 偏好設定的規則搬進共用程式碼 (見「偏好設定的共用規則與雙向同步」)，`PreferenceStorage` 只是鍵值儲存。
  - 匯率與幣別清單的快取、過期判斷、「空結果或失敗不清空快取」與網路錯誤分類留在 Swift：它們和網路請求與金鑰綁在一起，搬進 Kotlin 等於 iOS 在畫面遷移中改網路行為 (計畫決定 iOS 沿用既有 Service)。這些規則逐條寫進 `shared/CLAUDE.md` 的平台能力一覽，並由 Swift 測試錄成 `shared/fixtures/platform/currency-catalog-cases.json` 與 `exchange-rate-cases.json`，`15` 的實作以同一份案例表驗證。匯率案例表另收「回應文字的 `4.7123` 讀成十進位的 `4.7123`」：匯率不得經過二進位浮點數，否則報價會差 1 元 (`quote-pricing-formula`)；跨過平台能力介面時以十進位字串傳遞。
  - AI 摘要的時間上限、截斷與金鑰解析在共用程式碼 (見「AI 摘要的時間上限、截斷與金鑰」)。
- 決策來源：「設定留在平台端」與「iOS 匯率在 Phase 4 以既有 Swift Service 實作」是計畫的決定；`:capabilities` 的位置、介面清單、形狀與「偏好規則搬進共用、匯率規則逐條列出」由主對話代選，依 `03` 的實測與架構審查建議。未採用「sink 加可取消的 job」：`03` 驗證過可行，但同樣的工作多兩個型別，還要自己防止取消後仍回呼。未採用「Swift 回傳 Kotlin `Flow`」：Swift 建不出來。未採用「全部規則搬進 commonMain」：匯率與幣別清單要把網路與金鑰搬進 Kotlin。未採用「全部規則留在 Swift」：偏好規則決定 UserDefaults 的值，兩個平台各寫一份容易不一致。

### 搬移的組別、宿主形狀與 Root 流程的改接

- 順序的理由：先做共用平台介面最多的一組 (匯率與報價)，後面的組可以直接用；報價同時是 `09` 定的第二個試點。
- TCA Feature → Kotlin Store 對照 (四組平行寫，依序整合：平台能力與 Kotlin Store、Swift 改接各一個提交，之後每組套 LeoKit 一個提交)：

| 組 | TCA Feature | Kotlin Store | 宿主形狀 | 父層的元素 |
| --- | --- | --- | --- | --- |
| 1 | `FxFeature` | `FxStore` | 堆疊 path 元素 | `MoreFeature.Path.fx` |
| 1 | `QuoteFeature` 與無畫面的 `QuoteRateFeature` (併入) | `QuoteStore` | 堆疊 path 元素 | `MoreFeature.Path.quote` |
| 2 | `DashboardFeature` | `DashboardStore` | 常駐分頁子狀態 | `RootFeature.State.dashboard` (可空) |
| 2 | `InsightsFeature` | `InsightsStore` | 常駐分頁子狀態 | `RootFeature.State.insights` (可空) |
| 3 | `AISummaryFeature` | `AiSummaryStore` (帶參數的工廠：`prompt`、供應商、模型) | `@Presents` destination | `OrdersPresentationFeature.Destination.aiSummary` |
| 4 | `SettingsFeature` | `SettingsStore` | 堆疊 path 元素 | `MoreFeature.Path.settings` |

- 元素的型別都是 `09` 的 `SharedStoreElementFeature`，case 與屬性的名稱不變，導覽與選取的程式碼和測試不用改名。每個新元素都要列入 `sharedStore` 的 `switch` 與 `RootFeature.State.sharedStores`，離開時才會關閉。
- 第一組是第二個試點 (`09`)：驗證輸入綁定與父子組合 (`QuoteRateFeature` 的邏輯以純函式併入 `QuoteStore`)。帶參數的工廠由第三組驗證。
  - 報價各金額欄是數字鍵盤，驗的是連續輸入、輸入「12.5」、取得焦點時清空、沒有輸入就離開時還原、換欄與游標不跳。注音組字由 `09` 的合成畫面驗過；本 change 的六個畫面沒有自由文字欄。
  - 通過後才做其餘各組；不通過時先 `/spectra-ingest` 調整 `09` 的 Store 或宿主。
- 換報價的 Store 之前，`09` 的按鍵量測要在實機 (iPhone 12) 通過門檻，並依結果選定金額換算的寫法；本 change 的 `ViewState` 照抄選定的寫法。先做完再換，理由是之後每個畫面都照抄同一個寫法，後改就要全部重做。
- 焦點依 `09` 定案的分界：金額的值在 `QuoteStore`，輸入中的原文與選取範圍在 `BLNumberField`，目前聚焦的欄位在 Swift 宿主。第一組在宿主加入 `focusedField`，並讓所有畫面值遵循 `SharedViewState`：它宣告焦點欄位的型別與由狀態推導焦點的 `resolvedFocus(from:current:)`，沒有輸入欄位的畫面使用預設實作。畫面以 `sharedFocus(_:host:)` 把 `FocusState` 接上宿主。報價是第一個需要它們的正式畫面；先更新 `viewState` 再更新焦點。
- 報價讀的主檔資料 (訂單來源、付款方式、費用項目) 由 `QuoteStore` 直接訂閱主檔目錄的查詢來源 (注入的 `NameCollator` 排序)，不再讀 TCA 的 `lookupCatalog`。
- 本 change 新增兩個查詢的共用熱來源，各在 `09` 的 `LedgerQueries` 加一個屬性。不可以各自登記到 Koin：Koin 以去掉泛型的類別當鍵，兩個 `LedgerQuery` 會互相覆蓋，`verify()` 也看不出來。每個來源的讀取經一個由 Koin 註冊的 `fun interface`，它也是故障注入的唯一接縫。
  - 主檔目錄 (`LookupRepository.fetchCatalog`，屬性 `lookups`)：第一組加入，給 `QuoteStore`；同時加一個取用訂單與主檔兩個來源、確認各自讀到正確內容的測試。
  - 開團 (`CampaignRepository.fetchCampaigns`，屬性 `campaigns`)：第二組加入，給 `DashboardStore`、`InsightsStore`。
  - `:bridge` 的 `iosDebugMain` 同時加入對應的故障入口，沿用 UI 測試既有的啟動參數 `lookups`、`campaigns`、`exchangeRatesDelayed`；匯率的延遲替換 `ExchangeRateProvider`。
  - 決策來源：主對話代選。理由：這三個 Store 比 `11` 早需要這些資料。未採用「由父層把 TCA 的開團與主檔傳給 Store」：`11` 又要改一次，而且會多一條 TCA 到 Kotlin 的資料通道。
- 每組斷掉的 Root 流程與改接方式：
  - 第一組：沒有 Root 流程 (匯率與報價沒有委派)。
  - 第二組：
    - 日期脈絡：`refreshDateContexts` 不再寫總覽與分析 (改由環境訊號，見「環境訊號與帳本曆法」)，仍寫訂單與開團。
    - 訂單資料與月目標：`DashboardStore`、`InsightsStore` 直接訂閱訂單與開團的查詢來源及 `PreferencesRepository`；Root `onChange` 內對兩頁的寫入與 `ProjectionWriteBoundaryScanner` 的對應登記刪除。
    - 輸出：`RefreshRequested`，以及以 `Navigate` 送出的目的地。`Destination` 加四個 case：兩頁的 `CampaignNamed(campaignName)`、總覽的 `NewOrder` 與 `AllOrders`、分析的 `OrdersOfCategory(categoryName)`。兩頁只知道開團的名稱，所以帶名稱；以識別值開啟詳情的 case 由 `11` 的開團清單加入。轉換函式把它們轉成兩頁既有的委派，Root 的處理不變。
  - 第三組：`OrdersFeature` 建立 destination 時改經 `Features/AISummary/Presentation/Root/AISummaryStoreFactory.swift` 的工廠依賴，以 `prompt`、供應商與模型建立 `AiSummaryStore` (父 → 子的參數在建立時傳入，不需要另外的請求)；AI 設定仍由 Root 分送給訂單 (訂單還是 TCA)。
  - 第四組：
    - 偏好變更：`SettingsStore` 的輸出 `preferencesChanged(Preferences)` 由宿主對映成 Swift 的 `SettingsSnapshot`，轉成既有的 `.delegate(.preferencesChanged)`，Root 照舊分送給 App 鎖、訂單的預設幣別與 AI 設定。
    - 資料遷移狀態頁：`Destination` 加 `MigrationStatus`，轉換函式把它轉成「更多」推入 `06` 的狀態頁。Android 不顯示這個入口，所以不會送出這個目的地。
- 常駐分頁的 Store 依 `09` 定案的規則建立：`RootFeature.State.dashboard`、`.insights` 是可空的元素，只在 `launch.gate` 是 `ready` 時存在，由 `.onChange(of: \.launch.gate)` 建立，順序在 `sharedStores` 的 `onChange` 之前；重複的 `ready` 不重建；初始就是 `ready` 的測試與 Preview 由 `.view(.task)` 補建立。`ready` 之前共用資料庫還沒開，這時建立會讓查詢失敗，也會和切換搶獨占鎖；這段期間主內容還沒顯示，兩個分頁不需要自己的載入畫面。
  - `ready` 之後同一次啟動不會離開，資料庫只在 `ready` 之前開啟、移開或重建，所以不需要因為資料庫被換掉而重建 Store。
- 決策來源：主對話代選，依架構審查建議；常駐分頁的建立規則、焦點分界與元素名稱沿用 `09` 的定案。

### 環境訊號與帳本曆法

- `AppEnvironmentEvents` 的 Swift 實作在 App 回到前景 (根 view 既有的 `scenePhase` 處理處，與 AppLock 的 `didBecomeActive` 同一個來源) 與 `SignificantTimeChangeService` 發出事件時呼叫推送物件；Kotlin 端由 `:capabilities` 的 `AppEnvironmentEventBus` 在 Koin 啟動時訂閱一次，以 `SharedFlow` 提供給 Store (只在 Kotlin 內使用，不對 Swift 公開)。平台結束觀察後不重新訂閱，避免立刻返回的實作讓它不停重試；收集者繼續等待，只是收不到新事件。
- `DashboardStore`、`InsightsStore` 在建立時與每個事件後，以注入的 `Clock` 與 `LedgerCalendarSource.current()` 重算；曆法每次計算時讀取，執行中改時區或週起始日在下一次重算時生效，iOS 改時區會發出重大時間變更，畫面立即重算。
- Root 的 TCA 處理照舊服務仍是 TCA 的訂單與開團，`11`、`12` 搬走它們時再刪。
- 西曆：Kotlin 一律以西曆計算 (使用者決定 (2026-12-22)，`04` 已記錄)；裝置設成其他曆法時月份邊界可能與 2.8.0 不同，PR 描述與 3.0.0 的變更說明草稿寫明。
- 決策來源：依架構審查建議與 `09` 的第四種共存通道；事件匯流排的寫法由主對話代選。未採用「Root 收到事件後以父 → 子請求轉給 Kotlin Store」：環境訊號與 TCA 無關，`12` 移除 Root 後還要改一次。

### 偏好設定的共用規則與雙向同步

- 規則在共用程式碼：`:capabilities` 的 `PreferencesCodec` 持有 7 個 key 名稱、預設值 (與 `SettingsSnapshot.default` 相同)、「模型等於供應商預設時存空字串並跟隨預設」「沒有或不認得的供應商時不採用已存的模型」，以及月目標在 `Double` 與十進位之間的轉換 (`0`、`12345.67`、`10000000` 來回不變)。`PreferencesRepository` 在 Koin 啟動時以 `PreferenceStorage` 同步讀一次 (UI 測試的重設要先完成，見「啟動順序」)，之後以 `StateFlow<Preferences>` 與 `current()` 提供；`update` 同步更新記憶體內的值並同步寫入 `PreferenceStorage` (iOS 的 UserDefaults 寫入本來就是同步，設定頁依賴這個時序)。
- 案例表：`shared/fixtures/platform/preferences-cases.json` 由 Swift 以現行 `SettingsService` 錄製 (原始鍵值 → 快照、快照 → 原始鍵值)，Swift 的 `SettingsServiceCaseTests` 與 Kotlin 的 `PreferencesCodecTest` 都以它驗證；`SettingsService` 在 `12` 隨最後一個 TCA 讀取者移除後，案例表留給 Kotlin 與 Android。
- AI 供應商目錄：`AiSummaryProviderOption` (`id`、預設模型、候選模型、內建金鑰名稱) 的清單在 `:capabilities`，設定頁的供應商與模型選擇讀它；Swift 的 `AISummaryProvider` 列舉在 TCA 讀取者搬完前保留，`AiSummaryProviderCatalogTests` 比對兩邊相同。
- 共存期間的雙向同步：
  - 第一到第三組 (設定頁仍是 TCA)：`SettingsService` 寫入 UserDefaults 後，`PreferenceStorage` 的 Swift 實作在 `UserDefaults.didChangeNotification` 時呼叫推送物件，`PreferencesRepository` 重新讀取，值不同才更新；Kotlin 的總覽 (月目標) 隨之更新。
  - 第四組之後：`SettingsStore` 經 `PreferencesRepository.update` 寫入，並送出 `preferencesChanged` 給 Root (見「搬移的組別、宿主形狀與 Root 流程的改接」第四組)；自己寫入引起的通知重新讀到相同的值，不再更新。
  - Root 啟動時的 `preferences` 仍由 `SettingsService` 讀取，到 `12` 改成讀 `PreferencesRepository`；兩邊的解碼由案例表保證相同。
- Android：`15` 在啟動時先讀 DataStore 再交給 `PreferenceStorage`，寫入在背景排入 DataStore；`PreferencesRepository` 的同步介面不變。
- 決策來源：依架構審查建議；規則搬移與案例表由主對話代選。未採用「`PreferenceStorage` 改成快照 `Flow` 加 suspend 寫入」：設定頁的輸入綁定與 App 鎖的初值需要同步讀到目前值 (`09` 的同步 `send`)，預載後同步讀在兩個平台都成立。

### 啟動順序

- `09` 的順序是 `initKoin` 最先，UI 測試的設定在開啟 SwiftData 時才套用。本 change 的 `PreferencesRepository` 在 Koin 啟動時就讀 UserDefaults，照原本的順序會讀到上一次測試留下的月目標。
- 改成三步，這個順序由 `12` 沿用：
  1. UI 測試模式的前半：動畫、清除遷移檔、重設 UserDefaults 與不需要資料庫的依賴覆寫。`BLUITestHarness.prepareIfNeeded()` 拆成兩個方法，前半在 `startSharedContainer` 之前呼叫。
  2. 建立平台綁定並呼叫 `initKoin(configuration:bindings:)`。
  3. 開啟 SwiftData；UI 測試模式的後半在這一步建立測試的資料庫、種子與需要容器的依賴。之後的遷移組裝不變。
- 正式啟動沒有第 1 步，步驟的先後不變。
- 決策來源：依架構審查建議，由主對話代選。未採用「`PreferencesRepository` 第一次使用時才讀」：結果取決於誰先讀取，之後有人在啟動途中讀取就會回到同一個問題。

### AI 摘要的時間上限、截斷與金鑰

- 跨界次數：每個串流片段各跨界一次，與現在每個片段一個 action 相同；片段在 `AiSummaryStore` 內累加，宿主以 `ViewState` 對映並在相等時不指派。
- 30 秒整體上限與截斷規則搬進 `AiSummaryStore` (共用程式碼)：上限以 Store 的 coroutine 計時，測試以虛擬時間推進；逾時時有內容就保留並顯示截斷訊息、沒有內容就顯示失敗；使用者關閉畫面時取消副作用，Swift 的 `Task` 跟著取消並中斷請求。逾時與取消都要等產生器返回，所以 `AISummaryService` 的實作要在取消後立刻結束。
- 金鑰：`:capabilities` 的 `AiCredentialResolver` 依供應商目錄的內建金鑰名稱經 `BuiltInCredentialReader` 讀取，回傳 `SecretText`；讀不到時 Store 顯示與現在相同的「未設定」失敗訊息，log 由 Swift 的讀取實作照現行訊息記錄。金鑰只放進副作用內建立的 `AiSummaryRequest`，交給 `AiSummaryGenerator`。`13` 在同一個解析器加入使用者自填的金鑰，產生器介面不變。
- 決策來源：依架構審查建議；規則搬進共用、解析器的位置由主對話代選。未採用「Swift 產生器自己讀金鑰」：`13` 的「自填優先」規則會在兩個平台各寫一份。

### 畫面內的選擇器與 alert 由 Store 狀態表示

- 匯率的幣別選擇器、報價的四個選擇器與設定頁的兩種 alert 都是畫面內、只帶旗標的呈現：Store 狀態以一個可空的列舉表示目前開啟的選擇器或 alert，以意圖開啟與關閉，選定結果以意圖送入；iOS 以 `ViewState` 與 `send` 綁到 `sheet(item:)`、`alert`。跨畫面的導覽仍屬 Coordinator (`09`)。
- 決策來源：主對話代選。理由：被刪的 TCA 測試 (destination 的開關) 可以一對一對到 `StoreTester`，Android 讀同一個狀態。未採用「由 SwiftUI 的本地狀態控制」：開關規則要在兩個平台各寫一次，TCA 測試沒有對應。

### 資料遷移狀態頁維持 Swift

- `06` 的 `MigrationStatusFeature` 不搬成 Kotlin Store：它是過渡程式碼，只讀 Swift 的 `MigrationEngine` 並送請求，`13` 精簡、之後隨 SwiftData 移除；放進 `:presentation` 會讓 Android 的模組清單帶進只屬 iOS 的 `:migration`。
- 設定頁的入口：`SettingsStore` 的工廠參數 `showsMigrationStatusEntry` 由 Swift 宿主依遷移引擎是否存在帶入 (Android 傳 `false`)；`12` 改由平台中立的舊資料狀態決定。狀態頁本身在本 change 只換入口 (由「更多」推入)，`12` 移除 TCA 時改成薄的 SwiftUI 畫面加 `@Observable` 模型。
- 決策來源：依架構審查建議；工廠參數由主對話代選。

### Swift 端的放置

- `Core/Platform/`：不引用 Feature 型別的平台實作 (匯率、幣別清單、生物辨識、曆法、偏好設定的鍵值儲存、內建金鑰讀取)。
- 各 Service 旁：`AiSummaryGenerator` 的實作在 `Features/AISummary/Data/`，`AppEnvironmentEvents` 的實作在 `Features/App/Data/`。
- `App/`：組裝根把這些實作加進 `09` 已經建立的 `IosPlatformBindings`，在 `initKoin` 時傳入。
- 各 Feature 的根畫面旁：`Features/<Feature>/Presentation/Root/<Feature>StoreFactory.swift`，與 `09` 相同；`Data/` 只放 Service 與平台能力的實作。未採用集中在 `App/` 的一個工廠檔：Features 會依賴 `App/`，四組也都要改同一個檔案。`LayerBoundaryTests` 不需要新的例外。
- 決策來源：主對話代選，依架構審查建議。

### 命名

- 平台能力介面不用 `Store` 後綴：偏好設定的鍵值能力叫 `PreferenceStorage`，`SettingsStore` 只指設定畫面的 Store；AI 摘要的能力叫 `AiSummaryGenerator`，供應商目錄的值型別是 `AiSummaryProviderOption`，與 Swift 的 `AISummaryProvider` 不混淆。
- 既有的例外：`05` 的 `PhotoStore` 與 `13` 的 `SecureCredentialStore` 保留名稱，在 `shared/CLAUDE.md` 列為「`Store` 後綴只用於表現層」的例外。
- 決策來源：依架構審查建議，例外由主對話代選 (改名會牽動 `05` 與 `13` 已定的文字，收益小)。

### Swift 公式退場

- 一組換 Store 的提交通過後，刪除該組不再被引用的 Swift 公式：`Features/Dashboard/Domain/`、`Features/Insights/Domain/`、報價的計算屬性；同時刪除它們的 Swift 對照測試 (`ParityFixtureTests` 中 `dashboard-stats`、`insights-stats`、`quote-pricing` 的 Swift 部分)。`Core/Domain` 中仍被未搬 feature 使用的型別保留到 `12`。
- fixture 保留，成為 Kotlin 實作的唯一基準：之後公式要改，必須先有使用者對公式的決定 (財務公式由使用者定奪)，再同時改 Kotlin 與 fixture。
- `customer-rows` 已在 `09` 以同樣方式處理；本 change 之後只剩 Kotlin 的主題是 `customer-rows`、`quote-pricing`、`dashboard-stats`、`insights-stats`，其餘 8 個主題 (12 個減 4) 的 Swift 對照測試仍在。
- `07` 的公式對照分成兩部分：逐筆訂單的各項結果，Swift 端的公式到 `12` 才刪，照舊每天對照；逐月的營業額、成本、獲利與毛利率由總覽的 Swift 公式提供，隨第二組刪除，`DashboardFormulaProbe`、`MonthlyFormulaProbe` 與共用模組的逐月入口一起移除，規格 `migration-diagnostics` 跟著修改。Phase 4 的進場證據 (含逐月) 在 `09` 合併前記錄。
- 分析類別的同分順序：`InsightsStoreParityTests` 以 `makeSharedEnvironment` 寫入 `insights-stats.json` 的訂單，經 iosMain 的 `NameCollator` 讀出類別金額，順序 (含同分) 與 fixture 相同 (與 `09` 的 `CustomersStoreParityTests` 同一寫法)。
- 決策來源：主對話代定，`financial-formula-parity` 加一條需求記錄這個轉換；同分比對依使用者決定 (2026-12-22，同分以名稱排序)。

### 收尾順序

- 依 `kmp-migration-governance`「Each phase closes in a fixed order」：PR 帶實作與版號、build 號改動 → 合併進 feature branch → 從 feature branch 出 build、上傳、標 tag → 使用者實機逐畫面確認 → 才 archive (短命分支經 PR 合併)。
- 本 change 不寫帳本資料，`09` 合併之後不必等它的觀察期就能合併與出 build。`09` 的觀察結果是 `11` 合併與出 build 的條件；`11` 可以先在自己的分支實作。
- 決策來源：依 `01` 的收尾順序與 `09` 的觀察期設計。

## Implementation Contract

- **平台能力**：每個介面的 Swift 實作有單元測試 (以假的底層 Service)，涵蓋成功、每種失敗分類、取消後立刻返回；`:capabilities` 的包裝 (`Flow`、事件匯流排) 有 Kotlin 測試；Koin `verify()` 通過。
- **案例表**：`preferences-cases.json` 由 Swift 錄製，`SettingsServiceCaseTests` 與 `PreferencesCodecTest` 都 0 失敗；`currency-catalog-cases.json`、`exchange-rate-cases.json` 由 Swift 錄製並在 Swift 端驗證；月目標 `0`、`12345.67`、`10000000` 來回不變；`AiSummaryProviderCatalogTests` 兩邊相同。
- **每組換 Store**：該組 snapshot 不更新參考圖即通過；Kotlin Store 測試涵蓋被刪 TCA 測試的每個行為 (對照表寫進紀錄，含選擇器與 alert 的開關)；宿主測試以替身驗證輸出轉接與 `close()` 次數，每種輸出經 `.delegate` 與關閉時補送得到同一個父層 action。
- **常駐分頁**：關卡變成 `ready` 之前沒有建立任何 Store，變成 `ready` 時兩個 Store 各建立一次，重複的 `ready` 不重建。
- **第二個試點**：`QuoteStoreTest` 涵蓋併入的匯率子層；實機 (iPhone 12) 在報價金額欄連續輸入數字與「12.5」並換欄，游標不跳，清空與還原的行為與 2.8.0 相同 (使用者回報或截圖紀錄)。
- **環境訊號**：`DashboardStoreTest`、`InsightsStoreTest` 以替身事件與 `Clock` 驗證跨日與改時區後重算；UI automation 在模擬器改時區後回到 App，總覽的本月數字與日期標題更新 (截圖紀錄)。
- **啟動順序**：UI 測試先把月目標改成其他值，再以重設的啟動參數重新啟動，Kotlin 的總覽顯示預設的月目標；平台實作在建立時沒有取用底層的 Service (單元測試)。
- **偏好同步**：第二、三組期間在 TCA 設定頁改月目標，Kotlin 總覽立即反映 (UI automation)；第四組之後在 Kotlin 設定頁改預設幣別，訂單新增表單的預設幣別跟著變 (UI automation)，UserDefaults 的值與遷移前寫入的值相同 (單元測試)。
- **AI 摘要**：`AiSummaryStoreTest` 以虛擬時間涵蓋串流、完成、失敗、未設定金鑰、30 秒逾時有內容與無內容、關閉時取消；金鑰不出現在任何 `StoreTester` 輸出 (以假金鑰字串搜尋測試輸出)。
- **每組套 LeoKit**：只更新該組 snapshot (含最大 Dynamic Type 與深色模式)；`Guards` 0 失敗；該組檔案從 `VisualTokenScanTests` 的允許清單移除。
- **行為不變**：UI automation 在 iPhone 17 模擬器逐一實測：匯率查詢與幣別切換、報價輸入與建議售價、總覽本月數字與走勢、分析的趨勢與熱度圖、AI 摘要串流與取消、設定變更後重啟仍保留、App 鎖開關 (生物辨識以模擬器的 enrolled 狀態)、從設定頁進入資料遷移狀態頁 (截圖紀錄)。
- **公式退場**：`grep -rn "struct DashboardStats\|struct InsightsStats" apps/ios/BuyLedger` 沒有結果；Kotlin 對照測試與 `InsightsStoreParityTests` 全部通過。
- **範圍外**：主檔、開團、訂單、移除 TCA、自填金鑰。

## Risks / Trade-offs

- [設定的 `Double` 與十進位轉換造成月目標顯示差異] → 轉換寫在 `PreferencesCodec`，以案例表與 `0`、`12345.67`、`10000000` 的來回轉換測試鎖定，Swift 的 `SettingsService` 以同一份案例表驗證。
- [AI 摘要每個片段跨界一次並替換整份狀態] → 跨界次數與現在的 action 數相同；宿主相等時不指派；以替身連續送 500 個片段，記錄對映時間總和 (`09` 的量測方法)，明顯變慢時先 `/spectra-ingest`。
- [Swift 與 Kotlin 各有一份偏好規則與供應商目錄，直到 `12`] → 案例表與目錄比對測試鎖定；`12` 移除 Swift 的一份。
- [匯率與幣別清單的規則只在 Swift] → 逐條列出並錄成案例表，`15` 以同一份驗證；之後若要統一另開 change。
- [`UserDefaults.didChangeNotification` 對任何 key 都會發出] → `PreferencesRepository` 重新讀取後值相同就不更新，額外成本是 7 次讀取。
- [四組讓本 change 很長] → 換 Store 的提交不更新 snapshot 參考圖，套 LeoKit 每組獨立可回退；某一組的畫面驗不過時，修正後再合併整個 change。

## Migration Plan

- 依「收尾順序」：合併後從 feature branch 出 3.0.0 的下一個 TestFlight build，使用者實機逐畫面確認後才 archive。
- 回退：revert 本 change 的 PR，或裝回前一個 3.0.0 build；偏好設定的 key 與格式不變，2.8.0 照常讀取。
