本 change 從 `feat/remove-swiftdata` 進行，432 的改動合併進 `features/kmp-3.0.0` 之後，使用者在 2027-01-02 要求開工。使用者在手機確認 432 與 `15-android-feature-screens` 封存改成 9.1 合併之前的條件。完成後出 3.0.0 (433)。

**分工**：主對話實作，由未參與的審查者審查，等級 `xhigh` (會刪除使用者的檔案，也改資料庫版本)；另派 `fable-arch-reviewer` 審查架構，因為刪除模組、改共用模組的介面與啟動時的狀態歸屬。

**提交與 PR**：一個 PR，每個 task 至少一個提交，每個提交都能建置。合併、上傳 TestFlight 與安裝都要先取得使用者同意。

**平行組**：沒有。`[after:]` 後面的括號是理由。2 到 6 的 task 大致依序改同一批啟動、共用介面與測試支援檔案，同一時間也只能跑一組測試。7.1 與 7.2 改的檔案不重疊，由主對話依序進行。

**task 數超過 15 的理由**：資料庫升級、啟動準備、刪除舊檔案、移除舊程式要分別以測試證明；審查、合併、備份、安裝與確認各有使用者同意或手機上的關卡，不能合併成一項。

## 1. 開工前確認

- [x] 1.1 確認前提成立並更新規格差異：432 已合併，`features/kmp-3.0.0` 已併入本分支；本 change 每一條 MODIFIED 需求都以當時的 `openspec/specs/` 全文為底 (`15-android-feature-screens` 改到的以它的差異為底)，不會把 432 或 `15` 的改動寫回舊文字。驗證：逐條比對差異只剩本 change 的修改，`spectra validate remove-swiftdata` 通過
- [x] 1.2 [after: 1.1] (以 432 合併後的程式為準) 盤點舊程式裡要保留的保護，寫進 `decisions.md`：`BuyLedgerTests/Core/Migration/Launch`、`PersistenceContainerTests` 與 `MigrationOwnershipScanTests` 的每個測試標明「仍適用，由哪個新測試涵蓋」「行為改變」(只有 design 寫明的兩項：移開不計次、自動做完移開) 或「隨 SwiftData 移除」；舊程式會在 Application Support 建立的每個名稱都和刪除清單對照。驗證：沒有未標明的測試，清單沒有缺項，仍適用的都指到 2.1 至 4.4 的測試

## 2. 共用的開啟入口與升級失敗

- [x] 2.1 [after: 1.2] (先確定要保留的行為) 依「開啟帳本的入口與處置對照放在共用模組」，`:data` 提供開啟並檢查、建立、移開、訂單筆數與照片檔是否都在的入口，以及原因與處置的對照；Android 改用它，行為不變；`:bridge` 讓 Swift 取得它，生命週期操作的守門規則、Android 的原始碼掃描、`:presentation` 的引用限制、`shared/CLAUDE.md` 與 Swift API 清單同步更新。驗證：`:data` 測試涵蓋每個結果，包含沒有帳本目錄時的移開；Android 啟動測試全部通過；`checkModuleLayers` 通過；每一條守門規則以刻意違規的案例確認會失敗；Swift 的橋接測試分得出遺失、毀損與打不開
- [x] 2.2 [after: 2.1] (原因定義在同一個入口) 依「升級失敗與檔案毀損分開回報」，舊版本的檔案先檢查再升級，升級沒有完成時回報 `NOT_UPGRADED` 並維持原本的版本與內容；目標版本與 schema 可以由測試傳入；Android 的畫面說明更新沒有完成、檔案都還在，不說帳本有問題，只提供再試一次；這一項與 2.3 的中英文文字先加進 iOS 的 String Catalog，Android 使用同名的資源，`CrossPlatformTextTest` 才會比對 (「One handle owns the database connection and can be closed and reopened」「A corrupted ledger database is never deleted automatically」)。驗證：以注入的 schema 在兩個平台測試升級成功、中途失敗與升級前已經毀損，先確認測試失敗再通過；Android 單元測試與截圖比對通過
- [x] 2.3 [after: 2.2] (改同一組原因與畫面) 依「連續三次中斷的保護兩個平台都有」，原因、處置與上限放進共用入口，Android 在開啟帳本之前計數，第四次啟動顯示原因，先列出再試一次，再列出確認後移開；`AppDirectories`、它的測試與 `apps/android/README.md` 的檔案表加上計數檔，寫明不備份 (「A corrupted ledger database is never deleted automatically」)。驗證：Android 單元測試涵蓋該需求裡和中斷有關的每個情況，另外確認：開啟與清理照片的那一刻計數已經寫入而且還沒歸零、再試一次途中又中斷時下次仍擋、開啟失敗也歸零、沒有資料庫檔案時不寫計數、因中斷而移開的紀錄讀得回來；截圖比對與文字目錄測試通過
- [x] 2.4 [after: 2.3] (改同一個啟動準備與畫面) 依「啟動時的行為兩個平台一致」與「有舊檔案而沒有帳本時，不當成第一次安裝」，Android 記下曾經開啟過帳本，之後帳本不見時顯示遺失，確認後才從空白帳本開始；文字先加進 iOS 的 String Catalog，Android 使用同名的資源；帳本遺失時不記移開的目標；確認之後沒有建立完成時直接接著建立；帳本遺失時備份代理中止備份；`AppDirectories`、它的測試與 `apps/android/README.md` 加上這個紀錄 (「A corrupted ledger database is never deleted automatically」「The database file in a backup is complete」)。驗證：Android 單元測試涵蓋第一次安裝、建立途中中斷、帳本不見後啟動兩次、確認後新增訂單再啟動、移開或確認後只留下 0 位元組的資料庫時再試一次與重新啟動都直接得到空白帳本，紀錄寫不進去時照常使用、確認記不下來時不移開也不建立、取消移開之後帳本不見時仍顯示遺失，以及記下目標後還沒記下確認就中斷時重新啟動直接得到空白帳本；備份代理在帳本遺失時中止、從未開啟過時不中止；截圖比對通過

