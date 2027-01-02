## Summary

Phase 6：停止 SwiftData 寫回並把舊 store 標記為退役 (之後不會被自動匯入)，3.0.0 只寫共用資料庫；啟動判斷分成已切換、新安裝、待匯入、已退役四種情況，已退役的裝置在共用資料庫被移開後由使用者選擇「以空白帳本開始」或「從舊資料重新匯入」；冷備份依種類保留；資料遷移狀態頁只留匯入、切換與舊資料停用的紀錄；讓使用者在「更多」分頁的「設定」畫面自填 AI 摘要金鑰 (iOS 存在 iCloud 鑰匙圈)，有自填時優先於 BuyLedger 後端發放的憑證；以 Finder 備份的內容檢查驗證資料隨裝置轉移 (使用者決定)；第一次開啟時先取得同意才收集使用紀錄，設定頁可以更改 (使用者決定)；訂單表單新增選項等四項改成和 Android 相同 (使用者決定)。送審之前，詢問使用者正式環境要不要改用自訂網域 (使用者決定)。最後核對上架條件並開 `features/kmp-3.0.0` 合併回 `main` 的 PR；合併與送審 App Store 由使用者進行，不屬於本 change 的 task (使用者決定)。之後 3.0.x 的 iOS build 只從 `release/ios-3.0` 出 (使用者決定)。

## Motivation

反向寫回存在的唯一理由是讓 TestFlight 能裝回 2.x；Phase 6 的進場條件 (使用者在 `12` 或之後的 `03-ios-backend-credentials` 的 build 上把列出的操作各做過一次，之後比對相同而且沒有回退，後者也經使用者實機確認) 成立時，這條退路已不再需要，繼續寫回只增加寫入成本與不符的來源。

停止寫回後 SwiftData 凍結在停止當天。架構審查 (2026-12-22) 指出原本的啟動判斷只看共用資料庫內的切換紀錄與 store 檔是否存在：共用資料庫被移開重建時，App 會把凍結的舊資料自動匯入，使用者以為是空白資料庫，拿到的卻是停止寫回當天的帳本。所以停止寫回時要留下「舊 store 已退役」的標記，之後只在使用者明確選擇時才重新匯入。

3.0.0 是 BuyLedger 第一次上架 App Store (2.x 只發佈到 TestFlight，使用者只有開發者本人)，App Store 的使用者都是新安裝、沒有 SwiftData 資料，啟動流程要改成「沒有舊 store 就不碰 SwiftData」。開發者本人的裝置在 `08` 已切換；匯入與切換的路徑留給還有未切換舊資料的裝置，SwiftData 的程式碼依 `schema-migration-plan` 在 3.0.0 之後另開 change 移除。

上架後，拿到 App 的人不再只有開發者。使用者在 2026-12-22 決定維持內建金鑰並可自填 AI 摘要金鑰，2026-12-24 改為由 BuyLedger 後端提供金鑰 (`01-backend-service`「API Key 改由後端提供 (使用者決定)」)，自填的部分保留。`03-ios-backend-credentials` 完成後，安裝檔已不含任何供應商的金鑰，匯率只向後端查，AI 摘要使用後端發放的短效憑證，只放在記憶體 (使用者決定 (2026-12-26)，`03-ios-backend-credentials`)。本 change 加上自填金鑰的保存與畫面，金鑰不進共用 Store 的狀態，並把「發放憑證給 App」的前提列為送審條件。後端的主機名稱寫在 App 裡，上架後就不能再換，所以正式主機名稱也在送審之前由使用者決定。

收集使用紀錄在 2.x 是強制開啟，因為 App 只裝在開發者自己的裝置。上架後 App Store 審查規範要求收集前取得同意並提供撤回的方式，使用者決定兩個平台都先詢問。

資料安全條件：停止寫回前，最後一次比對兩邊相同並由使用者做 Finder 本機備份；SwiftData 檔案不刪除；共用資料庫被移開時連同照片保留。回退方式：TestFlight 期間可裝回前一個 3.0.0 build，需要寫回 SwiftData 時再從 tag 重新上傳仍有寫回的 build；App Store 發佈後無法降版，以使用者的 Finder 備份作為最後的退路；冷備份是更早的快照，只用於調查。

