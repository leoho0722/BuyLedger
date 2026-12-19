---
paths:
  - "apps/ios/BuyLedger/Core/Networking/**"
  - "apps/ios/BuyLedger/Core/Storage/AppConfigurationStore*.swift"
  - "apps/ios/BuyLedger/Core/Currency/{CurrencyMetadata,ExchangeRate}Service*.swift"
  - "apps/ios/BuyLedger/Core/Persistence/**/*{CurrencyMetadata,CampaignReminder}*.swift"
  - "apps/ios/BuyLedger/Features/AISummary/**"
  - "apps/ios/BuyLedger/Features/Campaigns/{Data,Domain}/**"
  - "apps/ios/BuyLedger/Features/Campaigns/Presentation/{CampaignReminder,CampaignPresentation,CampaignEdit,CampaignWrites}/**"
  - "apps/ios/BuyLedger/Features/FX/**"
---

# iOS 外部服務整合

## 外部 API

- **`EXCHANGE_RATE_API_KEY`、`ANTHROPIC_API_KEY` 內嵌於產物是已評估並接受的風險**，前提是產物不對外散布、金鑰為開發者自有。
    - 前提不成立時 (例如開始對外散布)，金鑰必須移出產物、改為執行期提供。
    - 撤換程序見 `apps/ios/README.md` 的「API 金鑰」一節。
    - 未記錄的內嵌不得僅因無人反對就視為已接受，本條即是該項記錄。
- **金鑰一律放請求標頭，端點網址不帶金鑰**：連結的 `FirebasePerformance` 會自動上傳 `URLSession` 請求網址 (不收 header)。
    - 匯率服務用 `Authorization: Bearer`，AI 摘要由 LKAIKit 依供應商放標頭 (Anthropic 為 `x-api-key`)；新增供應商前確認它的 client 不把金鑰放進網址。
- **網路層錯誤訊息不內插網址、header 或設定值**，避免金鑰進入使用者可見訊息。
- **使用者可見訊息與診斷輸出不內插完整 URL 或 `URLRequest`** (含 `absoluteString`／`description` 等攤平存取)：避免憑證外洩。
    - `TestSuiteIntegrityTests` 以子字串比對守門 (見 `ios-unit-tests.md`)，改名後再內插等迂迴寫法守門抓不到，仍要人工複核。
- **`ExchangeRateEndpoint.fetch` 送出前獨立拒絕含控制字元的金鑰** (避免注入 Authorization header 值)，不以 `URL(string:)` 的失敗 guard 取代；該 guard 仍要保留。
- **`ExchangeRateEndpoint.serviceError` 是唯一的服務錯誤映射**，`ExchangeRateService.fetchLatest` 與 `CurrencyMetadataService.refreshIfStale` (取 `/codes`) 共用，不在各 Service 內複製；請求組裝與解碼同樣收在 `ExchangeRateEndpoint`。
- **幣別清單經 `CurrencyMetadataService.refreshIfStale(604_800)` 打 `/codes` 並 cache 7 天**：只有非空結果才替換 cache，空結果保留舊 cache 並回報。
    - 寫入 closure 開頭先檢查空清單並拋 `.persistence(.emptyCodeList)`，該次 `write` 不 `save()`，舊 cache 原樣保留。
- **AI 摘要串流整體上限 30 秒**：逾時時有內容就保留並以 `truncationMessage` 標示截斷 (`phase` 為 `.finished`，不走 `errorMessage`)；串流結束或逾時都沒有內容 (去除空白後為空) 時顯示失敗與重試。
- **AI 摘要的供應商只在 `AISummaryProvider` 擴充，建立 LKAIKit client 只在 `AISummaryService`**
    - 畫面與 reducer 只看供應商值與 App 的 `APIError`，不 import LKAIKit，換供應商不影響 Presentation。

## 行事曆 (EventKit)

- **開團訂購提醒經 `CalendarReminderService` 寫入與移除系統行事曆，請求 full access (`requestFullAccessToEvents()`)**：移除前要先 `event(withIdentifier:)` 讀回事件，write-only 讀不到。
    - Info.plist 帶 `NSCalendarsFullAccessUsageDescription`；權限在實際新增或移除時才請求，不在啟動時請求。
- **提醒連結存在獨立的 `CampaignReminderRecord`，不進 `Campaign` 領域型別**：`eventIdentifier` 是裝置本機資料。
    - 連結以 `CampaignReminderLink` 值型別在 `CampaignService` (`fetchReminderLinks`、`saveReminderLink`、`removeReminderLink`) 與 `CampaignReminderFeature` 間傳遞；連結的寫入與移除只由 `CampaignReminderFeature` 發動；例外是開團刪除時由 `CampaignService.removeCampaign` 在同一交易清除該開團的連結 (見 `ios-data-layer.md`)。
- **提醒是全天事件 (`isAllDay`)，時間由使用者自選並存成 `reminderTimestamp`**：事件日期取 `calendar.startOfDay(for:)`，`EKAlarm(relativeOffset:)` 以該時間戳當天的分鐘數換算秒數，標題取 `Campaign.reminderTitle`。
    - 預設值為結單日 (沒有則今天) 上午 09:00。
    - 儲存時名稱或時間戳變更即重建事件；開團詳情頁只顯示提醒時間，新增與移除走編輯頁。
- **重建提醒先建新事件、成功後才刪舊事件**：`CampaignReminderFeature` 處理 `.rebuild(oldEventIdentifier)` 時先 `addReminder`，成功並寫入新連結 (`createResponse`) 後才 `removeReminder`。
    - 新事件建立失敗時連結維持指向舊事件，不呼叫 `removeReminder`；先刪後建在中途失敗會留下無法解析的連結。
    - 刪舊事件失敗時連結已指向新事件 (不回滾)，但要以 `delegate(.failed(.oldEventRemovalFailed))` 告知，不用 `try?` 吞掉。
- **開團刪除時，行事曆事件在本機刪除成功後才移除**：失敗不回滾，但要以 `CampaignReminderFeature` 的 `delegate(.failed(.eventRemovalAfterDeleteFailed))` 告知。
- **`requestAccess` 回 `granted`／`denied`／`restricted` 三態，寫入另可能拋 `noWritableCalendar`**：四種情境各自呈現對應訊息，不合併成單一「需要權限」。
    - `restricted` (家長監護或 MDM) 使用者無法自行開啟，`noWritableCalendar` 是找不到可寫入的行事曆而非權限問題；兩者的訊息都不得引導前往設定。