## 3. iOS 啟動準備

- [x] 3.1 [after: 2.4] (需要完整的開啟結果與原因) 依「iOS 啟動準備改成小型的 Swift 實作」與「有舊檔案而沒有帳本時，不當成第一次安裝」，新增 `Core/Launch/` 的啟動準備：檢查並清理照片後才回報可以使用；帳本遺失時擋住，不建立也不刪除任何檔案 (「The iOS launch opens, upgrades and checks the ledger before the normal interface」)。驗證：單元測試涵蓋該需求除了實際升級以外的每個情況，實際升級由 5.2 驗證；原始碼掃描確認開啟入口只出現在允許的位置
- [x] 3.2 [after: 3.1] (接在同一個型別) 依「帳本打不開時的移開改用新的目錄與紀錄檔」「連續三次中斷的保護兩個平台都有」與「iOS 啟動紀錄讀不懂與備份時的處理」，完成三次中斷的保護、確認後移開、中斷後接著做與取消移開，移開沒有完成時的說明和 Android 相同並由螢幕閱讀器讀出，以及沒有帳本目錄時從空白帳本開始；紀錄不含個人內容 (「A ledger is moved aside only after confirmation and is kept」「A ledger that cannot be used is recorded without personal content」)。驗證：單元測試逐列涵蓋 design 的處置表，模擬每一步中斷與紀錄寫不進去，包含確認後只留下空的資料庫檔案、確認記不下來、取消移開之後帳本不見，以及次數是三而且有還沒做完的移開，照片與資料庫檔的雜湊不變
- [x] 3.3 [after: 3.2] (使用同一份啟動紀錄) 依「依固定清單刪除舊檔案」，帳本確認可用，而且之前已經有另一次啟動確認過時，在背景刪除清單上的檔案；舊檔案可能是唯一的資料時標記保留 (「Files of the removed SwiftData store are deleted after the ledger is confirmed usable」)。驗證：在暫存目錄測試該需求的每個情況 (包含標記寫不進去)、清除移開的紀錄後標記仍在、紀錄讀不懂後啟動三次都不刪、清單每一項都刪除、清單以外與名稱相近的檔案不刪

## 4. 移除 SwiftData 與資料遷移頁

