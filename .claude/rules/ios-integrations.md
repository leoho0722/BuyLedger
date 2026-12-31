---
paths:
  - "apps/ios/BuyLedger/Core/Networking/**"
  - "apps/ios/BuyLedger/Core/Storage/{AppConfigurationStore,KeychainCredentialStore}*.swift"
  - "apps/ios/BuyLedger/Resources/{Info.plist,Config*.xcconfig}"
  - "apps/ios/BuyLedger/App/Testing/TestDoubles/BLUITestCredentialStore.swift"
  - "apps/ios/BuyLedgerTests/**/*Credential*.swift"
  - "apps/ios/scripts/upload-testflight*.sh"
  - "apps/ios/BuyLedger/Core/Currency/{CurrencyMetadata,ExchangeRate}Service*.swift"
  - "apps/ios/BuyLedger/Core/Platform/**"
  - "apps/ios/BuyLedger/Core/Persistence/**/*{CurrencyMetadata,CampaignReminder}*.swift"
  - "apps/ios/BuyLedger/Features/AISummary/**"
  - "apps/ios/BuyLedger/Features/Campaigns/{Data,Domain}/**"
  - "apps/ios/BuyLedger/Features/Campaigns/Presentation/{CampaignReminder,CampaignPresentation,CampaignEdit}/**"
  - "shared/presentation/src/commonMain/kotlin/com/leoho/buyledger/shared/presentation/campaigns/CampaignReminder*.kt"
  - "apps/ios/BuyLedger/Features/Campaigns/Presentation/CampaignDetail/CampaignDetailInfoSection.swift"
  - "apps/ios/BuyLedger/Features/FX/**"
---

# iOS 外部服務整合

## 外部 API

- **App 不含任何供應商的 Key**，匯率與 AI 摘要的憑證向後端拿，AI 摘要也可以使用使用者自己的金鑰：任何人都能拆開安裝檔，放進去的值等於公開。
    - `Info.plist` 引用的設定會進入安裝檔，`Config.xcconfig` 的全部設定會連同值寫進打包的 log，兩處都不放 Key。`BackendHostConfigurationTests` 只允許 `Info.plist` 與範本出現已知的項目，本機的 `Config.xcconfig` 由 `upload-testflight.sh` 檢查。
    - `upload-testflight.sh` 的檢查不為了讓打包通過而放寬；修改後執行 `upload-testflight-tests.sh`。
- **後端發放的 AI 憑證可以被持有裝置的人取出，這是已評估並接受的風險**：它最多 1 小時後失效，損失由供應商工作區的花費上限限制。
    - 前提是 `backend-deployment` 規格的「The backend issues credentials only while the workspace of the AI provider is limited」成立；其他文件只引用這項需求，不另外列出條件，否則兩份會不一致。
    - 前提不成立時先暫停發放 (做法見 `apps/backend/README.md` 的「暫停或停用 AI 摘要的憑證」)，無法恢復時改由後端代送 AI 摘要的請求，App 不再取得供應商的憑證。
    - 不可寫成「取出的憑證只能使用選單內的模型」：供應商以模型群組限制，同一群組的其他模型仍可使用，限制損失的是花費上限。
- **發放的憑證只放在記憶體**，不寫進檔案、Keychain 或偏好設定：它很快就失效，保存只會多一個能讀到它的地方。保留、到期與換新由共用模組的 `IssuedAiCredentialSource` 負責，Swift 不另外保存。
- **金鑰一律放請求標頭，端點網址不帶金鑰**：連結的 `FirebasePerformance` 會自動上傳 `URLSession` 請求網址 (不收 header)。
    - AI 摘要由 LKAIKit 依憑證種類放標頭 (Anthropic 的 access token 是 `Authorization: Bearer`，API Key 是 `x-api-key`)；新增供應商前確認它的 client 不把憑證放進網址。
