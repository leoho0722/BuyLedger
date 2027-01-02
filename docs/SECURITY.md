# 安全原則與威脅模型

這份文件說明要保護什麼、哪些來源不能信任，以及哪些風險已經接受。設計、實作與審查碰到安全的取捨時以這裡為準；數值、規則細節與操作步驟以連結的文件為準。

repo 是公開的，所以這裡只寫原則，以及其他公開文件已經寫明的風險。

## 發現新的弱點時

還沒公開的弱點，不要把細節寫進檔案、commit、issue、PR 或留言：

- **開發者與 AI 工具**：先私下告訴 repo 擁有者。
- **外部回報者**：開一則 issue，只寫「想回報安全問題」，不附細節，由擁有者提供私下聯絡的方式。

## 要保護什麼

- **使用者的帳本**：訂單、客戶名稱、金額與照片存在使用者的裝置上，以及系統提供的備份。離開裝置的例外只有「送到第三方的資料」列出的項目。BuyLedger 的後端[收不到帳本的內容](../apps/website/public/privacy.html)。
- **使用者自己的 AI 金鑰**：只放在平台的安全儲存區，除了該供應商，不送給其他服務。
- **使用者的選擇**：同意之前，使用情形、當機與執行速度的紀錄不離開裝置。
- **供應商的憑證與費用**：ExchangeRate-API 的 Key，以及後端換來的 Anthropic 短效 token。
- **AWS 帳戶**：帳戶內還有另一個專案，不能因為 BuyLedger 而受影響。
- **發佈的管道**：正式環境的部署、App Store Connect 的 API 金鑰與 Android 的上傳金鑰。

## 不能信任的來源

新增或修改功能時，不可繞過或放寬「現有保護」。

| 來源 | 現有保護 | 依據 |
| --- | --- | --- |
| 對後端的請求 | 每條路由先驗證 App Check 才做事；每條路由都有速率上限，內容超過 4 KB 就拒絕 | [後端規則](../apps/backend/CLAUDE.md)、[`backend-api-access`](../openspec/specs/backend-api-access/spec.md)、[`backend-deployment`](../openspec/specs/backend-deployment/spec.md)、[`handler.go`](../apps/backend/internal/httpapi/handler.go) |
| 安裝檔與持有裝置的人 | App 內不放任何供應商的 Key；後端只發放短效的 AI 憑證，加密後只有提出請求的 App 解得開，App 只把它放在記憶體 | [`api-key-handling`](../openspec/specs/api-key-handling/spec.md)、[`backend-ai-service`](../openspec/specs/backend-ai-service/spec.md) |
| 拿到已解鎖裝置的其他人 | 使用者可以開啟帳本保護，回到前景與冷啟動時，顯示帳本內容之前要通過系統的驗證；裝置沒有螢幕鎖定時維持鎖定，不自行關閉 | [`app-lock`](../openspec/specs/app-lock/spec.md) |
| 網路上的回應與重新導向 | 帶憑證或使用者內容的請求不跟隨重新導向；讀不懂的回應當成失敗，不以假資料代替 | [iOS 外部服務規則](../.claude/rules/ios-integrations.md)、[共用模組規則](../shared/CLAUDE.md)、[產品政策](../CLAUDE.md) |
| AI 模型的輸出 | 只顯示在摘要畫面，不寫回帳本；請求不提供模型可以呼叫的工具 | [摘要的共用 Store](../shared/presentation/src/commonMain/kotlin/com/leoho/buyledger/shared/presentation/aisummary/)、[iOS](../apps/ios/BuyLedger/Features/AISummary/Data/AISummaryService.swift) 與 [Android](../apps/android/app/src/main/kotlin/com/leoho/buyledger/platform/LKAISummaryGenerator.kt) 的請求 |
| 使用者挑選的照片 | 縮小並重新編碼後才存檔，失敗的略過並告知張數；顯示前核對內容的雜湊 | [`order-photo-attachments`](../openspec/specs/order-photo-attachments/spec.md)、[共用模組規則](../shared/CLAUDE.md) |
| 裝置上的帳本與還原的備份 | 讀不懂的值回報毀損，不以 0 代替；毀損時不自動清空或重建，由使用者選擇並確認 | [共用模組規則](../shared/CLAUDE.md)、[`persistence-failure-recovery`](../openspec/specs/persistence-failure-recovery/spec.md)、[`android-app`](../openspec/specs/android-app/spec.md) |
| PR 的程式碼 | CI 的權限只有讀取，也不使用任何 secret；需要 secret 的部署是另一個 workflow，不為 PR 執行 | [`ci.yml`](../.github/workflows/ci.yml)、[`ci-guardrails`](../openspec/specs/ci-guardrails/spec.md) |
| 不在允許分支上的提交 | 正式環境只接受允許的分支，並由使用者在 GitHub 核准；agent 不代為核准 | [`backend-deployment`](../openspec/specs/backend-deployment/spec.md)、[後端規則](../apps/backend/CLAUDE.md) |