- [x] 4.1 [after: 2.1] (使用新的開啟入口) iOS 單元測試不再依賴匯入程式：`:debug-support` 提供建立空帳本與讀回內容的入口，`SharedTestLedger`、`SharedOrderTestAccess`、`SharedLookupTestAccess`、`SharedCampaignTestAccess` 與直接讀原始帳本的三個測試改用它，仍呼叫 `makeLegacyImportSession()` 的 `CurrencyMetadataServiceSaveFailureTests`、`CurrencyCatalogCasesParity` 與 `SharedBridgeTests` 也一起改。驗證：除了匯入程式自己的測試，iOS 測試不再引用 `BuyLedgerSharedMigration`、`Shared…Reader` 與 SwiftData 的紀錄型別，iOS 單元測試通過且數量不變
- [x] 4.2 [after: 3.3, 4.1] (新的啟動準備完成後才能換掉舊的) App 改用新的啟動準備，阻擋畫面呈現新的原因，全部文字改用和 Android 同名的資源；依「UI 測試改用空的種子組合代表第一次安裝」，UI 測試模式的 App 端一起改用新的啟動準備與共用種子，移除 `-BLUITestMigration` 與 Swift 種子 (「A ledger that cannot be used blocks the normal interface」「Total data-layer failure is surfaced at launch rather than silently absorbed」「UI test mode activation」「Load failure injection」)。驗證：App 組裝、UI 測試模式與 Store 的測試通過；`RootNavigationLaunchUITests` 在 iPhone 模擬器通過；`CrossPlatformTextTest` 比對到阻擋畫面的每一則文字；守著單一組裝入口的掃描改名保留
- [x] 4.3 [after: 4.2] (舊的啟動還在時不能刪除它的畫面與介面) 依「移除資料遷移頁與遷移用的阻擋畫面」與「一併移除只為 SwiftData 存在的介面」，兩個平台同時移除資料遷移頁、`LegacyDataState`、`RelaunchRequired` 與相關的導覽、文字、識別碼、快照、`navigation-cases.json` 案例與 UI 測試；共用的啟動 Store 可以使用之後忽略之後的結果，`AppSessionLaunchTest` 裡資料變成不可用的測試跟著改 (「The platform coordinators own navigation and launch presentation」「Resident shared stores exist only while the ledger is ready」「One setting controls both locking and authentication」「Both platforms start the shared modules from one module list」「Android keeps the ledger in app-private storage」)。驗證：`:presentation` 測試、兩個平台的單元測試與文字目錄測試通過；檢查阻擋畫面快照在中英文、深淺色與大字級下的內容
- [x] 4.4 [after: 4.3] (資料遷移頁使用這些型別) 依「在 3.0.0 一併移除 SwiftData，不留匯入路徑」，先搬走仍在使用的型別，再刪除 iOS 的 `Core/Persistence`、`Core/Migration`、`App/Migration`、讀取與比對程式、遷移摘要紀錄與對應的測試；守門測試同步更新，出現 `import SwiftData` 就失敗，`ci.yml` 不再提到已刪除的測試 (「Persistence storage failures use a shared typed error」「Domain persistence errors preserve semantic failures」「Persistence boundaries use complete typed throws contracts」「Order collection reads exclude photo bytes」「Features reach storage and the network only through services」「A feature-owned service is used only by its feature」「Swift code receives its dependencies through initializers」)。驗證：iOS 建置與單元測試通過，守門測試以刻意違規的案例確認會失敗，1.2 標為仍適用的掃描都還在
- [x] 4.5 [after: 4.4] (Swift 端不再呼叫才能刪除) 刪除 `:migration` 模組、`:bridge` 為它提供的入口，以及給 Swift 讀原始帳本的入口；模組層級與可使用生命週期操作的名單同步更新 (「Shared Kotlin code is a standalone Gradle build under shared」「Swift reaches the dependency container only through non-generic entry functions」「Long-lived shared work ends through an explicit call」)。驗證：`./gradlew :bridge:allTests`、建置設定的測試、iOS 單元測試與 Android 建置通過，Swift API 清單沒有遷移用的型別

## 5. 帳本資料庫第 2 版