## Proposed Solution

- 停止寫回：iOS 不再接上寫回掛勾；移除 Swift 的寫入協調者、掛勾、三個 `…WriteBack` 與只剩寫回在用的訂單、開團與主檔 SwiftData Service，序號檔不再記寫回的進度，以及 Kotlin 寫入器的寫回與排他區段、repository 內建立寫回操作的程式碼，只保留提交佇列；刪除每天的比對、對齊、影子期統計與公式對照；SwiftData 只留匯入與切換比對需要的唯讀讀取，而且需要匯入時才開啟。
- 退役標記：停止寫回、退役的時間與舊資料的截止日期寫進遷移狀態檔與共用資料庫的 `MigrationMeta` (新鍵，不升 schema)。這個 build 完成切換時，切換與退役在同一次原子寫入記下；之前的 build 已經切換的裝置在啟動時補寫；標記早於最近一次切換、落地或兩邊上次相同的時間時重寫。
- 啟動判斷 (`AppLaunchPreparer` 的 iOS 實作)：已切換照常開啟；新安裝記錄沒有舊資料、不碰 SwiftData；有未退役的舊 store 走 `08` 的切換程序；已退役且共用資料庫不是主要來源時顯示復原畫面，不自動匯入。沒有舊 store 而共用資料庫有訂單時，由使用者選擇還原或移開，不清除。切換中止時沿用 `09` 的阻擋畫面與重試；兩個原本只有重試的情況各有出口：狀態檔讀不出來時先由使用者確認，再以共用資料庫的遷移紀錄重建，不以凍結的舊資料取代目前的帳本；共用資料庫每次開啟都讓 App 終止而 SwiftData 沒有訂單時，可以移開保留。結果以平台中立的 `LegacyDataState` 交給 Kotlin。
- 失敗與復原：共用資料庫不在、打不開或沒有完成標記時顯示失敗畫面；使用者確認後先改寫狀態檔，再連同照片移開，兩步之間中斷也不會把空資料庫當成主要來源。退役裝置接著進入復原畫面 (App 鎖解鎖之後)，選擇以空白帳本開始或從舊資料重新匯入 (畫面寫明資料截止日期)；沒有舊資料的新安裝直接以空白帳本開始。
- 冷備份：匯入前的原始備份保留到移除 SwiftData；落地與對齊備份在停止寫回 30 天後刪除；移開的共用資料庫目錄不自動刪除。
- 資料遷移狀態頁：只顯示資料能不能正常使用、匯入、切換、退役、匯入當時的筆數，以及移開的共用資料庫的數量與時間；入口依 `LegacyDataState`。
- 金鑰的來源：匯率只向後端查；AI 摘要沒有自填金鑰時使用後端發放的憑證，取得與換新的規則沿用 `03-ios-backend-credentials`。送審前由使用者逐項核對發放憑證的前提仍然成立 (`backend-deployment`「The backend issues credentials only while the workspace of the AI provider is limited」的三個條件)。
- 正式主機名稱：停止寫回的第一個 build 上傳後，詢問使用者要維持 API Gateway 的預設網址或改用自訂網域，有答覆才送審；選擇改用時，後端的改動另開 change。
- 自填 AI 摘要金鑰：新增保存自填金鑰的介面 `SecureCredentialStorage` 與 Keychain 實作 (後端發放的憑證只在記憶體，不使用它)，經 iCloud 鑰匙圈同步，以供應商的 `id` 為鍵；`03-ios-backend-credentials` 的憑證來源加上「自填」，種類是 `api_key`；`AICredentialResolver` 改為自填優先，有自填時不向後端取憑證，被供應商拒絕時也不改用發放的憑證；設定畫面的 Store 只看到「自己的／BuyLedger 提供」與失敗狀態，輸入中的金鑰留在 SwiftUI，儲存時以遮蔽型別送一次意圖。
- 收集的同意：啟動檢查與解鎖之後、主內容之前顯示詢問頁；選擇存在共用的偏好設定，兩個平台用同一個 `AppSession` 狀態；iOS 的三個收集開關預設關閉，每次啟動依選擇套用；設定頁有同一個開關。
- App 鎖定而裝置沒有螢幕鎖定：維持鎖定，說明要先設定密碼。
- 「不還原並繼續」：再確認一次後移開保留，不再清空。
- 和 Android 一致：訂單表單新增選項改成推入一頁，失敗時保留輸入，成功後選取並回到表單；沒有商品的訂單依語言顯示說明；英文的 1 用單數；沒有成本時不畫圓環。
- 發佈與分支：停止寫回的第一個 build 標 build tag 後 feature branch 凍結，只收那個 build 的修正、使用者送審前決定的改動 (包含 Phase 5 對共用模組與 iOS App 的改動)，以及沒有改到 iOS 建置輸入的改動 (Android App、文件、規格、測試、CI 與 change 的封存)；實機確認與上架條件核對後合併回 `main`，並從 build tag 切出 `release/ios-3.0` 供退件修正與 3.0.x 使用；上傳腳本改為接受這兩個分支；上架條件核對後就 archive，不等合併與審核；審核通過才標 `ios-v3.0.0`。