## 各個範圍的原則

### 後端與憑證

- **接受外部請求的函式讀不到長期有效的 Key**：ExchangeRate-API 的 Key 只有排程的函式能讀；後端不保存 Anthropic 的 API Key，只以自己的 AWS 身分換取 token。詳見[後端規則](../apps/backend/CLAUDE.md)的「安全」。
- **權限有上限**：函式的角色受權限邊界限制，部署身分不能讀取 secret 的值，也不能修改 API 本身。詳見 [`bootstrap.yaml`](../apps/backend/infra/bootstrap.yaml) 與[後端 README](../apps/backend/README.md) 的「部署」。
- **App Check 以平台的證明確認請求來自正式的 App**：Release 在 iOS 用 App Attest，在 Android 用 Play Integrity。詳見 [`backend-client-access`](../openspec/specs/backend-client-access/spec.md) 與 [Android README](../apps/android/README.md) 的「讓正式環境接受 Android App」。
- **App Check 的 debug token 等同通行證，也能通過正式環境的驗證**：不寫進檔案、log、對話、issue 或 PR，外流時刪除並換新。除錯用的提供者不可進入 Release。詳見 [iOS README](../apps/ios/README.md) 的「App Check debug token」與 [Android README](../apps/android/README.md) 的「後端主機與 Firebase」。
- **憑證只放請求標頭**，不放進網址、錯誤訊息與紀錄。詳見 [`api-key-handling`](../openspec/specs/api-key-handling/spec.md)。
- **疑似外洩時**照[後端 README](../apps/backend/README.md) 的「ExchangeRate-API Key 疑似外洩」與「AI 摘要的 token 疑似外洩」處理。

### 使用者自己的 AI 金鑰

- **不送到 BuyLedger 的後端**，也不寫進偏好設定、帳本、其他檔案與紀錄，畫面只顯示有沒有設定，不顯示內容。詳見 [`api-key-handling`](../openspec/specs/api-key-handling/spec.md)。
- **除了送給該供應商的摘要請求，只經平台安全儲存區自己的同步、備份或還原離開裝置**，雲端的複本要有端對端加密；iOS 用 Keychain，Android 用 Block Store。詳見 [`api-key-handling`](../openspec/specs/api-key-handling/spec.md) 與 [Android README](../apps/android/README.md) 的「資料存放位置」。

### 帳本、照片與備份

- **App 沒有匯入或匯出帳本檔案的功能**，從外部進來的檔案只有使用者挑選的照片。新增這類功能時，先把檔案列為不能信任的來源。
- **備份由系統執行**。Android 的雲端備份要有端對端加密才會執行，而且不含照片。詳見 [`android-backup-and-transfer`](../openspec/specs/android-backup-and-transfer/spec.md)。

### 送到第三方的資料

- **AI 摘要**只送出類別、品名、數量、單價與幣別，不送客戶名稱，由 App 直接送到 Anthropic；畫面要寫明送出什麼、送到哪裡。詳見 [`telemetry-transparency`](../openspec/specs/telemetry-transparency/spec.md)。
- **使用情形、當機與執行速度的紀錄**由 Firebase 收集，使用者同意才傳出，也不收集帳本的內容。App Check 不受這個選擇影響，iOS 不論是否同意也會向 Firebase 登記安裝識別碼，所以只能寫「不傳出紀錄」，不能寫「不連線」。詳見 [iOS 隱私規則](../.claude/rules/ios-firebase-privacy.md)與 [Android 規則](../apps/android/CLAUDE.md)的「平台能力」。
- **訂購提醒**把開團名稱與提醒時間寫進系統的行事曆，可能隨行事曆同步到其他服務。詳見[隱私權政策](../apps/website/public/privacy.html)。
- **改變送出的欄位、供應商或收集方式時**，同一個 PR 更新[隱私權政策](../apps/website/CLAUDE.md)與上述規則列出的說明。

### CI、部署與發佈

- **GitHub 不保存長期有效的雲端憑證**：部署以 OpenID Connect 取得短效憑證，每個環境的部署身分只信任這個 repo 對應的 GitHub environment；部署 workflow 的第三方 action 都固定在 commit。詳見 [`backend-deployment`](../openspec/specs/backend-deployment/spec.md)。
- **上傳前檢查 Key 沒有進入 App**：iOS 檢查兩家供應商的 Key，也檢查打包的 log，不為了讓打包通過而放寬；Android 檢查 AI 供應商的金鑰。詳見 [iOS 外部服務規則](../.claude/rules/ios-integrations.md)的「外部 API」、[iOS README](../apps/ios/README.md) 的「發佈 TestFlight」與 [Android README](../apps/android/README.md) 的「建置與確認」。
- **App Store Connect 的 `.p8` 與 Android 的上傳金鑰不進 repo**。詳見 [iOS README](../apps/ios/README.md) 與 [Android README](../apps/android/README.md) 的「上傳金鑰」。