- [ ] 5.1 [after: 4.5] (`:migration` 使用 checksum 與遷移狀態) 依「種子以帳本有沒有內容判斷是否寫過」與「移除資料集 checksum，保留寫入種子用的資料型別」，`LedgerSeeder` 不再讀寫遷移狀態；checksum 的計算、固定資料與 parity 主題刪除，`repository-scenarios` 需要的序列化與欄位對照搬到測試來源集，`LedgerSeederTest` 改成不靠 checksum 比對內容。驗證：`:debug-support` 測試涵蓋第一次寫入、重新啟動保留修改與空的組合；`repository-scenarios` 的案例檔沒有改變而且全部通過；`./gradlew :data:allTests :debug-support:allTests` 通過
- [ ] 5.2 [after: 5.1] (種子還在使用時不能刪除資料表) 依「帳本資料庫升到第 2 版，移除兩張遷移用的表」，新增 `1.sqm` 與 `2.db`，刪除遷移狀態的讀寫程式，`1.db` 不變 (「Schema version 2 removes the migration tables and keeps the ledger」)。驗證：以含訂單、主檔、開團、提醒、照片與幣別快取的第 1 版資料庫升級，逐表比對內容相同；iOS 啟動準備與 Android 啟動都以第 1 版檔案測試升級成功與毀損頁不升級；`./gradlew :data:check` 通過，並確認 `AUTOINCREMENT` 留下的 `sqlite_sequence` 不影響快照比對；`1.db` 的雜湊沒有改變
- [ ] 5.3 [after: 5.2] (要對應最後的資料表與寫入入口) 確認共用帳本的其他需求仍成立，並為讀不懂的列舉值補上回報失敗的測試：「The shared database represents every ledger record without loss」「Orders reference reference data by name」「Order photos are stored once per content hash」「Every change of the ledger content advances one change sequence」「Every ledger write passes through one ledger writer」「Writes declare create or update intent, and create never overwrites」「Concurrent writes to the same entity are serialized through one database」「Every order carries a payment receipt status」「Repository writes match the Swift services」。驗證：每一條需求都指得出現有或新增的測試，`:data` 測試通過

## 6. UI 測試

- [ ] 6.1 [after: 5.2] (要操作最後的畫面與資料庫) UI 測試與 `LaunchOptions` 移除遷移參數，第一次安裝與帳本毀損的測試走新的路徑 (「Deterministic data seeding by profile」「Test isolation between launches」「UI test launches isolate the files of the ledger」「UI test seeds are written to the shared database」)。驗證：`LaunchRecoveryUITests`、`TelemetryConsentUITests` 與 `AppLockLoadFailureUITests` 在 iPhone 模擬器通過，而且確認真的有執行；帳本毀損後移開，再重新啟動仍是空的帳本

## 7. 規則與文件

