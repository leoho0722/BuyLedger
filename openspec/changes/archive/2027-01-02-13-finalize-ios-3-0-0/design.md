## Context

- KMP 遷移第 13 個 change，Phase 6 唯一的 change。工作分支 `kmp/phase-6-finalize`，自 `features/kmp-3.0.0` 切出。
- 進場條件 (`kmp-migration-governance`)：使用者在含最後一個 Phase 4 change 的 build (`12`，或之後的 `03-ios-backend-credentials`，兩者寫入帳本的方式相同) 上，新增開團、新增帶照片的訂單、換照片、改狀態、對帳、合併與刪除訂單各做過至少一次，之後比對相同，而且沒有回退；使用者已實機確認 `03-ios-backend-credentials` 的 build。可以用測試資料，不設天數與 build 數；原本的「走完一輪完整代購」移到停止寫回之後、送審之前 (使用者決定 (2026-12-27))。安裝本 change 的第一個 build 之前，再比對一次確認相同，並做 Finder 本機備份。Phase 5 的 PR 在本 change 的 PR 合併進 feature branch、使用者確認過含它的第一個 build 之後就能合併，不必等本 change archive (使用者決定 (2026-12-28)，取代 2026-12-22 的順序)，見「分支銜接」。
- 現況 (`09` 至 `12` 與 `03-ios-backend-credentials` 之後)：
  - iOS 所有畫面是 Kotlin Store + SwiftUI + LeoKit，導覽是每個視窗一份的 `AppCoordinator` 與各分頁的 Coordinator；啟動經 `:capabilities` 的 `AppLaunchPreparer` (iOS 實作在 `Core/Migration/`) 對應成啟動階段，舊資料狀態是平台中立的 `LegacyDataState`。
  - 寫入經 `09` 的 Kotlin 提交佇列 (`LedgerWriter`)。iOS 啟動時以 `attachWriteBack(_:)` 接上 Swift 的 `LedgerWriteBackHook`，由 `LedgerWriteCoordinator` 執行寫回並保存 `writeIntentSequence`、`secondaryAppliedSequence` 與 `unresolvedMismatchSequence`；排他區段只讀共用資料庫的快照，SwiftData 的讀取與對齊在區段之外。寫回掛勾不是 `IosPlatformBindings` 的成員。
  - Swift 的 `MigrationEngine` 排程每天的比對、對齊與 `ReverseAlignment`；三個 `…Mirror` 只剩讀取探針，寫回由 `OrderWriteBack`、`CampaignWriteBack`、`LookupWriteBack` 重做；狀態頁 (`12` 改成薄的 SwiftUI) 顯示匯入、切換、影子期與寫回。
  - 切換沒有完成時不顯示任何帳本畫面，改為 `blocked(switchAborted)` 與使用者可按的重試 (`09`)。`LaunchDecision` 以 SwiftData 進入的分支只剩測試模擬 2.7.0 的落地時使用。
  - 遷移狀態檔 `Application Support/BuyLedger-migration-state.json` (`06`) 已預留 `writeBackStoppedAt`、`legacyStoreRetiredAt`、`legacyDataThrough`，由單一擁有者以欄位級更新改寫，寫回序號在另一個小檔；`MigrationMeta` 是鍵值表，`05` 已列出本 change 使用的五個鍵。`LedgerReset` 的 `moveAside` 會連同 `OrderPhotos/` 搬走整個 `BuyLedger-shared/`，只在根畫面之前的阻擋流程使用；`:data` 的開啟分成「只開既有」與「建立」。
  - 冷備份 (`06`)：匯入前的原始備份 (`original-`) 永不覆寫，之後的落地與對齊備份 (`landing-`、`alignment-`) 保留最新兩份；遷移期間不排除在裝置備份之外 (使用者決定 (2026-12-22))。
  - 金鑰：安裝檔與建置設定不含供應商的金鑰。匯率與幣別清單只向 BuyLedger 後端查；AI 摘要的憑證由後端發放，是最多 1 小時的 access token，`AICredentialResolver` 向 `IssuedAICredentialSource` 取得，只放在記憶體，關閉 App 後就消失。`AISummaryProviderOption` 只有 `id` 與內建的預設模型，可選擇的模型來自後端的選單。憑證以 `SecretText` 傳遞，帶著種類 (`access_token` 或 `api_key`)，只放進副作用內建立的請求。解析結果的來源是列舉，目前只有「後端發放」；App 還沒有任何保存憑證的安全儲存。
  - UI 測試模式以記憶體內的替身取代後端、App Check、發放的憑證與模型選單。
- 3.0.0 是第一次上架 App Store：2.x 只發佈到 TestFlight，使用者只有開發者本人，其裝置在 `08` 已切換。SwiftData 的 schema 範圍是 V16 至 V19，依 `schema-migration-plan` 在 3.0.0 之後才移除。
- `api-key-handling` 把「後端發放憑證給 App」記錄為已評估並接受的風險，前提是 `backend-deployment`「The backend issues credentials only while the workspace of the AI provider is limited」的三個條件成立；條件不成立時由開發者暫停發放，不必出新版 (`03-ios-backend-credentials`、`04-ai-access-tokens`)。AI 摘要目前沒有讓使用者自填金鑰的入口。
- 正式環境使用 API Gateway 的預設網址，目前只有 TestFlight 的 build 使用它。要不要改用自訂網域還沒決定，使用者決定 (2026-12-25) 等準備上架前再詢問一次 (`02-backend-deployment`)。

## Goals / Non-Goals

**Goals:**

- 3.0.0 只寫共用資料庫，舊 SwiftData store 在停止寫回時標記為退役，之後不會被自動匯入。
- App Store 的新安裝不建立 SwiftData store；留有未切換舊資料的裝置仍能完整搬進共用資料庫。
- 使用者可自填 AI 摘要金鑰，有自填時優先使用，沒有時使用 BuyLedger 後端發放的憑證；Store 只看到「自己的／BuyLedger 提供」。
- 使用者同意之後才收集使用紀錄，之後可以隨時更改；兩個平台共用同一個狀態與規則。
- 訂單表單新增選項、沒有商品的訂單、英文的數量與沒有成本的圖表，兩個平台的行為與文字相同。
- 送審的 build 使用由使用者確認過的正式主機名稱。
- `features/kmp-3.0.0` 可以合併回 `main`，3.0.0 可以送審；退件修正與 3.0.x 有固定的出版分支，之後 Android 從 `main` 接著開發。

**Non-Goals:**

- 不刪除 SwiftData 檔案與 SwiftData schema 程式碼 (留給仍有舊資料的裝置匯入；依 `schema-migration-plan` 在 3.0.0 之後另開 change 移除)。
- 不升共用資料庫的 schema (新的 `MigrationMeta` 鍵不需要 `.sqm`)，所以 TestFlight 期間仍可裝回前一個 3.0.0 build。
- 不做 Android (Phase 5)。上架順序由使用者決定為 iOS 先上架，Android 之後以 3.0.0 上架。
- 不修改後端、App Check 與發放憑證的規則 (`01-backend-service` 至 `04-ai-access-tokens`)；使用者選擇自訂網域時，後端的改動另開 change。不提供匯率的自填金鑰 (匯率只向後端查)。
- 不做 App 內匯出或雲端同步 (3.0.0 之後)。

## Decisions

### 內建金鑰與上架 (使用者決定)

**Supersedes**: api-key-exposure-mitigation / 維持建置期注入，把風險記錄為有前提的接受

- 原決定接受內嵌金鑰的理由是「能取得產物的人就是持有金鑰的人」，並規定散佈時金鑰必須移出產品。3.0.0 上架後這個理由不再成立。
- 使用者決定 (2026-12-22)：
  - 匯率 (`EXCHANGE_RATE_API_KEY`) 與 AI 摘要 (`ANTHROPIC_API_KEY`) 維持建置期注入的內建金鑰，匯率不做其他調整。
  - 另讓使用者可自填 AI 摘要金鑰，存在平台的安全儲存 (iOS 在本 change，Android 在 `15`)。保存方式由使用者在同一天選定：iOS 用 iCloud 鑰匙圈同步，Android 用 Google 的 Block Store。
  - 日後可能改由後端提供金鑰，3.0.0 之後另開 change。
- `api-key-handling` 的「An embedded credential is recorded as an accepted risk with its precondition」改寫 (MODIFIED)：
  - 新前提：金鑰屬於開發者；開發者接受任何人取得公開散佈的產品後都能取出金鑰並以開發者的帳號使用；每個內建金鑰的供應商帳號都已設定用量上限或用量通知。
  - 撤換程序加上「重新建置並發佈新版，已安裝的舊版在更新前會進入金鑰無效的失敗狀態；自填金鑰的使用者 AI 摘要不受影響」。
  - 預定的取代方式是由開發者營運的服務提供金鑰。
- 原規格「Distribution invalidates the acceptance」情境改為「缺少用量上限或通知時前提不成立，送審條件擋下」。
- 上架條件把原本「送審 build 的 `strings` 掃描找不到金鑰」改為「每個供應商帳號已設定用量上限或用量通知 (使用者回報)」。
- 決策來源：使用者。選項與安全提醒由主對話整理；使用者在了解「上架後金鑰可被取出、費用算在開發者帳號」後選定。

### 3.0.0 的金鑰由後端提供 (使用者決定)

**Supersedes**: 13-finalize-ios-3-0-0 / 內建金鑰與上架 (使用者決定)