### 公開的 repo 與 log

repo、issue、PR 與 workflow 的 log 都當成公開的：不寫憑證、帳號 ID、含帳號 ID 的 ARN、API 的主機名稱，以及 Firebase 與 Anthropic 的識別碼。完整清單見 [`backend-deployment`](../openspec/specs/backend-deployment/spec.md) 的「Cloud identifiers stay out of the public repository」。

## 已接受的風險

下面都是使用者明確接受的，依日期排列。前提沒有改變時，不必為它們增加防護，審查時也不用再提；變更會讓影響變大，或前提不再成立時，才重新討論。

- **iOS 的帳本保護不保證多工切換器的縮圖排除內容** (2026-08-15 記錄)：只保證回到前景要驗證。依據：[`app-lock-and-privacy-shield` 的設計](../openspec/changes/archive/2026-08-15-app-lock-and-privacy-shield/design.md)的「Risks / Trade-offs」。
- **iOS 的帳本使用系統預設的檔案保護等級，App 也沒有匯出或備份的出口** (2026-08-15 記錄)：裝置開機後解鎖過一次，檔案就可以讀取。依據：[iOS 規則](../apps/ios/CLAUDE.md)的「已裁定的產品決策」。
- **後端發放的 AI 憑證可以被持有裝置的人取出** (2026-12-24 接受，2026-12-26 改為短效 token)：它最多 1 小時後失效，損失由供應商工作區的花費上限限制。前提是 [`backend-deployment`](../openspec/specs/backend-deployment/spec.md) 的「The backend issues credentials only while the workspace of the AI provider is limited」成立，不成立時暫停發放。依據：[`04-ai-access-tokens` 的設計](../openspec/changes/archive/2026-12-27-04-ai-access-tokens/design.md)的「Context」、[`api-key-handling`](../openspec/specs/api-key-handling/spec.md)。
- **沒有取得 ExchangeRate-API 與 Anthropic 對目前用法的書面許可** (2026-12-27 接受)：供應商反對時可能停用 Key 或 token，匯率不再更新或 AI 摘要不能使用，帳本不受影響；其他影響見依據。依據：[`04-ai-access-tokens` 的決策](../openspec/changes/archive/2026-12-27-04-ai-access-tokens/decisions.md)的「不寄信詢問兩家供應商」。
- **正式環境使用 API Gateway 的預設主機名稱，不用自訂網域** (2026-12-27 接受)：更換 AWS 帳號或 API 類型後，已安裝的 App 要更新才連得到後端。依據：[`13-finalize-ios-3-0-0` 的決策](../openspec/changes/archive/2027-01-02-13-finalize-ios-3-0-0/decisions.md)的「正式主機名稱與 Kotlin」。
- **Android 的偏好設定檔毀損時回到預設值，包含關閉帳本保護** (2026-12-27 接受)：下次進入 App 時說明一次。依據：[`15-android-feature-screens` 的決策](../openspec/changes/15-android-feature-screens/decisions.md)的 B3。
- **暫時讀不到偏好設定時，iOS 不會因此鎖定** (2027-01-02 接受)：iOS 分辨不出「讀不到」與「沒有開啟」；Android 在裝置能驗證時先鎖定。依據：同一份決策的「暫時讀不到偏好設定檔時的 App 鎖定」。
- **後端沿用舊版 App 內建過的 ExchangeRate-API Key，不換新** (使用者 2027-01-02 明確接受)：內建它的 3.0.0 (427) 與更早的版本都已經不存在，現有的 3.0.0 (430)、(431)、(432) 都不內建。外洩時查詢額度可能用完，匯率暫時不更新，到時再換新。前提是內建它的版本沒有公開上架，也不再提供安裝；留下的打包 log 與 archive 不可分享。依據：[`13-finalize-ios-3-0-0` 的決策](../openspec/changes/archive/2027-01-02-13-finalize-ios-3-0-0/decisions.md)的「舊版 build 與內建的 Key」，以及 [iOS README](../apps/ios/README.md) 的「內建 Key 的舊版 App」。

## 已知但還沒接受的風險

這裡只收錄其他公開文件已經寫明的項目。它們不是接受，相關變更不可以讓範圍變大。

- **看得到 AI 憑證請求標頭的人，在 App Check token 到期前可以用它取得憑證**：所以這條路由用有效時間較短的 limited-use token。詳見 [`backend-client-access`](../openspec/specs/backend-client-access/spec.md)。
- **Android 的 Play Integrity 還沒有在手機上驗證**：模擬器無法驗證，公開發佈前要在手機上確認。詳見 [Android README](../apps/android/README.md) 的「上架的要求」。

## 什麼時候更新

- 新增外部來源、第三方服務、憑證、公開路由，或匯入與匯出的功能時，同一個 PR 更新這份文件。
- 新增「已接受的風險」要先經使用者明確同意，並附上日期與依據；不可以只因為文件提過就自行加入。
