## Why

3.0.0 是 BuyLedger 第一次上架 App Store。App 目前把 ExchangeRate-API 與 Anthropic 的 Key 寫在安裝檔裡，上架後任何人都能取出，換 Key 也必須出新版。`01-backend-service` 與 `02-backend-deployment` 已經準備好後端，本 change 讓 iOS App 改用它，並移除安裝檔裡的 Key。

本 change 接在 `12-migrate-orders-and-app-coordinator` 之後，在上架前的 `13-finalize-ios-3-0-0` 之前完成。AI 摘要的憑證是 `04-ai-access-tokens` 換發的短效 access token。

## What Changes

- 匯率與幣別清單改向 BuyLedger 後端查詢，App 不再直接連 ExchangeRate-API。匯率頁照舊顯示資料的公布時間；來源名稱改由後端提供，日後換供應商時不必出新版。
- AI 摘要的憑證改在使用摘要時向後端取得，加密傳回後只放在記憶體，最多用到到期前 60 秒。供應商回報憑證無效時自動換新並重做一次，使用者不會看到失敗。關閉其中一個視窗不會中斷另一個視窗正在等的憑證。
- 「更多」分頁的「設定」畫面可以選 AI 摘要的模型，選項由後端提供，正式版也能選 (目前只有 Debug build 能選)。更新選單最多讓摘要多等 5 秒。
- AI 摘要的預設模型從 Haiku 5.5 改成 Sonnet 5.6 (使用者 2026-12-25 決定)：品項多時數量較準，也較快；單價是 20 倍，由開發者付費。沒有另外選過模型的裝置更新後就改用 Sonnet。
- 每個後端請求都帶 Firebase App Check 的 token：正式版用 App Attest，開發用的 build 用 debug provider。
- **BREAKING** (開發環境)：`Config.xcconfig` 不再使用 `EXCHANGE_RATE_API_KEY` 與 `ANTHROPIC_API_KEY`，改填測試與正式環境的後端主機名稱。
- 上傳 TestFlight 的腳本加上檢查：設定檔或安裝檔裡還有供應商的 Key 時拒絕打包或上傳。
- 後端請求的重試與錯誤分類、AI 供應商的錯誤分類都錄成共用的案例表，之後 Android 以同一份驗證；測試另外確認 App 讀得懂日後後端多出來的欄位。
- 匯率頁、報價頁與 AI 摘要新增「無法完成 App 驗證」的錯誤訊息，移除「尚未設定金鑰」「額度用完」等不再出現的匯率訊息。無法分類的失敗有自己的類別與訊息，不再顯示成代碼 `unknown` 的服務錯誤。

## Non-Goals

- 不做使用者自填 AI 摘要 Key (屬 `13-finalize-ios-3-0-0`，它會建立在本 change 的憑證規則上)。
- 不做 Android (屬 `14-android-app-foundation` 與 `15-android-feature-screens`)。
- 不改 LKAIKit (由 `04-ai-access-tokens` 完成，這裡只升級版本)，也不改 AI 摘要的提示內容、30 秒上限與送出的欄位。
- 不在本 change 撤銷舊的 Key，等 3.0.0 上架且不再需要回退後處理。

**資料安全條件**：本 change 不讀寫帳本資料的格式，也不改變寫入方式，訂單、開團、主檔與照片不受影響。**回退**：裝回 `12-migrate-orders-and-app-coordinator` 的 build，它仍使用安裝檔裡的 Key，所以舊 Key 在上架前不撤銷。

## Capabilities

### New Capabilities

- `backend-client-access`: App 呼叫後端的唯一出口、App Check token 的取得與更新、主機設定、忽略不認得的欄位，以及匯率與幣別清單的讀取

### Modified Capabilities

- `api-key-handling`: 安裝檔不再含有供應商的 Key；新增發放的憑證只放記憶體、使用到何時，以及接受它可被取出的前提 (條件本身定義在 `backend-deployment`)
- `ai-order-summary`: 模型選項與預設由後端提供、正式版可以選模型；新增取得憑證失敗時的顯示
- `network-error-handling`: 新增「App 驗證失敗」分類，並把 AI 供應商的「沒有權限」和「Key 無效」分開；新增明確的「無法分類」；401 後換新 token 重試一次是唯一的例外；請求的組成改以後端用戶端驗證，移除不再使用的 `HTTPClient` 方法
- `telemetry-transparency`: 隱私清單也要涵蓋 App Check
- `ui-test-launch-harness`: UI 測試不連後端
- `app-localization`: 「模型」等文字改成所有 build 都使用，字串目錄不再標成手動管理
- `shared-presentation-store`: 平台能力的清單改為後端發放的憑證與模型選單；後端請求的重試與分類、AI 供應商的錯誤分類列入案例表

## Impact

- Affected specs: `backend-client-access` (新增)、`api-key-handling`、`ai-order-summary`、`network-error-handling`、`telemetry-transparency`、`ui-test-launch-harness`、`app-localization`、`shared-presentation-store`
- Affected code:
  - New: `apps/ios/BuyLedger/Core/Networking/Backend/`、`apps/ios/BuyLedger/Core/Platform/` 的後端憑證實作、`apps/ios/BuyLedger/Resources/BuyLedger.entitlements`、`shared/capabilities/` 的 `BackendAiService`、`IssuedAiCredentialSource`、`AiModelMenuRepository`、`AiModelSelection` 與測試、`shared/fixtures/platform/backend-client-cases.json`、`shared/fixtures/platform/ai-summary-failure-cases.json`
  - Modified: `apps/ios/BuyLedger/App/` (啟動順序、組裝根、UI 測試替身)、`apps/ios/BuyLedger/Core/Currency/`、`apps/ios/BuyLedger/Core/Networking/Client/APIError.swift`、`apps/ios/BuyLedger/Features/` (匯率、報價、AI 摘要、設定)、`apps/ios/BuyLedger/Resources/` (`Info.plist`、`Config.example.xcconfig`、`Localizable.xcstrings`)、`apps/ios/BuyLedger.xcodeproj`、`apps/ios/BuyLedgerTests/`、`apps/ios/BuyLedgerUITests/`、`apps/ios/scripts/upload-testflight.sh`、`shared/capabilities/`、`shared/presentation/`、`shared/bridge/`、`shared/build-logic/` (登記新的案例表)、`shared/fixtures/platform/`、`shared/CLAUDE.md`、`shared/README.md`、`.claude/rules/ios-integrations.md`、`.claude/rules/ios-firebase-privacy.md`、`apps/ios/CLAUDE.md`、`apps/ios/README.md`、`README.md`
  - Removed: `apps/ios/BuyLedger/Core/Networking/ExchangeRate/`、`shared/capabilities/` 的 `BuiltInCredentialReader` 與它的 Swift 實作
- 新的外部相依：`FirebaseAppCheck` (已在使用的 `firebase-ios-sdk` 套件內的另一個產品)；LKAIKit 升級到支援 access token 的版本
- 受影響的其他 change：`13-finalize-ios-3-0-0` 改由自己建立 `SecureCredentialStorage` 與 Keychain 實作 (只給自填的 Key 使用)；`14-android-app-foundation`、`15-android-feature-screens` 不再需要發放憑證的保存位置，並以本 change 的憑證規則與案例表為底