## Non-Goals (optional)

寫在 design.md 的 Goals / Non-Goals。

## Alternatives Considered (optional)

- **3.0.0 一併移除 SwiftData 與匯入路徑**：保留匯入路徑的成本低 (程式碼凍結、已有測試)，能涵蓋「從切換前的備份還原到新裝置」的情況。移除留待 3.0.0 穩定後另開 change。
- **新安裝也走匯入 (匯入空的 SwiftData store)**：結果正確，但每位 App Store 使用者都會多建一個用不到的 SwiftData store 與冷備份。
- **退役裝置重建時自動匯入凍結資料**：使用者會在不知情下拿到停止寫回當天的帳本；改由使用者在知道截止日期的情況下選擇。
- **切換與退役分兩次寫入**：會多出「已切換但還沒退役」的中斷點，這時共用資料庫被移開就會自動匯入過期的資料；改為同一次原子寫入。
- **停止寫回時刪除 SwiftData store**：退役裝置就沒有重新匯入的選項；檔案保留到移除 SwiftData 的 change。
- **自填金鑰經 `:presentation` 的分層來源**：金鑰會繞經共用 Store；改為放在 `:capabilities`，Store 只知道目前用哪一種。
- **自填金鑰被拒絕時改用 BuyLedger 提供的金鑰**：使用者不會發現自己的金鑰已失效，費用也會在不知情下改由開發者負擔；改為顯示原因，由使用者更換或清除。
- **沿用同一個 Keychain 保存後端發放的憑證**：憑證最多 1 小時就失效，存下來只多一個可以讀到它的地方；發放的憑證只放記憶體 (`03-ios-backend-credentials`，使用者決定)。
- **合併回 `main` 後直接從 `main` 出 iOS 修正版**：`main` 之後會收進 Android 與下一個版本的共用改動，沒在 TestFlight 驗過；使用者選擇另開 `release/ios-3.0`。
- **iOS 送審並合併回 `main` 之後才併入 Android**：共用模組裡的修正會晚一個版本才到 iOS，而且到時要再確認一次；使用者選擇送審前先併入，重出 430 再確認 (2026-12-28)。
- **上架後維持強制收集**：App Store 審查規範 5.1.1 要求先取得同意，而且使用者決定先詢問。
- **沒有螢幕鎖定時自動關閉 App 鎖定**：拿到裝置的人關掉密碼就能打開帳本。
- **冷備份在切換 30 天後整個刪除**：與使用者決定「匯入前的原始冷備份另外保留」不一致。

## Impact