- 使用者在 2026-12-24 決定供應商的金鑰改由 BuyLedger 後端提供，取代維持內建金鑰的決定。後端與 App 的做法見 `01-backend-service`「API Key 改由後端提供 (使用者決定)」與 `03-ios-backend-credentials`。
- 仍然有效：使用者可自填 AI 摘要金鑰，iOS 以 iCloud 鑰匙圈同步，Android 用 Google 的 Block Store (`15`)。
- 改變的部分：
  - 沒有自填金鑰時使用後端發放的憑證，不再有「未設定」這個狀態。
  - 「An embedded credential is recorded as an accepted risk with its precondition」已由 `03-ios-backend-credentials` 移除，本 change 不再改寫它；發放憑證的風險與前提記在「Issuing a provider credential is an accepted risk with its precondition」。
  - 上架條件由「每個供應商帳號已設定用量上限或用量通知」改為發放憑證的前提成立 (見「發佈、tag 與分支銜接」的「送審前的後端條件」)。匯率服務的金鑰只在後端，查詢次數由後端的排程決定，不隨 App 的使用者數增加。
- 決策來源：改由後端提供是使用者的決定 (2026-12-24)；上架條件的對應由主對話代選。

### 正式主機名稱：送審之前詢問使用者 (使用者決定)

- 使用者決定 (2026-12-25)：要不要讓正式環境改用自訂網域，等準備上架前再詢問一次。主機名稱寫在 App 裡，上架後換掉它，已安裝的 App 就連不到後端。一直用預設網址的代價與自訂網域的費用見 `02-backend-deployment`「先用 API Gateway 的預設網址，上架前再詢問一次 (使用者決定)」。
- 只能由使用者回答，不適用主對話代選的授權。沒有明確的答覆就是還沒決定，不當成維持預設網址。
- 時點：停止寫回的第一個 build 上傳後就問，有答覆才送審。那個 build 先用預設網址，只在 TestFlight 使用；使用者維持預設網址時可以直接送審，改用自訂網域時要另外出送審用的 build。等到要送審才問的話，使用者選擇自訂網域時還要等 DNS 生效並部署兩個環境，上架會延後。
- 詢問時提供：兩種選擇的差別、當時重新查過的價格，以及使用者要做的事 (註冊網域或指定現有網域的子網域、設定 DNS、核准正式部署)。
- 維持預設網址：記下使用者的答覆與日期，不改任何程式。
- 改用自訂網域：後端的改動另開一個 change，經自己的 PR 合併進 feature branch，完成後再以新的主機名稱出送審用的 build；本 change 只換掉 App 的主機名稱。那個 change 的範圍：
  1. `apps/backend/infra/bootstrap.yaml` 加上同區域的 ACM 憑證 (DNS 驗證)、`AWS::ApiGatewayV2::DomainName` 與 `AWS::ApiGatewayV2::ApiMapping`，沒有提供網域名稱時不建立。它們和 API 放在同一份模板，由使用者在本機部署；網域名稱在部署時當成參數傳入，不進公開 repo。
  2. 部署流程使用的角色不取得變更網域、憑證與對應的權限，理由和 API 相同：換掉主機名稱，已安裝的 App 就連不到後端。
  3. 先在測試環境以測試用的子網域部署並通過冒煙測試，再由使用者核准正式環境。
  4. 預設網址繼續提供服務，直到沒有還會用到的 build 依賴它：`03-ios-backend-credentials` 的 build 仍使用預設網址，需要把資料寫回 SwiftData 時還可能重新上傳。
- 送審用的 build 以決定好的名稱設定 `BACKEND_HOST[config=Release]`，使用者在實機確認匯率與 AI 摘要都正常。
- 決策來源：「上架前再詢問一次」是使用者決定 (2026-12-25)；詢問的時點、沒有答覆就不送審，以及後端的改動另開 change 由主對話代選。
- 未採用：在本 change 內一併改後端。本 change 不修改後端，而且使用者維持預設網址時，那些 task 就沒有內容。

### 停止寫回並標記舊 store 退役

- 停止寫回：iOS 不再呼叫 `attachWriteBack(_:)`，Kotlin 的 `LedgerWriter` 只留下提交佇列。移除範圍 (`09` 交接)：
  - Swift：`LedgerWriteCoordinator`、`LedgerWriteBackHook`、`LedgerExclusiveWork`、`LedgerMirroring`、`MirrorSequenceTracker`、`SerialWorkQueue`、`WritePermission` 等只給寫回用的型別，三個 `…WriteBack`、照片補回的 `requestPhotoRepair`、`MigrationEngine` 中的每天比對與對齊、`ReverseAlignment`、影子期與寫回統計的讀寫、`07` 的公式對照。訂單、開團與主檔的三個 SwiftData Service 只剩寫回在用，連同只給寫入用的 Swift 規則一起刪除；切換前的讀取改由三個唯讀的 `LegacyOrderReader`、`LegacyCampaignReader`、`LegacyLookupReader` 負責。序號檔在狀態檔與 `MigrationMeta` 都寫好退役之後才清掉寫回的序號；連續中斷的次數也記在這個檔，還有次數時保留檔案，沒有時刪除，之後需要時重新建立。沒有寫回的 build 不再更新兩個寫入序號，裝回 `03-ios-backend-credentials` 的 build 時會照「不能確定兩邊相同」對齊。
  - Kotlin：`attachWriteBack`、`LegacyWriteBack`、`WriteBackPolicy`、`WriteBackOperation`、`WriteResultCode`、`runExclusive` 與 `ExclusiveWork`、`makeSharedEnvironment` 的 `requiresWriteBack` 參數，以及各 repository 建立寫回操作的程式碼。`LedgerCommit.written` 只刪 `operation` 參數，`unchanged` 與 `didWrite` 留下；變更序號從 `09` 起就只看 `didWrite`，畫面的更新不受影響。以反射列出寫入函式的對照表測試也留下，只刪掉寫回操作的斷言，保留「成功時變更序號前進一次、沒有寫入時不前進」。開團重名與提醒連結的檢查移進寫入的交易：重名回傳 `CampaignSaveOutcome.NameTaken`，開團已經不在時回傳 `ReminderLinkSaveOutcome.CampaignMissing`，剛建立的行事曆事件隨即移除。
  - Kotlin 的 `LedgerLookupKind`、`LedgerFeeItemCollision`、`LedgerOrderSourceCollision`：`09` 為了寫回操作把它們移到 commonMain，這裡刪除 `WriteBackOperation` 之後沒有使用者，不刪會留在 Android 編得到的共用程式碼。`LedgerManagedLookupKind` 還是類別與對帳狀態管理 Store 的參數，移到 `:presentation` 並改名 `LookupManagementKind`。
  - `LaunchDecision` 以 SwiftData 進入的分支、落地程序，與模擬 2.7.0 落地的測試。
  - 保留：提交佇列、`waitForCommits()` 與等它的 `LedgerBackgroundTime`、變更序號與共用查詢；切換程序需要的快照、比對與讀取探針 (`MirroredPair`、三個 `…Mirror` 的 `readProbes`)，改成直接讀取兩個資料庫，因為切換在根畫面之前執行，這時沒有其他寫入；`LegacyLedgerExporter` 與讀取探針使用的 SwiftData 讀取。
  - `LedgerBackgroundTime` (`App/`，`09` 建立)：進背景時先等 `waitForCommits()`，遷移的等待原本就可以省略，現在只剩待匯入的裝置有匯入與切換要等。全新安裝沒有遷移的物件，仍要讓畫面關閉後的 `Commit` 做完，所以它不能跟著遷移的程式碼一起刪除。
  - SwiftData 由 `LegacyStore` (`Core/Migration/Import/`) 在啟動判斷需要匯入時才開啟，一次啟動最多開啟一次，不再由 App 進入點一律開啟。
- 退役標記：`writeBackStoppedAt`、`legacyStoreRetiredAt` 與 `legacyDataThrough` (舊資料的截止時間) 於根畫面之前寫進遷移狀態檔與 `MigrationMeta` 的同名鍵；鍵名已列在 `05` 的清單 (鍵值表，不需 `.sqm`)。兩處互為備援：狀態檔遺失時依 `06` 的規則以 `MigrationMeta` 重建。
  - 切換與退役是同一次寫入：這個 build 完成切換時，狀態檔在一次原子寫入內記下主要來源、切換時間與上述三個欄位，`MigrationMeta` 再以一個交易寫入相同的內容，沒有「已切換但還沒退役」的中間狀態。之前的 build 已經切換的裝置只補寫退役的三個欄位，順序相同。
  - 順序：狀態檔 → `MigrationMeta` (一個交易：三個鍵、`legacyStoreBehind` 的問題紀錄、刪除影子期與寫回的統計鍵) → 清掉序號檔中寫回的序號。每一步只讀前一步還留著的資料，在任何兩步之間中斷，下次啟動都以狀態檔的時間補完，日期不變，也不重複記問題。
  - 何時寫：有匯入完成標記，而退役標記不存在，或早於狀態檔的 `switchedAt`、`landedAt`，或早於共用資料庫記錄的兩邊上次相同的時間時就寫 (或重寫)，不以「第一次啟動」判斷。裝回前一個 3.0.0 build 或 2.7.0 再升級時，舊的標記會早於新的切換、落地或比對與對齊的時間 (3.0.0 的 build 不會重新切換，只會更新比對與對齊的時間)，重寫後才不會指向更舊的資料。寫入的時間一定晚於這些時間，裝置時間往回調也一樣。沒有 SwiftData 檔案的裝置不寫；以空白帳本開始的裝置在選擇當時就寫好，不再重寫。
  - 寫不進狀態檔：阻擋 (`retirementNotRecorded`)，只提供重試，因為沒有退役就使用時，之後共用資料庫被移開會自動匯入過期的 SwiftData。寫不進 `MigrationMeta`：照常進入主內容，下次啟動補寫。
  - `legacyDataThrough`：剛由切換程序確認兩邊相同時，等於切換的時間。之前的 build 已經切換時先讀序號檔：`writeIntentSequence` 與 `secondaryAppliedSequence` 相等、沒有 `unresolvedMismatchSequence`，而且沒有未完成的落地時，等於 `writeBackStoppedAt`；其他情況 (含序號檔不在) SwiftData 可能少最後幾筆，改記最後一次確認相同的時間 (在刪除統計鍵之前讀，取比對相同、對齊、匯入完成與切換中最晚的一個)，並記一筆 `legacyStoreBehind`，內容只有固定的原因代碼：`sequenceMissing`、`writeBackBehind`、`unresolvedMismatch`、`landingUnfinished`。使用者選擇「用另一份資料還原」時沒有比對，同樣記最後一次確認相同的時間，原因是 `notCompared`。復原畫面與狀態頁顯示的截止日期用這個值。