- **帶憑證或使用者內容的請求不跟隨轉址**：`URLSession` 預設會把自訂標頭與內容一起送往新的主機。`HTTPClient` 已經拒絕；要自己建立 `URLSession` 時 (例如交給 LKAIKit)，以 `RedirectRefusingDelegate` 當 delegate。
- **網路層錯誤訊息不內插網址、header 或設定值**，避免金鑰進入使用者可見訊息。
- **使用者可見訊息與診斷輸出不內插完整 URL 或 `URLRequest`** (含 `absoluteString`／`description` 等攤平存取)：避免憑證外洩。
    - `URLInterpolationScanTests` 以子字串比對守門 (見 `ios-unit-tests.md`)，改名後再內插等迂迴寫法守門抓不到，仍要人工複核。
- **`BackendClient` 是呼叫 BuyLedger 後端的唯一出口**：其他程式碼不組後端的網址、不取 App Check token，也不自己重試。
    - 只有後端回 401 時換新 token 再送一次，其他失敗直接交給呼叫端：重試會增加後端的用量，而且畫面本來就有重試按鈕。
    - 憑證的路由用 limited-use token：看得到請求標頭的人可以拿 token 換取憑證，有效時間要短。
    - 修改 token 種類、重試或失敗分類時，一起重錄 `shared/fixtures/platform/backend-client-cases.json`：另一個平台的用戶端要通過同一份。
    - 修改憑證或模型選單的讀取、解封或失敗分類時，一起重錄 `shared/fixtures/platform/backend-ai-service-cases.json`，理由相同。
    - 修改 `AISummaryService` 的失敗分類或升級 LKAIKit 時，以 `shared/fixtures/platform/ai-summary-failure-cases.json` 確認分類沒有改變。
- **`BACKEND_HOST` 只寫主機名稱，實際的值只放 `Config.xcconfig`**：xcconfig 把 `//` 當成註解，寫完整網址會被截斷；repo 是公開的，主機名稱不提交。
- **匯率與幣別清單只向後端拿，不呼叫匯率供應商**：供應商的 key 只有後端有。
    - 匯率以 `BackendRate` 讀取：`Decimal(string:)` 會把 `4.7abc` 讀成 4.7，所以先檢查整段文字；寫法只在 `shared/backend-contract/README.md` 定義。
    - 匯率頁只顯示回應提供的來源名稱，沒有時只顯示時間，不寫死供應商名稱：後端換供應商時，已安裝的 App 才不會顯示錯的名稱。
- **幣別清單 cache 只在後端回傳非空結果時替換**：空結果保留舊 cache 並回報。
- **AI 摘要的 30 秒上限、截斷與失敗都由共用模組的 `AiSummaryReducer` 判斷**，Swift 只提供串流，不另設逾時、也不自行判斷摘要是否為空。
    - 結束或到上限時已有內容 (去除空白後不為空) 就保留，到上限的標示截斷；沒有內容時顯示失敗與重試。
    - 摘要指令只留在 reducer、Swift 端的憑證只留在一次請求，不放進狀態、意圖與紀錄；失敗的紀錄只寫類別名稱。
    - 摘要的連線一律用 `AISummaryService.Connection().sessionConfiguration`，不用 `URLSession.shared`：後者的快取會把摘要內容寫入磁碟。
- **新增 AI 摘要供應商要一起改四處**：`AISummaryProvider` 的 case 與 `displayName` (設定畫面的說明用它稱呼供應商)、`AISummaryService` 建立 LKAIKit client 的分支、共用模組的 `AiSummaryProviderOption`，以及發放憑證與模型選單的後端；App 兩邊的目錄由 `ai-summary-provider-catalog` 案例檔比對。
    - 只有 `AISummaryService` import LKAIKit，並把它的錯誤轉成 `APIError`，再由 `SharedAiSummaryGenerator` 轉成共用模組的失敗種類；畫面與 reducer 只看失敗種類，換供應商不影響 Presentation。