- Affected specs: `primary-store-switch`、`shadow-dual-write`、`migration-diagnostics`、`legacy-store-import`、`telemetry-transparency`、`kmp-migration-governance`、`api-key-handling`、`ai-order-summary`、`backend-deployment`、`ui-test-launch-harness`、`persistence-failure-recovery`、`schema-migration-plan`、`design-system-color-contrast`、`color-system-foundation`、`app-lock`、`shared-ledger-database`、`kmp-shared-module`、`app-layer-boundaries`、`order-photo-attachments`、`order-write-integrity`、`campaign-write-ordering`、`persistence-error-contract`、`swift-export-interop`、`test-guard-effectiveness`、`app-settings`、`option-picker`、`sheet-nested-presentation`、`order-reconciliation-status`、`order-row-summary`、`app-localization`、`content-truthfulness`、`sheet-dismissal-safeguard`、`campaign-calendar-reminder`、`shared-presentation-store`、`ledger-dataset-checksum`
- Affected code:
  - Modified: `shared/data/` (寫入器與 repository 移除寫回)、`shared/bridge/` (iOS 組裝移除寫回，`IosPlatformBindings` 加上自填金鑰的保存位置)、`shared/migration/` (退役標記的鍵)、`shared/capabilities/` (`SecureCredentialStorage`、憑證來源的新列舉值與 `AICredentialResolver` 的自填優先)、`shared/presentation/` (`AppSessionStore` 的復原階段、`LookupManagementKind`、設定畫面的 Store)、`apps/ios/BuyLedger/Core/Storage/` (新增 `KeychainCredentialStore`)、`apps/ios/BuyLedger/Core/Platform/` (新增 `SharedSecureCredentialStorage`)、UI 測試模式的替身與啟動參數、`apps/ios/BuyLedger/Core/Migration/` (`AppLaunchPreparer`、退役標記、冷備份保留)、`apps/ios/BuyLedger/Features/Settings/` (狀態頁、入口、AI 區段的金鑰列與輸入 sheet)、啟動畫面 (`12` 的 `AppCoordinator`)、`apps/ios/BuyLedger/Core/Telemetry/` 與 `Info.plist` (依同意開關收集)、`apps/ios/BuyLedger/Features/App/Presentation/` (App 鎖定的說明)、訂單表單的新增選項與分析頁的成本結構、`apps/ios/BuyLedger/Resources/Localizable.xcstrings`、`apps/ios/BuyLedger.xcodeproj/project.xcproj` (build 號)、`apps/ios/scripts/upload-testflight.sh` 與它的測試 `upload-testflight-tests.sh` (接受 `release/ios-3.0`)、`.github/workflows/ci.yml` 與 `.github/workflows/backend-deploy.yml` (收尾時移除 `features/kmp-3.0.0`)、`README.md`、`CLAUDE.md`、`apps/ios/README.md`、`apps/ios/CLAUDE.md`、`.claude/rules/ios-data-layer.md`、`.claude/rules/ios-integrations.md`、`shared/CLAUDE.md`
  - New: `apps/ios/BuyLedger/Core/Migration/Launch/` 的啟動判斷與復原、`apps/ios/BuyLedger/Features/App/Presentation/Onboarding/` 的詢問頁、`apps/ios/BuyLedger/Core/Platform/SharedTelemetryCollector.swift`、`shared/capabilities/` 的 `TelemetryCollector`、訂單表單的 `OrderEditAddOptionView`、`apps/ios/BuyLedgerUITests/` 的 `OnboardingUITests`、`apps/ios/BuyLedger/Core/Migration/Backup/ColdBackupRetention.swift`、`apps/ios/BuyLedgerTests/Core/Migration/Backup/ColdBackupRetentionTests.swift`、`apps/ios/BuyLedgerTests/Core/Migration/Launch/` 依情況分開的測試 (含 `WriteBackStoppedTests`)、`apps/ios/BuyLedgerUITests/` 的 `LaunchRecoveryUITests`
  - Extended: `MigrationLaunchPreparerTests` (`12` 建立)、`shared/capabilities/src/commonTest/` 的 `AICredentialResolverTest` (`10` 建立、`03-ios-backend-credentials` 擴充)；`KeychainCredentialStoreTests` 由本 change 新增
  - Removed: `apps/ios/BuyLedger/Core/Migration/` 的比對排程、對齊、寫入協調者、掛勾與公式對照，`Features/{Orders,Campaigns,Lookups}/Data/` 的 `…WriteBack` 與寫入用的 SwiftData Service，及其測試 (接手的測試見 `test-mapping.md`)