- 沒有退役標記時會怎樣：之後共用資料庫被移開重建，App 會自動匯入凍結的 SwiftData，使用者確認的是空白資料庫，卻拿到停止寫回當天的帳本。
- 停止前的最後一步：在本 change 的第一個 build 安裝前，於前一個 build 上以狀態頁「立即比對」確認相同，並由使用者做 Finder 本機備份。
- 驗證沒有寫入 SwiftData：`WriteBackStoppedTests` 以包一層的 `BuyLedgerDatabaseProtocol` 計數，建立、編輯、刪除一筆訂單後 `write` 呼叫數為 0，前後的 SwiftData 資料集 checksum 相同，而且沒有產生序號檔；要看檔案時 `BuyLedger.store`、`-wal`、`-shm` 三個一起看 (WAL 模式下只比主檔雜湊會假通過)。
- 決策來源：停止寫回是計畫 Phase 6 的決定；退役標記、重寫條件與截止時間由主對話代選，驗證方式依架構審查建議；同一次寫入、寫不進去時的處理與原因代碼是實作時決定 (主對話代選)。

### 啟動判斷的四種情況

- 判斷屬於 iOS 的 `AppLaunchPreparer` 實作 (`Core/Migration/`)，結果以 `LegacyDataState` 與啟動階段交給 Kotlin `AppSessionStore` (`12`)；Android 固定回報 `absent`。狀態檔遺失而共用資料庫可開啟且有完成標記時，先以 `MigrationMeta` 重建狀態檔，再依序判斷：
  1. 遷移狀態記錄共用資料庫為主要來源：以「只開既有」的方式開啟共用資料庫 (`05`，檔案不在時不自動建立)，需要時補寫退役標記；`LegacyDataState.imported` (記錄過 `legacyStoreAbsent` 且沒有匯入過時為 `absent`)。檔案不在、打不開、`quick_check` 不是 ok，或 `MigrationMeta` 沒有任何完成標記時，一律視同「共用資料庫不在」，依「共用資料庫不在時的移開順序」處理；不自動匯入、不補寫標記、不開啟 SwiftData。
  2. 沒有記錄共用資料庫為主要來源、沒有有效的退役標記、`BuyLedger.store` 不存在：新安裝。以「建立」的方式開啟共用資料庫 (原位置已有沒有完成標記的空資料庫時直接沿用，那是上一次中斷或移開留下的)，先記錄 `MigrationMeta.legacyStoreAbsent` 與時間，再把狀態檔寫成以共用資料庫為主要來源，不記退役；不開啟 SwiftData、不建立冷備份、不匯入；`LegacyDataState.absent` (App Store 的新安裝都走這條)。資料庫建立不出來時阻擋，只提供重試。
     - 沒有舊資料而共用資料庫有訂單 (推斷不出它是主要來源，例如沒有完成標記)：不能當成新安裝，也不自動採用。阻擋畫面列出訂單數，由使用者選擇「用另一份資料還原」或「移開目前的帳本」；沒有完成標記時內容不完整，只能移開。移開之後以空白帳本開始，沒有任何一條路徑會清除這些訂單。
  3. 沒有記錄共用資料庫為主要來源、沒有有效的退役標記、store 檔存在：在 `preparing` 下執行 `08` 的切換程序，切換與退役在同一次寫入完成；中止時依 `09` 進入 `blocked(switchAborted)`，自動重試仍受次數與保留份數的上限限制。使用者按下重試時放行一次，次數接著累計，不歸零。阻擋畫面不再寫「可以裝回 2.8.0」，因為 App Store 的安裝無法降版；`LegacyDataState.pendingImport` 直到完成。
     - SwiftData 沒有訂單而共用資料庫有訂單時 (落地後在 2.7.0 改用空白資料庫，再直接升級)，不清空也不重建，先在阻擋畫面列出兩邊的訂單數讓使用者選擇：「用另一份資料還原」記錄切換與退役，不寫 SwiftData (本 change 已沒有對齊)；「不還原並繼續」再確認一次後把共用資料庫移開保留，再照切換程序完成，SwiftData 沒有訂單，所以從空白開始。沒有任何一條路徑會清除這些訂單。可用空間不夠時說明需要多少，不改變任何檔案。共用資料庫沒有完成標記時內容不完整，不提供還原。
     - SwiftData 等著匯入而共用資料庫打不開或讀不出來時，算不出它的訂單數：SwiftData 有訂單才自動移開，沒有訂單時阻擋，由使用者重試或確認後移開；讀不到筆數時也不移開。
     - SwiftData 的檔案存在但打不開、讀不出來，或冷備份寫不出來：提供「改用空白資料庫繼續」，確認後把 SwiftData 的檔案移到備份目錄並要求重新啟動，下次啟動就是第 2 種。只有重試時，檔案壞掉的裝置會一直進不去。
  4. 沒有記錄共用資料庫為主要來源、有有效的退役標記：不自動匯入，顯示復原畫面 (見「退役裝置的復原」)。
- 完成標記有三種，有其中一種就算共用資料庫已填入資料：`importCompletedAt` (匯入完成)、`legacyStoreAbsent` (新安裝)、`startedEmptyAt` (本 change 新增，使用者在復原畫面選擇以空白帳本開始)。沒有標記的空資料庫只會在「建立資料庫」與「寫入標記」之間中斷時留下，不能當成使用者的帳本。
- 只以檔案是否存在判斷 `BuyLedger.store`，不以開啟是否成功判斷；第 1、2 種不開啟它，第 4 種只在使用者選擇重新匯入時才開啟。
- 「有效的退役標記」：`legacyStoreRetiredAt` 存在，且晚於狀態檔的 `landedAt` (或沒有 `landedAt`)。裝回 2.7.0 落地後 `landedAt` 較晚，表示 SwiftData 已由落地對齊成最新，走第 3 種並重新寫入退役標記。
- 第 3 種只會出現在「從切換前的裝置備份還原」或「落地後再升級」的裝置；以 V19 測試 store 驗證。V16 至 V18 的 store 由既有的 `SchemaMigrationTests` 涵蓋開啟時的遷移，本 change 不另測。
- 出口一，狀態檔存在但讀不出來：不進四種情況的判斷，也不改寫任何檔案。阻擋畫面提供「重試」與「以這台裝置上的資料繼續」。使用者確認繼續後，讀不出來的檔案改名保留，再依共用資料庫的紀錄決定：
  - 紀錄能確定主要來源，或記錄過有效的退役：以它重建狀態檔，已切換的裝置照常開啟共用資料庫，已退役的不會自動匯入。
  - 不能確定而 `BuyLedger.store` 存在：確認文字先寫明舊資料可能不是最新，使用者確認後移開共用資料庫 (保留檔案)，再匯入 SwiftData。例外是共用資料庫有訂單，而 SwiftData 沒有訂單、打不開或讀不到筆數：它可能是唯一有訂單的一份，所以不移開，先記下之後重建要移開，再重建狀態檔重新判斷；記不下時不改變任何檔案。
  - 兩者都沒有：當成狀態檔遺失，照新安裝處理。
  - 新的狀態檔先寫在保留用的檔名，再和原檔一次互換；任何一步失敗都維持原檔，下次啟動仍看到同一個畫面。
  - 理由：`09` 的「以這台裝置上的資料繼續」會移開共用資料庫並從 SwiftData 匯入，因為當時 SwiftData 由寫回保持最新；停止寫回之後照做，會以凍結的舊資料取代目前的帳本。
- 出口二，連續三次在開啟共用資料庫時中斷：沿用 `09`，不再自動開啟。
  - 還沒切換而 SwiftData 有訂單：重試不開啟舊檔就改名保留，再匯入並切換。
  - 還沒切換而 SwiftData 沒有訂單，或讀不到筆數：共用資料庫可能是唯一一份有訂單的資料，不自動移開。提供「重試」(再開啟一次) 與「移開目前的帳本」(確認後保留檔案，不再開啟它)；只有重試時，每次開啟都閃退的裝置沒有辦法使用 App。
  - 已切換：走「共用資料庫不在時的移開順序」。
  - 移開做到一半又終止時，啟動不自動接著做，因為次數仍在上限：顯示阻擋畫面，使用者按重試後才以同一個目標名稱、不讀舊檔的方式做完 (`09`)。