- [ ] 7.1 [after: 6.1] (文件要描述最後的做法) 規則與文件只描述現在的做法：刪除 `.claude/rules/ios-data-migration.md` 與 `swiftdata-schema-migration` skill，其中仍適用的規則 (不自動清空或移開、先記錄再動檔案、只經一個入口開啟並計次、每個原因都有出口) 搬到涵蓋 `Core/Launch/**` 的規則檔；改寫 iOS、Android、`shared/`、根目錄的 `CLAUDE.md` 與 `README.md`、`.claude/rules/` 其他檔案與 `openspec/config.yaml`，保留 `ios-data-layer.md` 的「跨檔不變式」。驗證：依 design 的驗收做兩次搜尋，留下的每一項都有理由
  - 改寫時以 TestFlight 只剩 3.0.0 (430)、(431)、(432) 為準 (使用者 2027-01-02 的說明，由另一個對話轉達)：2.7.0、427、428 已經不在，`apps/ios/README.md` 的「回退用的 build」表還沒有列 432，也還寫著「已設為過期」。以 2.7.0 是回退目標為前提的規則與步驟都要核對，包含根 `README.md` 與 `shared/CLAUDE.md`。
  - 文件與現行規格不再把 2.7.0 或 428 寫成可以換回或重新上傳的版本 (使用者 2027-01-02 看過 PR #107 的意見，由另一個對話轉達)：根 `README.md`、`apps/ios/README.md`、`ios-data-migration.md`、`shared/CLAUDE.md`，以及 `openspec/specs/` 的 `kmp-migration-governance`、`legacy-store-import`、`primary-store-switch`、`schema-migration-plan`；封存的紀錄不改。只涉及文件，不改變程式行為與本 change 的範圍。
  - 「回退用的 build」一節或「內建 Key 的舊版 App」改名、刪除時，`apps/backend/README.md` 與 `docs/SECURITY.md` 的引用一起改 (PR #107 已改這兩個檔案，先併入 feature branch 再改)。
- [ ] 7.2 [after: 6.1] (工具要等使用者都移除) 刪除 `legacy-store-audit.sh` 與它的測試，備份檢查的步驟改成只核對共用資料庫與照片 (「A device backup precedes every build that changes the data flow」「Every rollback target build stays installable」)。驗證：照著步驟以一份模擬器的帳本做一次，能回報訂單數與缺少的照片數

## 8. 驗收與審查

- [ ] 8.1 [after: 5.3, 7.1, 7.2] (改動全部完成) 從 432 升級的實測：在模擬器以 432 建立有訂單、照片與主檔的帳本，放入清單上的全部舊檔案，再安裝本分支的版本：第一次啟動帳本內容相同而且舊檔案都在，第二次啟動舊檔案都不見；帳本毀損、只有舊檔案、移開後新增訂單三種情況也各做一次；Android 模擬器以第 1 版的帳本升級一次，並直接寫入計數檔模擬連續三次中斷，確認畫面、再試一次與下一次啟動，另外移除帳本目錄確認顯示遺失；最後逐列比對 design 的處置表，兩個平台的說明與可以做的事相同。驗證：記錄每種情況升級前後的筆數、檔案清單與畫面
- [ ] 8.2 [after: 8.1] (實測通過才跑完整測試) 完整測試通過一次：`cd shared && ./gradlew check`、iOS 單元測試、Android 單元測試與 lint。驗證：全部成功，測試數量寫進 `decisions.md`
- [ ] 8.3 [after: 8.2] (審查已提交的版本) 獨立審查完整差異並修正必修項目：依「用一個 change 與一個 PR，提交分成可以單獨審查的步驟」分段審查，另做架構審查。驗證：審查者、每項發現與取捨寫進 `decisions.md`，複查沒有必修項目

## 9. 發版與手機確認

- [ ] 9.1 [after: 8.3] (審查通過才開 PR) 合併之前確認使用者已在手機確認 432，`15-android-feature-screens` 也已封存，並再核對一次本 change 的規格差異以封存後的全文為底；開 PR 到 `features/kmp-3.0.0`，版號改為 433，等最新提交的 CI 全部通過後請使用者決定是否合併。驗證：PR 已合併，合併前的提交 CI 全部成功
- [ ] 9.2 [after: 9.1] (備份要包含最近的紀錄；TestFlight 可能自動更新，所以排在上傳之前) 使用者確認手機上這個 App 的 TestFlight 自動更新已關閉，做 Finder 備份並封存 (之後的備份才不會取代它)，並在「更多 > 設定 > 資料遷移」確認沒有移開的帳本 (沒有移開過時不會顯示這一欄)；核對備份裡的共用資料庫能唯讀開啟、訂單數不是 0、照片都在。驗證：結果寫進 `decisions.md`，不記錄路徑、裝置識別碼與帳本內容；有移開的帳本或備份缺少照片時停下來由使用者決定
- [ ] 9.3 [after: 9.2] (沒有備份不上傳) 使用者同意後，從合併後的提交建立 3.0.0 (433) 並上傳 TestFlight。驗證：build 處理完成，標籤 `ios-v3.0.0-b433` 在該提交
- [ ] 9.4 [after: 9.3] (安裝要用這個 build；和備份不是同一天時先重做 9.2) 使用者在手機安裝 433，第一次啟動時確認訂單數、幾筆有照片的訂單、主檔與開團和安裝前相同，設定裡沒有「資料遷移」，新增、修改、刪除一筆測試訂單正常；確認之後才關閉並重新開啟，再看一次訂單與照片；之後再做一次 Finder 備份。驗證：使用者回覆確認，第二份備份裡沒有清單上的任何檔案；還有檔案時查明原因，不在手機上手動刪除

## 10. 收尾

- [ ] 10.1 [after: 9.4] (手機確認後規格才算定案) 依「舊規格中仍有效的兩項規則搬到新的位置」封存：五份整份移除的規格不再存在，`persistence-failure-recovery`、`persistence-error-contract`、`shared-ledger-database`、`kmp-migration-governance`、`android-backup-and-transfer` 與 `ui-test-launch-harness` 的 Purpose 改成現在的內容，封存的 PR 合併。驗證：`spectra validate --specs` 通過，現行規格沒有指向已移除規格的連結