- **使用者自填的 AI 摘要金鑰只存在 Keychain，經 iCloud 鑰匙圈同步**：讀取、更新與刪除的查詢都帶 `kSecAttrSynchronizableAny`，少了它就找不到同步的項目；accessibility 不可用 `ThisDeviceOnly` 結尾的值，否則不會同步。
    - 和發放的憑證誰先使用、被拒絕時怎麼處理，由共用模組決定 (`shared/CLAUDE.md` 的「憑證一律經 `AiCredentialResolver` 取得」)，Swift 不自己選；也不可以把這把金鑰送到 BuyLedger 的後端。
    - 更新與刪除會影響所有同步的裝置：測試一律傳入自己的 service 並在結束時刪除，UI 測試模式只用記憶體內的替身 (`BLUITestCredentialStore`)，不可碰正式的 service。
    - 失敗的紀錄由 `SharedSecureCredentialStorage` 寫，只含動作與系統錯誤碼。

## 行事曆 (EventKit)

- **開團訂購提醒經 `CalendarReminderService` 寫入與移除系統行事曆，請求 full access (`requestFullAccessToEvents()`)**：移除前要先 `event(withIdentifier:)` 讀回事件，write-only 讀不到。
    - Info.plist 帶 `NSCalendarsFullAccessUsageDescription`；權限只在新增或重建提醒時請求，不在啟動與移除時請求。
    - 移除時沒有完整權限就回報失敗，不可當成事件已經不存在；關閉提醒時以 `CampaignNotice.REMINDER_EVENT_REMOVAL_FAILED` 告知，請使用者自行到行事曆刪除，連結照常清除。
- **提醒連結存在獨立的 `CampaignReminderRecord`，不進 `Campaign` 領域型別**：`eventIdentifier` 是裝置本機資料。
    - 連結由共用模組的 `CampaignReminderReconciler` 寫入與移除；例外是開團刪除時，在刪除開團的同一交易清除該開團的連結 (見 `ios-data-layer.md`)。
    - 表單存檔後的提醒由表單的共用 Store 在存檔的同一個寫入內直接要求 `CampaignReminderQueue`，詳情刪除開團後「事件沒有移除」也直接交給它；結果由同一個視窗的開團清單 Store 告知一次，表單關閉或清單不在畫面上時仍會完成。清單、詳情與表單要帶同一個 `windowID`。
- **提醒是全天事件 (`isAllDay`)，時間由使用者自選並存成 `reminderTimestamp`**：事件日期與提示位移的換算只在 `CampaignReminderReconciler`，預設時間在共用模組的 `campaignDraft`，Swift 只原樣傳遞時間。
    - 儲存時名稱或時間變更即重建事件；開團詳情頁只顯示提醒時間，新增與移除走編輯頁。
- **重建提醒先建新事件、保存新識別碼後才刪舊事件** (`CampaignReminderReconciler.create`)：先刪後建在中途失敗會留下無法解析的連結。
    - 新事件建立失敗時連結維持指向舊事件；新識別碼保存失敗時移除剛建立的事件，舊事件與舊連結不變。
    - 刪舊事件失敗時連結已指向新事件 (不回滾)，但要以 `CampaignNotice.OLD_REMINDER_REMOVAL_FAILED` 告知，不可忽略。
- **開團刪除時，行事曆事件在本機刪除成功後才移除**：失敗不回滾，但要以 `CampaignNotice.REMINDER_REMOVAL_AFTER_DELETE_FAILED` 告知。
- **`requestAccess` 回 `granted`／`denied`／`restricted` 三態，寫入另可能拋 `noWritableCalendar`**：四種情境各自對應一種 `CampaignNotice`，不合併成單一「需要權限」。
    - `restricted` (家長監護或 MDM) 使用者無法自行開啟，`noWritableCalendar` 是找不到可寫入的行事曆而非權限問題；兩者的訊息都不得引導前往設定。