- 阻擋的原因與可以選的動作都以沒有 `default` 的 `switch` 列舉，新增原因時編譯會要求補上；除了狀態檔由較新的版本寫入，每一種原因都至少有一個動作。重試帶的是放行的項目，不是一個布林值。按下動作時原因已經改變 (另一個視窗先處理了)，那次動作不執行。
- 測試在 `BuyLedgerTests/Core/Migration/Launch/`，依情況分成多個類別：`LaunchDeciderTests` 列舉全部的狀況與下一步；`NewInstallationTests`、`PrimarySwitchTests`、`EmptyLegacyStoreTests`、`RetiredStoreRecoveryTests` 各涵蓋一種情況；`UnreadableStateFileTests`、`LaunchPreparationTests`、`LegacyStoreUnavailableTests` 涵蓋出口；`LegacyStoreRetirementRecordTests`、`SwitchInterruptionTests` 與各類別的「途中終止」案例涵蓋每個「兩步之間中斷後重啟」；`MigrationLaunchPreparerEngineTests` 接上正式的引擎確認交給畫面的結果。
- 決策來源：四種情況、完成標記、順序與狀態檔讀不出來時的處理由主對話代選，前三項依架構審查建議；沒有舊資料而共用資料庫有訂單、SwiftData 讀不出來、沒有訂單而連續中斷的處理是實作時決定 (主對話代選)，兩個出口的替代做法列在 `decisions.md`「等使用者決定」，使用者 2026-12-27 決定維持。「不還原並繼續」原本就地清空，使用者認為像是捨棄過去的資料，要保險一點，所以保留確認並改成移開保留 (改成移開由主對話代選)。新安裝不走匯入是因為 3.0.0 第一次上架，每位 App Store 使用者都會走這條路徑。未採用「狀態檔讀不出來時自動以 `MigrationMeta` 重建」：讀檔失敗可能只是暫時的，重試就能恢復，自動改寫會蓋掉原檔。

### 共用資料庫不在時的移開順序

- 適用：遷移狀態記錄共用資料庫為主要來源，但它不在、打不開、`quick_check` 不是 ok、沒有完成標記，或連續三次在開啟它時中斷。失敗畫面提供重試 (再開啟一次) 與移開，使用者確認「移開」後依序執行：
  1. 決定目標目錄名 `BuyLedger-shared-retired-<UTC 時間>`，在一次原子寫入內把狀態檔改成不再以共用資料庫為主要來源，並寫入 `pendingMoveAside` (`06`)。其他欄位不變，含退役標記；不寫 `landedAt`，寫了會讓退役標記失效，下次啟動就會自動匯入舊資料。
  2. 再以 `06` 的 `LedgerReset.moveAside` 把整個 `BuyLedger-shared/` (含 `OrderPhotos/`) 改名，在原位置建立新的空資料庫、複製統計與 `MigrationIssue`，最後清掉 `pendingMoveAside`。退役的三個鍵以狀態檔中有效的退役為準寫進新資料庫，狀態檔沒有時才沿用舊資料庫的紀錄；三種完成標記、匯入內容與主要來源的鍵都不複製 (`06` 已排除匯入完成標記，本 change 加上 `legacyStoreAbsent` 與 `startedEmptyAt`)。原因是連續三次中斷時改用 `09` 不讀舊檔的移開方式：只改名並建立新的資料庫，記下 `MIGRATION_META_LOST`，退役的三個鍵改由狀態檔寫進新資料庫。
  3. 在同一次啟動重新判斷：有有效退役標記的裝置進第 4 種 (復原畫面)；沒有退役標記也沒有 `BuyLedger.store` 的新安裝進第 2 種，以空白帳本開始，不顯示復原畫面；還沒退役而有 `BuyLedger.store` 的裝置進第 3 種，匯入並切換。
- 狀態檔寫不進去時，移開沒有開始，檔案都不變，維持原本的畫面。
- 為什麼先寫狀態檔：先搬檔時，兩步之間行程結束會留下「狀態為 `shared` 加上一個新的空資料庫」，和正常的主要來源分不開；裝回 2.7.0 時落地會以空資料庫為準清掉 SwiftData。先寫狀態檔時，中斷只會留下「狀態不是 `shared`、`pendingMoveAside` 有值」。
- 中斷後的補完：啟動判斷之前看到 `pendingMoveAside`，就依 `06` 從第 2 步接著做完，再進四種情況的判斷 (連續三次中斷時改由使用者按重試後接著做，見「啟動判斷的四種情況」)；復原畫面因此只會在移開完成後出現，不會在舊檔案上繼續寫。
- 已完成的移開不記進狀態檔，移開的目錄一律掃描 `BuyLedger-shared-retired-*` 取得。
- 確認移開的文字寫明檔案會保留，並依裝置分別說明接下來的結果：退役裝置「接著可以選擇以空白帳本開始，或從舊資料重新匯入」；沒有舊資料的裝置「接著可以用空白帳本開始」；還沒退役而有舊資料的裝置「接著會匯入這台裝置上的舊資料，舊資料可能不是最新的」。
- 決策來源：主對話代選，依架構審查建議；第三種確認文字與同一次啟動做完是實作時決定 (主對話代選)。

### 退役裝置的復原

- 適用：第 4 種情況，包含退役裝置上共用資料庫打不開時使用者確認移開之後 (見「共用資料庫不在時的移開順序」)。沒有退役標記的新安裝不會看到這個畫面。
- 復原畫面在 App 鎖解鎖之後顯示 (App 鎖開啟時先解鎖)，因為它寫著舊資料的截止日期；其他阻擋畫面不蓋住，使用者才知道發生什麼事並能重試，會改變主要來源或移開共用資料庫的動作在執行前才要求解鎖。提供兩個選項，都要再確認：
  - 「以空白帳本開始」：使用移開後建立的空資料庫 (不在時建立；原位置的資料庫有內容時先移開保留)，先寫 `MigrationMeta.startedEmptyAt`，再把狀態檔寫成以共用資料庫為主要來源，不匯入，退役的三個欄位不變。兩步之間中斷時狀態仍不是 `shared`，重啟後再顯示復原畫面。
  - 「從舊資料重新匯入 (資料截至 `legacyDataThrough` 的日期)」：先寫一份 `landing-` 冷備份，再以 `06` 的匯入把凍結的 SwiftData 匯入新資料庫並比對，匯入完成後在一次原子寫入內把狀態檔寫成以共用資料庫為主要來源與新的退役標記 (`legacyDataThrough` 沿用原值)；畫面寫明截止日期之後的資料不在舊資料中。匯入到一半中斷時再顯示復原畫面，再選一次會把做到一半的那一份也移開保留；匯入已經完成而只差狀態檔時沿用那一份，只再比對一次；比對不同時不就地清空，移開保留之後再匯入。需要的可用空間是 SwiftData 檔案的 3 倍，不夠時說明需要多少，不改變任何檔案。
  - SwiftData 的檔案已經不在時，只提供「以空白帳本開始」，並說明沒有可以匯入的舊資料。
- 選了動作而沒有做成時，回到原本的畫面並顯示「剛才的操作沒有完成，資料都還保留在這台裝置上」。不寫「資料沒有變更」，因為移開可能已經完成、之後的匯入才失敗，檔案的位置其實已經改變。
- 兩個選項都不刪除被移開的目錄 (含 `OrderPhotos/`，`LedgerReset.moveAside` 整個搬走)，狀態頁列出它們的數量與時間。
- 決策來源：主對話代選，依架構審查建議；冷備份、沿用已完成的匯入、空間檢查與沒有做成時的文字是實作時決定 (主對話代選)。

### 憑證收斂成 AI 摘要的能力，以供應商為鍵

- 以 `03-ios-backend-credentials` 為底：`IssuedAICredentialSource` (取得、換新與在記憶體內保留發放的憑證)、解析結果的來源與帶種類的 `AISummaryRequest` 都已存在。發放的憑證只放記憶體，所以 App 還沒有安全儲存；本 change 建立它，只給自填的金鑰用，另在來源加上「自填」，並加上「自填優先」的規則。
- 保存自填金鑰的 `SecureCredentialStorage` (`:capabilities`)：以帳號名稱讀、存、刪，都是 `suspend` 成員；讀取的結果分成找到 (`SecretText`)、沒有、失敗 (類別)，存與刪分成成功與失敗 (類別)。
  - account 是供應商的 `id` (`AISummaryProviderOption`)，共用程式碼不寫死任何供應商。
  - `IosAISummaryBindings` 加上 `userCredentials`，Koin 只有這一個綁定，不需要具名限定詞。
  - 失敗只有兩類：這台裝置不能使用安全儲存 (再試也不會成功) 與這次沒有成功 (可以再試)。紀錄由平台的實作寫，內容只有動作與系統的錯誤碼；共用程式碼只看類別。
- iOS 分成兩層：`KeychainCredentialStore` (`Core/Storage/`) 只讀寫 Keychain，`SharedSecureCredentialStorage` (`Core/Platform/`) 把它轉成共用模組的介面、對應失敗類別並寫紀錄。`KeychainCredentialStore` 的 service 是 `<bundle id>.user-credentials`，由建構參數傳入 (測試用不同的值)；accessibility 是 `kSecAttrAccessibleAfterFirstUnlock`；經 iCloud 鑰匙圈同步。只有一種保存方式，不做成列舉。
  - 自填項目的讀取與刪除查詢帶 `kSecAttrSynchronizableAny`；只用 `kSecReturnData` 與 `kSecReturnAttributes` 取值，不用 persistent reference；錯誤碼對應成失敗類別。依 Apple 文件，更新或刪除可同步的項目會影響所有裝置上的副本。金鑰經 iCloud 鑰匙圈 (端對端加密) 同步到同一個 Apple 帳號、有開 iCloud 鑰匙圈的裝置，換新 iPhone 後也還在；使用者關閉 iCloud 鑰匙圈時只留在本機。
- `AICredentialResolver`：
  - `resolve(provider)` 先讀自填的金鑰，有就直接使用，不向後端取憑證；沒有才交給 `IssuedAICredentialSource`。結果的來源多一種「自填」，種類是 `api_key` (以供應商的 API Key 標頭送出)，還沒處理它的地方無法編譯。
  - 讀取自填金鑰失敗時視為沒有，改用發放的憑證；失敗由平台的實作記錄 (不含金鑰)。
- 供應商拒絕憑證時依來源處理：發放的依 `03-ios-backend-credentials` (無效時換新並重做一次，沒有權限時不換新)；自填的不論無效或沒有權限，都直接顯示驗證失敗，訊息寫明是使用者自己的金鑰、可到「更多」分頁的「設定」更換或清除，已存的金鑰保留，不改用發放的憑證。
- AI 摘要：`AISummaryStore` 在副作用內以 `resolve` 取得憑證放進 `AISummaryRequest` (`10` 的寫法不變)。可選擇的模型仍來自後端的選單，自填金鑰不改變模型的規則。有自填金鑰時，後端連不上也能產生摘要：唯一還會等後端的是過期的模型選單，最多等 5 秒 (`03-ios-backend-credentials` 定下的上限)，逾時用上次的選單或內建的預設模型。選單裡沒有這個供應商代表後端不再對這個版本的 App 發放憑證，不影響自填的金鑰，模型用使用者選擇的或內建的預設。`AISummaryGenerator.isAvailable()` 維持「這個平台提供 AI 摘要」的意思。
- 匯率只向後端查，App 不使用匯率服務的金鑰，所以沒有自填的選項。
- 設定畫面的 Store：狀態只有「AI 摘要金鑰：自己的／BuyLedger 提供」、清除的確認是否顯示，與存取的進行中、失敗狀態 (儲存失敗、清除失敗，各帶錯誤類別)。用哪一種直接由 `SecureCredentialStorage` 讀取，不經 `AICredentialResolver`，所以打開設定不會向後端取憑證；讀取失敗時顯示「BuyLedger 提供」，與產生摘要時的行為相同。畫面每次出現都重新讀取，其他裝置同步過來的變更也會更新。輸入中的金鑰留在 SwiftUI sheet 的本地狀態，按「儲存」時才以 `SecretText` 放進儲存意圖送一次 (唯一可以帶金鑰的意圖；`toString` 已遮蔽，Store 處理後不保留)。存與刪放進 `NonCancellable`，關閉畫面時不會只做到一半。
- 「更多」分頁的「設定」畫面，在既有的 AI 區段 (開關與模型) 加上金鑰：
  - 一列顯示目前使用「自己的金鑰」或「BuyLedger 提供」；點選後開啟輸入 sheet，內含 `SecureField`、「儲存」與「清除自己的金鑰」。
  - 儲存前去除前後空白，空白不能儲存；儲存成功後關閉 sheet 並更新那一列，失敗時 sheet 不關閉、保留輸入並顯示錯誤。
  - 取消時直接關閉，不詢問是否捨棄；輸入欄有內容或正在寫入時不能下滑關閉，避免誤觸。
  - 清除前先確認，確認訊息寫明「會從所有同步 iCloud 鑰匙圈的裝置移除」，並說明之後改由 BuyLedger 提供。
  - 畫面從不顯示已存的金鑰內容，再次開啟 sheet 時輸入欄是空的；字串加 zh-Hant 與 en。
- 測試：單元測試每次使用不同的 service 並在結束時刪除；UI 測試模式以記憶體內的替身保存自填金鑰，預設沒有，啟動參數可以讓它一開始就有一把明顯的假金鑰，不建立可同步的 Keychain 項目。否則在登入 iCloud 的裝置上執行測試，會覆寫或刪除使用者真的金鑰，並同步到所有裝置。
- 金鑰值不寫進 UserDefaults、共用資料庫、App 的檔案或 log，不進 Store 的狀態或輸出，也不送到 BuyLedger 的後端。
- 範圍外：匯率的自填金鑰，以及儲存前驗證金鑰是否有效 (無效的金鑰在產生摘要時顯示)。
- 決策來源：自填並存在平台的安全儲存、iOS 用 iCloud 鑰匙圈同步是使用者的決定 (2026-12-22)；沒有自填時由後端提供是使用者的決定 (2026-12-24)；發放的憑證只放記憶體是使用者的決定 (2026-12-26，由後端的 change 記錄)，所以安全儲存移到本 change 建立；自填優先、被拒絕時的處理與畫面由主對話代選。
- 未採用：
  - 自填金鑰被拒絕時改用發放的憑證：使用者不會發現自己的金鑰已失效，費用也會在不知情下改由開發者負擔。
  - 設定畫面向後端確認能不能發放憑證：只是打開設定就會多一次取憑證的請求，沒用過 AI 摘要的裝置也會收到憑證。
  - 保留具名限定詞與保存方式的列舉給日後使用：目前只有一個實例與一種方式，需要時再加。

### 冷備份與移開目錄的保留

- `original-` (匯入前的原始冷備份)：3.0.0 不自動刪除，保留到移除 SwiftData 的 change。
- `landing-`、`alignment-`：從 `switchedAt` 與 `writeBackStoppedAt` 之中較晚的時間起算，滿 30 天後於啟動時刪除，在主內容出現之後執行，刪不掉時留到下次；判斷用注入的時間。裝回寫回的 build 再升級時兩個時間會不同，取較晚的才不會提早刪除。沒有切換過的裝置全部保留。
- 停止寫回之後不再產生 `alignment-`；從舊資料重新匯入時仍會寫一份 `landing-`，因為 `original-` 是第一次匯入時的內容，之後 SwiftData 又改過。重新匯入完成就是一次新的切換，30 天從那時重新起算。
- 移開的共用資料庫目錄 (掃描 `BuyLedger-shared-retired-*`)：不自動刪除 (可能含唯一一份停止寫回之後的資料)；狀態頁列出數量與時間，不列路徑。
- 冷備份與移開目錄都納入裝置備份 (使用者決定 (2026-12-22))。
- 冷備份不是退路：TestFlight 期間的實際退路是裝回前一個 3.0.0 build，需要寫回 SwiftData 時再從 tag 重新上傳 `03-ios-backend-credentials` 的 build (仍會寫回並在啟動時對齊)，以及使用者的 Finder 備份；冷備份是更早的快照，只用於調查。
- 決策來源：依使用者決定 (2026-12-22，匯入前的原始冷備份另外保留)；各類的期限由主對話代選，使用者可調整天數。

### 資料遷移狀態頁只留匯入、切換與退役

- 只顯示：資料能不能正常使用；匯入的時間與各實體筆數；切換的時間；退役時間與舊資料的截止日期 (`legacyDataThrough`)；移開的共用資料庫的數量與時間；異常清單；「重新檢查」(需要處理時)。移除影子期、寫回、主要來源與回退路徑的區段與「立即比對」。
- 筆數讀匯入時已經存進共用資料庫的 `importEntityCounts`，兩邊顯示同一份：兩邊相同才算匯入完成，切換之後也不再開啟 SwiftData，算不出它目前的筆數。從空白開始的帳本沒有匯入，不顯示筆數，另外說明沒有匯入舊資料。
- 需要處理的原因和阻擋畫面使用同一份文字。阻擋時「重新檢查」就是阻擋畫面的重試，放行一次，次數接著累計。讀不出共用資料庫時不說資料可以正常使用。
- 設定頁的入口只在 `LegacyDataState` 不是 `absent` 時顯示 (`12`)；頁面的移除時機與 SwiftData 一起。
- 決策來源：主對話代選；筆數的來源、說明文字與移開目錄只列數量與時間是實作時決定，主對話採用。

### 裝置轉移以備份內容檢查驗證

- 做法：使用者以 Finder 未加密備份，主對話從 `Manifest.db` 確認 `BuyLedger-shared/` 下的資料庫與 `OrderPhotos/`、遷移狀態檔與 `MigrationBackups/` 都在備份內；使用者若有第二台 iPhone，另以該備份還原並開啟 App 確認資料 (選做)。
- 不驗證的範圍：快速開始的實際傳輸過程不會被驗到；備份內容齊全是它能帶走資料的必要條件。
- 決策來源：使用者決定 (2026-12-22)，接受以 Finder 備份內容檢查取代兩台裝置實測快速開始直傳；檢查清單由主對話代選。

### 收集使用紀錄之前先取得同意 (使用者決定)

- 使用者決定 (2026-12-27)：兩個平台都收集使用情形、當機與執行速度，第一次開啟時先詢問，設定頁可以隨時更改。Android 的畫面與 SDK 在 `15`；兩個平台共用的狀態與規則在本 change 建立。
- 順序：啟動檢查 → App 鎖 → 詢問頁 → 主內容。詢問頁在 App 鎖之後，因為回答的人應該是帳本的使用者；在主內容之前，因為之後才問就要先決定還沒回答時算不算同意。阻擋畫面出現時不詢問。
- 選擇存在共用的偏好設定 (`settings.telemetryConsent`)：還沒回答、同意、不同意三種。`AppSession` 保存目前的選擇，經 `TelemetryCollector` 介面交給平台套用；設定頁的開關由設定的共用 Store 寫入同一個偏好 (`SettingsIntent.TelemetryToggled`)，`AppSession` 收到偏好改變後套用。寫不進去時不套用並再詢問一次，畫面上的選擇和裝置上的相同。
- iOS 的做法：
  - `Info.plist` 的三個收集開關都是關閉，回答之前不收集。SDK 會記住執行期的開關而且優先於 `Info.plist`，所以每次啟動都依保存的選擇重新套用，不只在改變時設定。
  - Performance 的自動量測在 `FirebaseApp.configure()` 之前設定，之後才關閉要到下次啟動才停止；這段期間量到的內容由收集的開關丟棄。
  - 關閉或不同意時刪除裝置上還沒傳出的紀錄。收集關閉時當機仍會寫在裝置上，之後同意就會一起送出；Firebase 共用的傳送佇列則不看收集的開關就會送出。
  - 沒有同意時，App 一啟動就刪除兩樣 2.x 留下的東西，之後才建立其他物件：Crashlytics 自己保存的開關 (2.x 曾設為開啟，SDK 一初始化就會依它傳出舊的當機紀錄)，以及傳送佇列 (SDK 載入後 0.5 秒就開始送出，不等 `FirebaseApp.configure()`)。Analytics 的紀錄不在這個佇列，初始化之後套用「不收集」時以 `resetAnalyticsData()` 刪除。
  - 正在傳送的紀錄攔不回來，Android 的佇列也刪不掉，所以兩個平台的設定頁都寫明關閉前已準備傳送的紀錄仍可能送出。
  - 三個 SDK 的呼叫集中在 `FirebaseTelemetryClient`，`TelemetryService` 與 `CrashDiagnosticsClient` 只決定什麼時候呼叫，測試以替身確認順序。
  - 資料遷移的摘要也是當機服務的一筆紀錄，沒有同意時不記。
- 詢問頁只有一個問題：說明收集什麼、不含什麼 (訂單內容、客戶姓名、金額、備註與照片)、由誰代為收集、之後在哪裡更改。兩個回答的外觀份量相同，沒有預選，也不能不回答就略過。
- 保證的範圍是「紀錄不會離開裝置」，不寫成「不會連線」：Performance 在關閉時仍可能向 Google 取得設定。實機檢查網路之後，再由使用者決定維持這個寫法或移除 Performance。App Check 用來保護後端，不收集使用情形，不受這個選擇影響。
- 隱私權政策在 `https://buyledger.leoho.app/privacy` (使用者決定網址與放在 CloudFront)，詢問頁與設定頁的隱私權區段都有連結，用瀏覽器開到 App 語言的段落。
- 決策來源：先詢問、放在首次使用頁、設定頁可以更改、兩個平台都收集是使用者決定；順序、保存位置、刪除未傳出的紀錄、一個開關與保證的範圍由主對話代選。
- 未採用：
  - 分成三個開關：使用者不容易分辨三種紀錄的差別，設定頁也會多出兩列；三種都由同一個服務代為收集。
  - 同時加上功能介紹頁：和詢問沒有關係，第一次使用時要多按幾次。
  - 每次啟動都重新詢問不同意的人：違反使用者已經做的選擇。

### App 鎖定而裝置沒有螢幕鎖定

- 開啟 App 鎖定之後把裝置的密碼關掉，或換到還沒設定密碼的裝置時，系統沒有可以驗證身份的方式。這時維持鎖定，說明要先到系統設定開啟密碼，再回到 App 試一次；不自動解除，也不提供略過的按鈕。
- 共用的驗證結果多一種 `UNAVAILABLE` (裝置不能驗證)，和「使用者取消」、「沒有通過」分開，畫面才能說明原因。回到前景時重新確認，設定好密碼就可以驗證。
- 資料無法使用的阻擋畫面在執行動作之前要求解鎖時，也用同一份說明。
- 決策來源：使用者先詢問這個情況會不會發生，主對話說明後，依提問時的建議維持鎖定 (主對話代選，使用者可以再改)。未採用「沒有密碼時不鎖定」：拿到裝置的人關掉密碼就能打開帳本。

### 和 Android 一致的四項 (使用者決定)

使用者決定 (2026-12-27) 以下四項以 Android 的做法為準，兩個平台的行為與文字相同，外觀依各自的平台。

- 訂單表單新增選項：四種主檔都推入一頁新增頁，不再用只有一個輸入欄的視窗。寫入失敗時留在這一頁、保留輸入並在欄位下說明原因；成功後選取新的選項，新增頁與選擇頁一起關閉，回到表單。
  - 這一頁由共用 Store 的 `addOption` 狀態推入，SwiftUI 不另外保存。寫入途中按返回時送出 `AddOptionLeft`，共用 Store 把這次新增改記為「離開後仍在寫入」(`pendingOption`)：寫入照常完成，成功時只更新選項、不替使用者選起，失敗時由訂單表單以視窗說明；寫完之前不能儲存、關閉表單或再新增選項，對應的按鈕都停用。
  - 返回時不詢問要不要捨棄：只有一到兩個欄位，重新輸入的代價很小，而且返回手勢是系統的操作，攔下它要改掉原生的返回按鈕。
- 沒有商品的訂單：列表、總覽、開團與合併都顯示目前語言的說明文字。資料層只回報沒有商品，文字由畫面決定，切換語言時才會跟著改變。
- 英文的數量：1 用單數。數量寫在字串目錄的單複數變化，不在程式裡判斷；中文不變。
- 分析頁的成本結構：列入統計的訂單都沒有成本時顯示說明文字，不畫空的圓環。
- 決策來源：四項都是使用者決定；返回不詢問、由共用狀態推入與單複數寫在字串目錄由主對話代選。

### 發佈、tag 與分支銜接

- 開工閘門：依治理規格的 Phase 6 條件，使用者在 `12` 或之後的 `03-ios-backend-credentials` 的 build 上把列出的操作各做過一次，之後比對相同，而且沒有回退；`03-ios-backend-credentials` 已歸檔，使用者已實機確認它的 build；不設天數與 build 數 (使用者決定 (2026-12-27))。送審前的「走完一輪完整代購」是停止寫回之後的確認，不是進場條件。
- 收尾依序 (每一步完成才做下一步)：
  1. 本 change 的 PR (實作與 build 號改動) 合併進 feature branch，刪除 phase branch。
  2. 以預設的主機名稱出停止寫回的第一個 TestFlight build、上傳、標 `ios-v3.0.0-b<build>`；從此 feature branch 凍結。之後使用者選擇自訂網域，或決定等 Kotlin 的正式版再送審時，那個改動合併後重出 build，從這一步重新開始，凍結從新的 tag 起算；Phase 5 的共用改動也是這樣，第一個 PR 合併之後出下一個 build (430)。
  3. 使用者實機確認。
  4. 裝置轉移驗證 (見「裝置轉移以備份內容檢查驗證」)。
  5. 核對 3.0.0 上架條件：Phase 0 至 4 與 6 都已合併、畫面只用 LeoKit token、TCA 已移除、使用者在含 Phase 5 共用改動的 build (430 以後) 上走完一輪完整代購、「送審前的後端條件」成立。Android App 的實機確認與上架不是 iOS 3.0.0 的條件，不等它。
  6. 開 PR (`features/kmp-3.0.0` → `main`，merge commit)，由使用者決定什麼時候合併。
  7. archive 本 change：在 feature branch 切出的短命分支進行，經 PR 合併進 feature branch，再隨第 6 步的 PR 進 `main`。feature branch 已經合併回 `main` 時，改以 `main` 為基準。
- 合併回 `main` 與合併後的工作不是本 change 的 task，archive 不等它們 (使用者決定 (2027-01-02))。合併之後由主對話直接進行：從 build tag 切出 `release/ios-3.0`、刪除 feature branch、確認後端部署，再以一個 PR 移除遷移期間的規則與 CI 設定；逐項的內容見 `decisions.md`「封存不等合併回 `main`」。
- 送審、審查結果與上架不是本 change 的 task，archive 不等它們 (使用者決定 (2027-01-01))。送審由使用者在 App Store Connect 操作，之後依下方「iOS 的出版分支」處理；封存之後以治理規格為準。
- 送審前的後端條件 (`03-ios-backend-credentials` 之後，匯率與 AI 摘要都依賴後端)：
  - 四個後端相關的 change (`01-backend-service` 至 `04-ai-access-tokens`) 都已歸檔，正式環境通過冒煙測試；使用者選擇自訂網域時，那個 change 也已歸檔。
  - 發放憑證的前提仍然成立：使用者在 Anthropic 逐項核對 `backend-deployment`「The backend issues credentials only while the workspace of the AI provider is limited」的三個條件，日期寫進紀錄；同時確認 AI 摘要的用量記在正式工作區 (`03-ios-backend-credentials` 的實機確認沒有單獨回報這一項)，否則花費上限不會生效。使用者已在 2026-12-29 與 2027-01-01 核對，都成立。核對的是當下的設定；之後的送審依規格核對，不屬於本 change 的 task；任何一項不成立時不送審，並依該需求暫停發放，直到條件恢復。
  - 正式主機名稱已由使用者決定 (見「正式主機名稱：送審之前詢問使用者 (使用者決定)」)，送審的 build 使用的就是它。
  - 送審的 build 通過 `03-ios-backend-credentials` 加進上傳腳本的四項檢查 (設定、安裝檔與打包 log 沒有供應商的金鑰，主機名稱是正式環境)。
  - ExchangeRate-API 的條款 (`02-backend-deployment` 的「Open Questions」)：使用者決定 (2026-12-27) 不寄信詢問，直接送審；依據與風險見 `04-ai-access-tokens` 的 `decisions.md`「不寄信詢問兩家供應商」。
- 送審前的隱私權條件：公開的隱私權政策網址已由使用者提供並加進 App；App Store Connect 的「App 隱私權」由使用者依 `apps/ios/README.md` 的對照表填寫；使用者在最後一個 build 上確認設定頁的開關；已經選過的手機不會再出現詢問頁，改以 UI 測試確認。
- 合併回 `main` 會第一次在 `main` 觸發後端的部署流程：測試環境重新部署，正式環境停在等待使用者核准。後端程式和正式環境上的相同時，核准與否不影響上架。
- 為什麼 archive 排最後：實機確認或上架條件不成立時還要改 change 的內容。為什麼不等合併回 `main`：什麼時候合併由使用者決定，合併前想再調整的內容也不在原本的規劃內，另開 change 或 PR 處理。
- 凍結：從停止寫回的第一個 build 標 tag 到 feature branch 合併回 `main` 之間，feature branch 只接受下列三種合併，不接受 `main` 的修正 (等合併回 `main` 之後再處理)，避免多出沒有在 TestFlight 驗過的改動。建置輸入指上傳腳本檢查的檔案 (`BUILD_INPUTS`)，Markdown 除外；改到它就重出 build。凍結期間的 PR 都由使用者同意才合併。
  - 第 3 至 5 步發現的問題：修正經 `kmp/phase-6-fix-<m>` 的 PR，重出 build 並標新的 build tag，凍結從新的 tag 重新起算。
  - 使用者在送審之前決定的改動 (自訂網域、Kotlin 的正式版、Phase 5 對共用模組與 iOS App 的改動)：同樣重出 build，凍結重新起算。
  - 沒有改到 iOS 建置輸入的改動：Android App (Phase 5 的第二個 PR)、文件、規格、測試、CI，以及 change 的封存。不進安裝檔，不必重出 build，凍結仍從最後一個 build 的 tag 起算。沒有這一項時，「四個後端相關的 change 都已歸檔」在凍結之後就無法成立。
- 發版腳本沿用 `01` 的規則與 `03-ios-backend-credentials` 的四項檢查，只多接受 `release/ios-3.0`：本機分支要和遠端相同，上傳前 build 號要大於所有 build tag，續期回退用的 build (`--renew=<tag>`) 仍可使用。改寫的兩條治理需求都帶上這些內容，封存時才不會蓋掉。`01` 的「`06` 合併後到 `07` 合併前不出 build」在本 change 時已經過去，改寫時不再保留。
- iOS 的出版分支 (使用者決定 (2026-12-22))：合併回 `main` 之後，iOS 3.0.x 的 build 只從 `release/ios-3.0` 出，不從 `main` 出。`main` 之後會先收進 Android 與下一個版本對 `shared/`、`apps/ios/` 的改動，從 `main` 出修正版會帶著沒在 TestFlight 驗過的內容。
  - 審核通過：在實際上架的 build 的提交標 `ios-v3.0.0`。
  - 退件但不必改程式 (中繼資料、說明)：使用者在 App Store Connect 修正後以同一個 build 重送。
  - 退件且要改程式：從 `release/ios-3.0` 切短命分支修正，經 PR 合併回 `release/ios-3.0`，build 號改為最大的 build tag 加 1，出 build、標 build tag、使用者實機確認後重送；`ios-v3.0.0` 標在最後通過的那個 build。
  - 上架後的 3.0.x 修正走同一條路。每次修正上架後，`release/ios-3.0` 以 PR 合併回 `main`。
  - 上傳腳本接受 `features/kmp-3.0.0` 與 `release/ios-3.0` 兩個分支；改腳本的提交要在最後一個 build 之前合併，`release/ios-3.0` 才會帶著它。
  - 合併回 `main` 之後才加進來的共用改動，等下一個排定的 iOS 版本才出貨，那個版本的 change 決定出版分支並修改腳本與治理規格。
- 分支銜接 (使用者決定 (2026-12-28))：Phase 5 在 feature branch 合併回 `main` 之前先併入，讓共用模組與 iOS App 的改動在送審前就經過 TestFlight 與完整代購的確認。
  - `kmp/phase-5-android` 先併入 feature branch 目前的提交，再依內容分成兩個 PR：
    - 第一個從 `kmp/phase-5-shared` 開，包含 `14`、`15` 對共用模組與 iOS App 的改動和 430 的 build 號。合併後就能出 430，不等第二個。
    - 第二個從 `kmp/phase-5-android` 開，加入 Android App、它的 CI 與文件，寫明要先合併第一個。兩個都在 feature branch 合併回 `main` 之前合併；第二個會拖延 iOS 送審時，由使用者決定要不要改以 `main` 為目標。
    - 430 改到寫入與開啟資料庫的程式，所以打包前依 5.5 的方式演練一次換回與再升級，安裝前依 5.6 檢查備份。之後的 build 又改到寫入、金額或開啟資料庫時，由使用者決定代購要重走哪些部分。
  - 為什麼依內容分，不依 change 分：`14`、`15` 是一起開發的，同一個檔案常同時有兩者的改動，依 change 拆開會多出沒有測試過的中間狀態；依內容分，iOS 的 build 只等和它有關的那一個。分法由主對話代選。
  - feature branch 合併回 `main` 之後，Android 的後續工作從 `main` 切出，PR 目標是 `main`。Android 的測試版也只從 `main` 出。
- 收尾時清掉已刪除的 feature branch：`ci.yml` 與 `backend-deploy.yml` 移除 `features/kmp-3.0.0`，使用者在 GitHub 的 `backend-production` 環境移除同名的分支限制。之後正式環境只接受 `main`。
- root `CLAUDE.md` 的「遷移期間功能開發只進 feature branch」硬規則在合併回 `main` 後移除；`.claude/rules/ios-data-layer.md` 的「遷移期間不新增 SwiftData 版本」保留 (SwiftData 仍是升級匯入的來源)。
- 決策來源：出版分支、`ios-v3.0.0` 的時點是使用者決定 (2026-12-22)；送審不作為 task 是使用者決定 (2027-01-01)；Phase 5 在送審前併入是使用者決定 (2026-12-28)；收尾順序、凍結與它接受的三種合併、退件流程、送審前逐項核對發放憑證的前提由主對話代選，依架構審查建議。未採用「合併前就標 `ios-v3.0.0`」：之後發現問題或退件時得移動 tag。

## Implementation Contract

- **停止寫回**：`WriteBackStoppedTests` 在建立、編輯、刪除一筆訂單後斷言 SwiftData 的 `write` 呼叫數為 0 且資料集 checksum 前後相同；`grep -rnE "LegacyWriteBack|WriteBackOperation|WriteBackPolicy|LedgerWriteCoordinator|LedgerExclusiveWork|(Order|Campaign|Lookup)(WriteBack|Service)\b|ReverseAlignment|FormulaReconciliation|LedgerLookupKind|LedgerManagedLookupKind|LedgerFeeItemCollision|LedgerOrderSourceCollision" apps/ios shared --include="*.swift" --include="*.kt"` 在 `apps/ios/BuyLedgerTests/Guards` 以外沒有結果 (守門測試的合成案例仍以 `OrderService` 之類的名稱示範違規寫法，不是殘留的程式)；Kotlin 測試涵蓋兩個並發寫入的序列化、呼叫端取消後照樣完成、資料庫關閉時立刻失敗，以及每個寫入函式成功後變更序號前進一次、沒有寫入時不前進；全新安裝的裝置在 `Commit` 進行中進背景，寫入仍完成 (`LedgerBackgroundTime` 的單元測試，不傳遷移的等待)。
- **退役標記**：啟動後狀態檔與 `MigrationMeta` 都有 `writeBackStoppedAt`、`legacyStoreRetiredAt`、`legacyDataThrough`，和切換在同一次寫入記下；標記早於 `switchedAt`、`landedAt` 或共用資料庫記錄的兩邊上次相同的時間時會重寫；`writeIntentSequence` 與 `secondaryAppliedSequence` 不相等、有未解決的不符，或序號檔不在時，`legacyDataThrough` 是最後一次確認相同的時間；狀態檔寫不進去時阻擋，重試後記下；`MigrationMeta` 寫入之前或序號檔清除之前終止，下次啟動以相同的時間補完；狀態檔被刪除後仍判斷為已退役 (以 `MigrationMeta` 重建)。
- **移開的順序**：在「狀態檔已改寫、尚未搬目錄」與「空資料庫已建立、標記尚未寫入」兩處中斷後重啟，都不會出現空的訂單清單，SwiftData 不被開啟，原目錄最後在 `BuyLedger-shared-retired-*` 內；狀態為 `shared` 而資料庫沒有完成標記時顯示失敗畫面；新安裝的裝置移開後直接以空白帳本開始，不出現復原畫面。
- **啟動判斷**：`BuyLedgerTests/Core/Migration/Launch/` 的測試涵蓋已切換、新安裝 (不建立 `BuyLedger.store` 與 `MigrationBackups/`、記錄 `legacyStoreAbsent`、`LegacyDataState.absent`)、沒有舊資料而共用資料庫有訂單 (由使用者選擇，選擇之前不改變任何檔案)、有 V19 store 檔 (匯入與切換在根畫面前完成、訂單與照片筆數相等、切換與退役同時記下)、有效的退役標記 (不匯入、照片目錄不被刪)、落地後過期的退役標記 (走切換程序)、狀態檔讀不出來 (確認前不改任何檔案；`MigrationMeta` 讀得到時已退役的裝置開啟共用資料庫而且不匯入)、連續三次中斷後的重試與移開、SwiftData 讀不出來時改用空白資料庫繼續；已切換的裝置啟動時沒有呼叫開啟 SwiftData 的函式；UI automation 在模擬器以全新安裝與以 UI 測試啟動參數載入 V19 store 兩種狀態實測各分頁 (截圖紀錄)。
- **退役裝置的復原**：以 UI 測試的失敗注入 (`-BLUITestDamageSharedDatabase`，只在檔案資料庫並且 `-BLUITestMigration switched` 時生效) 讓退役裝置的共用資料庫打不開，確認移開後出現復原畫面；「以空白帳本開始」後帳本為空、被移開的目錄與照片仍在；「從舊資料重新匯入」後資料截至退役日期且畫面寫明截止日期。
- **憑證**：`AICredentialResolverTest` 涵蓋自填優先 (沒有呼叫 `BackendAIService`)、清除後用發放的、讀取自填失敗時用發放的；`SharedSecureCredentialStorageTests` 涵蓋失敗類別的對應；`AISummaryStore` 的測試涵蓋自填金鑰無效與沒有權限時都只送一次摘要請求且已存的值不變、後端沒有回應時最多 5 秒就以自填金鑰送出請求；設定畫面 Store 的 Kotlin 測試涵蓋兩種狀態、儲存與清除的失敗狀態，且以假金鑰字串搜尋測試輸出沒有結果；`KeychainCredentialStoreTests` 涵蓋自填的存取、清除、可同步與 accessibility 屬性、帶 `kSecAttrSynchronizableAny` 的查詢、錯誤碼對應，以及儲存後 UserDefaults 與 App 容器的檔案搜尋不到金鑰值；清除自填的金鑰後，記憶體內發放的憑證不變。
- **自填金鑰畫面**：設定畫面 AI 區段兩種狀態與儲存失敗的 snapshot (淺色與深色)；在 UI 測試模式儲存一把測試金鑰後，AI 摘要請求帶的是自填金鑰 (以替身記錄的請求確認)，清除前顯示「會從所有同步 iCloud 鑰匙圈的裝置移除」的確認，清除後帶的是發放的憑證；執行前後 App 的 Keychain 項目相同。
- **正式主機名稱**：紀錄有使用者的答覆與日期；送審的 build 的 `Info.plist` 主機名稱等於決定的名稱，使用者在實機確認匯率與 AI 摘要。改用自訂網域時，預設網址的四條路由仍有回應 (不帶 token 為 401)。
- **送審前的後端條件**：五項條件的結果與日期都在紀錄；`.claude/rules/ios-integrations.md` 與 `apps/ios/README.md` 寫明自填優先、發放的憑證只放記憶體而自填的金鑰存在鑰匙圈，`apps/backend/README.md` 的暫停步驟寫明自填的使用者不受影響。
- **冷備份**：`ColdBackupRetentionTests` 以注入時間涵蓋停止寫回 29 天與 31 天 (`landing-`、`alignment-` 只在 31 天刪除)、從切換與停止寫回之中較晚的時間起算、剛好滿 30 天、裝置時間倒退時保留、沒有切換過而滿 40 天仍全部保留；`original-` 與移開目錄在任何天數都保留。
- **狀態頁**：snapshot (淺色與深色) 只含狀態、匯入、切換、退役、筆數、移開目錄與問題的區段；匯入沒有完成而需要處理時只列 SwiftData 目前的筆數；切換之後的筆數等於匯入當時的筆數；從空白開始的帳本沒有筆數區段；新安裝的設定頁沒有資料遷移入口。
- **收集的同意**：沒有保存選擇時，啟動檢查與解鎖之後先出現詢問頁，三個 SDK 都是關閉；同意後立即開始收集並進入主內容，不同意後不再詢問；寫不進偏好設定時不套用並再詢問；設定頁的開關立即生效，關閉時刪除裝置上還沒傳出的紀錄；從 2.x 升級而沒有同意時，App 一啟動就清掉 Crashlytics 保存的開關與傳送佇列；沒有同意時不記資料遷移的摘要。Kotlin 的 `AppSessionTelemetryConsentTest` 與設定 Store 的測試、iOS 的 `TelemetryServiceTests`、`FirebaseTelemetryClientTests` 與 `AppLaunchConfiguratorFirebaseTests`、`OnboardingUITests` 與 snapshot 涵蓋。
- **沒有螢幕鎖定**：App 鎖定開啟而系統回報不能驗證時，畫面維持鎖定並說明要先設定密碼；設定好之後回到 App 可以解鎖；阻擋畫面的動作使用同一份說明。
- **不還原並繼續**：確認後原本的訂單與照片留在 `BuyLedger-shared-retired-*`，空間不夠時說明需要多少而且檔案不變。
- **新增選項**：四種主檔寫入失敗時留在新增頁並保留輸入，成功後選取並回到表單；寫入途中返回時照常寫完：成功時只更新選項，失敗時由表單說明，之後選擇頁與表單仍可操作；寫完之前不能儲存、關閉或再新增。
- **文字與空狀態**：沒有商品的訂單依目前的語言顯示說明；英文的 1 用單數；沒有成本時不畫圓環。
- **裝置轉移**：依「裝置轉移以備份內容檢查驗證」。
- **發佈**：TestFlight 上的最後一個 3.0.0 build 使用者實機確認；合併回 `main` 的 PR 已開，上架條件都成立；上傳腳本在 `features/kmp-3.0.0` 與 `release/ios-3.0` 以外都拒絕打包。
- **範圍外**：刪除 SwiftData、Android、App 內匯出、後端與發放憑證的規則、自訂網域的後端改動、匯率的自填金鑰。

## Risks / Trade-offs

- [停止寫回後無法再裝回 2.x 取得最新資料] → Phase 6 進場條件 (列出的操作各做過一次、之後比對相同、沒有回退) 要排除的風險；不設天數，也不等真實的一輪代購，所以要時間久了才會出現，或只在沒有列出的操作發生的問題，可能在停止寫回之後才發現；TestFlight 期間可從 tag 重新上傳 `03-ios-backend-credentials` 的 build 再裝回 (仍寫回並對齊)，另有 Finder 備份。
- [狀態檔與共用資料庫同時遺失，退役標記跟著不見] → 兩處互為備援；兩者同時遺失時會走第 3 種情況而匯入凍結的舊資料，這是已知的殘留風險，記在 `apps/ios/README.md` 的遷移說明。狀態檔還在但讀不出來時不會自動匯入，要使用者確認。
- [移除寫回操作時把某個寫入函式改成 `unchanged`，畫面停在舊內容] → `09` 以 Java 反射列出寫入函式的測試留下，確認每個函式成功後變更序號前進一次。
- [停止寫回的 build 寫出 2.7.0 或前一個 3.0.0 build 讀不懂的狀態] → 出 build 前以凍結的 2.7.0 (build 425 以後的 tag) 與 `03-ios-backend-credentials` 的 build 在模擬器演練一次回退與再升級。從空白開始的帳本不能換回，見「Migration Plan」的回退。
- [SwiftData 每次開啟都讓 App 閃退時沒有出口] → 連續中斷的次數只涵蓋共用資料庫；讀不出來而會回報錯誤的有出口。只有還沒切換或正在重新匯入的裝置會開啟 SwiftData，發生時資料仍留在裝置上，需要 App 更新。
- [匯入連續失敗，或匯入後兩邊始終不同時只能重試] → 畫面說明資料仍保留在這台裝置上；可能要等 App 更新才能解決。
- [審查退件時本 change 可能已經封存] → 退件修正與標 tag 的規則在治理規格，不必重開本 change；`release/ios-3.0` 讓修正不受 `main` 影響，Android 在審查期間照常從 `main` 開發。
- [Phase 5 的共用改動讓已確認過的 429 又有新的內容] → 列出 iOS 上看得到的差異與影響的測試，合併前全部通過；430 走完一輪完整代購才送審。資料格式沒有改變，431 有問題時可以裝回 430。
- [新安裝的判斷誤把「store 檔暫時讀不到」當成沒有舊資料] → 只以檔案是否存在判斷 (不以開啟是否成功判斷)；檔案存在但開不了照舊走 `06` 的前提檢查與失敗畫面。
- [`original-` 冷備份與移開目錄持續佔用空間] → 單一使用者、資料量小；移除 SwiftData 的 change 一併處理。
- [上架後，能控制裝置的陌生人可以取出發放的憑證] → 使用者已知情並決定接受 (`01-backend-service`)；憑證最多 1 小時就失效，損失由正式工作區的花費上限封住，懷疑有人持續取得時暫停發放，不必出新版。
- [正式主機名稱上架後不能再換] → 送審之前由使用者決定。維持預設網址時，日後要搬帳戶、換 API 類型，或在前面加上 CloudFront 與 WAF，都要先讓使用者更新 App。
- [使用者選擇自訂網域時上架會延後] → 停止寫回的第一個 build 上傳後就問，後端的改動可以和本 change 的其他 task 同時進行。
- [花費上限到達時，沒有自填金鑰的使用者不能用 AI 摘要；後端停擺時，匯率與報價對所有人都不能用，沒有自填金鑰的使用者在憑證到期或重開 App 後也不能用 AI 摘要] → 通知先於上限發出，畫面顯示原因；自填金鑰的使用者 AI 摘要不受影響，匯率沒有自填的退路 (只列風險)。
- [自填金鑰經 iCloud 鑰匙圈離開這台裝置] → iCloud 鑰匙圈是端對端加密；使用者選擇以同步換取換機與多裝置不必重新輸入。
- [在一台裝置清除會清掉所有同步裝置上的金鑰] → 清除前的確認訊息寫明這一點。
- [不同意時 Performance 仍可能連線取得設定] → 介面與規格只保證紀錄不會離開裝置；實機檢查網路後由使用者決定維持或移除 Performance。
- [同意之前發生的當機沒有紀錄] → 取得同意之前不收集的必然結果；只影響第一次開啟。
- [模擬器無法實測跨裝置同步] → 單元測試確認項目的屬性與查詢；實際同步由使用者在自己的 iPhone 與 iPad 上確認 (選做)。

## Migration Plan

- 停止寫回的第一個 build 上傳後詢問使用者正式主機名稱，有答覆才送審。
- 使用者先在前一個 build 上手動比對並做 Finder 本機備份，再安裝本 change 的 build。
- 依「發佈、tag 與分支銜接」：最後一個 build 確認、上架條件核對後開合併回 `main` 的 PR，接著 archive。合併、切出 `release/ios-3.0` 與送審 App Store 不屬於本 change。
- 回退：TestFlight 期間先裝回 3.0.0 (430)，它使用同一個共用資料庫。430 也不能使用時，從 tag 重新上傳 `03-ios-backend-credentials` 的 build 再裝回，它會照「不能確定兩邊相同」把目前的帳本對齊回 SwiftData；App Store 發佈後無法降版，以 Finder 備份處理。本 change 不升共用資料庫的 schema。
- 從空白開始的帳本不能換回較早的 build：新安裝與在復原畫面選擇「以空白帳本開始」的裝置沒有 `importCompletedAt`，2.7.0 與較早的 3.0.0 build 只認這一個完成標記，會顯示資料無法開啟。在那裡選擇以舊資料繼續，會移開目前的帳本，有 SwiftData 時還會匯入較舊的資料。目前的帳本仍保留在移開的目錄；影響的只有 TestFlight，換回的步驟與這個限制寫在 `apps/ios/README.md`。
