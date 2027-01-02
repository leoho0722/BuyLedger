## Context

3.0.0 (431) 起，iOS 的帳本讀寫都在共用資料庫 `BuyLedger-shared.db`，SwiftData 只在「還有舊資料等著匯入」時開啟。為了這個用途，App 保留了讀取、比對、匯入、切換、冷備份、退役標記、遷移狀態檔與資料遷移頁，啟動流程也要先判斷裝置處於哪一種狀況。

使用者確認現行沒有 2.x 版本，3.0.0 也還沒有上架，所以決定在 3.0.0 (433) 完整移除，包含手機上的舊檔案。

限制：

- 有真實帳本的手機只有一台，只能由使用者安裝與確認。
- 帳本資料庫目前是第 1 版，還沒有做過任何升級。這次的第 2 版是第一次。
- 3.0.0 (432) 改過同一批啟動檔案。本 change 的實作從含有 432 改動的 `features/kmp-3.0.0` 開始。

## Goals / Non-Goals

**Goals:**

- repo 的現行程式、測試、規格、規則與文件不再有 SwiftData，只留下刪除舊檔案需要的檔名清單。
- 使用者的訂單、主檔、開團、提醒與照片在升級前後完全相同。
- 帳本打不開時，使用者仍有可行的下一步，而且不會因為升級失敗而移開完好的帳本。

**Non-Goals:**

- 不提供 2.x 的匯入，也不提示使用者先安裝 432 (使用者決定)。
- 不在 App 內列出、匯出或刪除移開的帳本；之後和匯出功能一起規劃。
- 不改財務公式，也不改訂單、主檔、開團與照片的資料表。
- 不把 iOS 的啟動準備改寫成 Kotlin 共用實作 (理由見「iOS 啟動準備改成小型的 Swift 實作」)。
- 不改 `openspec/changes/archive` 與 git 歷史。

## Decisions

### 在 3.0.0 一併移除 SwiftData，不留匯入路徑

**Supersedes**: 13-finalize-ios-3-0-0 / 不刪除 SwiftData 檔案與 SwiftData schema 程式碼 (留給仍有舊資料的裝置匯入；依 `schema-migration-plan` 在 3.0.0 之後另開 change 移除)。

**Supersedes**: 01-kmp-migration-baseline / SwiftData schema 凍結在 V19

**Supersedes**: 13-finalize-ios-3-0-0 / 啟動判斷的四種情況

**Supersedes**: 13-finalize-ios-3-0-0 / 停止寫回並標記舊 store 退役

**Supersedes**: 13-finalize-ios-3-0-0 / 退役裝置的復原

**Supersedes**: 13-finalize-ios-3-0-0 / 共用資料庫不在時的移開順序

原本保留 SwiftData 的理由是保留成本低，而且能涵蓋從切換前的備份還原。使用者確認已經沒有 2.x 版本，這個理由不再成立 (使用者決定，2027-01-02)。

替代做法：上架之後再移除。沒有採用，因為 App Store 的第一個版本會帶著遷移程式，之後每次移除都要再考慮外部使用者。

### 移除資料遷移頁與遷移用的阻擋畫面

**Supersedes**: 13-finalize-ios-3-0-0 / 資料遷移狀態頁只留匯入、切換與退役

**Supersedes**: 10-migrate-leaf-features / 資料遷移狀態頁維持 Swift

「更多 > 設定 > 資料遷移」頁、它的入口、阻擋畫面通往它的按鈕、`showsMigrationStatusEntry`、`offersMigrationStatus` 與 `LegacyDataState` 一併移除 (使用者決定)。`LaunchReadiness.DataAvailable` 不再帶參數。Android 從不顯示這個入口，只刪除傳遞用的參數。

阻擋畫面的元件留下，只呈現「帳本打不開」這一類原因。

### iOS 啟動準備改成小型的 Swift 實作

`Core/Launch/` 新增啟動準備，實作共用模組的 `AppLaunchPreparer`。它只負責紀錄檔、移開的目錄名稱、刪除舊檔案與呼叫的順序；開啟和檢查帳本由下一節的共用入口負責：

1. 有還沒做完的移開時，先以紀錄的目標做完。
2. 開啟既有的帳本，需要時升級；只有第一次安裝才建立。
3. 快速完整性檢查，通過後清理照片。
4. 回報可以使用，顯示主內容。
5. 在背景刪除舊檔案。

替代做法：把整個 `AndroidLaunchPreparer` 搬成 Kotlin 共用實作。技術上做得到，這次沒有採用，因為 iOS 另有舊檔案的處理，這個 change 也已經要換掉啟動流程。等清理舊檔案的程式移除，或下一次要新增帳本打不開的原因時，再合併成一份。

### 開啟帳本的入口與處置對照放在共用模組

Swift 現在只能經 `:migration` 開啟、建立與移開帳本，它的結果也分不出遺失、毀損與打不開。刪除它之前，先在 `:data` 的 commonMain 提供兩個平台共用的入口：

- 把 Android 的 `LaunchLedger` 與 `SharedLaunchLedger` 搬到 `:data`。入口提供：開啟並檢查、建立、移開、訂單筆數，以及訂單引用的照片檔是否都在。
- 開啟並檢查的結果是「可以使用」「沒有帳本」或一個原因，另附錯誤的型別名稱，不帶 `Throwable`，也不用泛型結果，Swift 才能使用。
- 原因的列舉、每個原因可以做的事，以及對應的代碼都定義在這裡，兩個平台不各寫一份。
- 帳本目錄不存在時，移開等於直接建立空的帳本，不先造一個空目錄。
- `:bridge` 只提供取得入口的函式，不使用 `@LedgerLifecycleApi`。`LifecycleApiUsers` 的名單最後只剩 `:debug-support`。
- 守門跟著入口調整：`LifecycleApiUsers` 在 `:data` 只多允許入口這一個檔案；Android 的掃描改成也認得這個入口，仍只有啟動準備可以建立或移開帳本；`:presentation` 不可以引用它。
- Swift 看不到 opt-in 標註，所以另以原始碼掃描限定這個入口只出現在 `App/` 的組裝處與 `Core/Launch/`。

替代做法：在 `:bridge` 直接使用生命週期操作。沒有採用，現行的守門規則禁止，而且 Android 無法共用。

### 有舊檔案而沒有帳本時，不當成第一次安裝

帳本檔案不存在而且沒有照片時，共用模組回報 `Missing`。如果這時 Application Support 還有清單上的舊檔案，代表這台裝置用過 App，帳本是不見了，不是還沒建立。啟動準備會顯示「帳本遺失」的阻擋畫面，不建立空帳本，也不刪除任何檔案。沒有舊檔案但有照片時，共用模組回報 `ContentLost`，同樣擋住，但說明是遺失內容。

舊檔案刪除之後，改由啟動紀錄判斷：紀錄寫著曾經成功開啟帳本，或紀錄讀不懂時，同樣視為帳本遺失。iOS 現在遇到帳本檔案不見就會擋住，這樣才不會少掉這項保護。Android 也加上同樣的判斷：回報可以使用之前，在 `no_backup/` 記下曾經開啟過帳本；之後帳本不見就顯示遺失，不直接建立空的帳本。這個紀錄不備份，所以還原到新裝置時仍是第一次啟動。寫不進去時照常使用。Android 只看這個檔案存不存在，所以沒有讀不懂的情況。

使用者確認移開或從空白帳本開始時，先記下這個決定，直到新的帳本可以使用為止；這段期間帳本不存在就直接接著建立。少了這一步，空間不足而只留下空的資料庫檔案時，再試一次會說「找不到帳本」，但原本的帳本其實完好地在移開的目錄裡。Android 以刪除「曾經開啟過」的檔案表示，iOS 寫在啟動紀錄。

Android 等使用者決定的期間，備份代理也要中止備份，否則沒有帳本的備份可能取代上一份完整的備份。

這也涵蓋兩種少見的情況：432 的移開做到一半就更新到 433，以及從切換前的備份還原。使用者確認後才從空白帳本開始，舊檔案從此不自動刪除。

### 啟動時的行為兩個平台一致

使用者要求兩個平台的行為保持一致 (2027-01-02)。同一個原因在兩個平台顯示相同的說明與可以做的事，兩份規格也寫相同的規則。阻擋畫面的全部文字，包含原有的原因、按鈕與確認訊息，都使用兩個平台同名的資源，由 `CrossPlatformTextTest` 比對。432 已經統一打不開、毀損、版本太新與移開的文字，其餘沿用 Android 現有的文字，因為它已經說明檔案會保留與下一步。以下三項不同，都是因為平台本身的條件，不是行為不一致：

| 只在一個平台 | 理由 |
| --- | --- |
| iOS 刪除舊檔案、標記「保留不刪」、標記寫不進去時的畫面，以及有舊檔案時視為帳本遺失 | Android 從來沒有 SwiftData 的檔案 |
| iOS 的啟動紀錄進裝置備份，Android 的不備份 | 兩個平台的備份包含的檔案不同。帳本正常時還原後的結果相同；iOS 另外會還原中斷次數、還沒做完的移開與帳本遺失的狀態，因為相關的檔案也一起還原 |
| 診斷紀錄的寫入位置，以及只有 iOS 在同意後送到當機回報 | 沿用 `15-android-feature-screens` 的決定，使用者看不到差別 |

### 升級失敗與檔案毀損分開回報

第 1 版的檔案在升級之前，先以不會升級的連線做一次 `quick_check`。Android 已經這樣做，iOS 這次補上。少了這一步，毀損的帳本會先被升級改寫，之後才發現毀損。

依結果回報：

- 檢查發現毀損：`DAMAGED`，不升級。
- 檔案打不開或檢查沒有完成：`NOT_OPENED`。
- 檢查通過而升級沒有完成：新的 `NOT_UPGRADED`。升級在一次交易內進行，檔案維持原本的版本與內容。

`NOT_UPGRADED` 在兩個平台都只提供再試一次，不提供移開。畫面寫帳本的更新沒有完成、檔案都還在，不說帳本有問題。`NOT_OPENED` 與 `DAMAGED` 維持 432 的做法：先列出再試一次，再列出確認後移開。

`1.sqm` 只有兩個 `DROP TABLE`，無法讓它以真實的原因失敗，所以目標版本與 schema 要能由測試傳入 (`internal`)，用來放一個中途失敗的升級。這個測試點之後每次升版都用得到。升級途中空間不足以注入的失敗模擬，不是實際把空間用完。

替代做法：沿用 `NOT_OPENED`。沒有採用：它提供移開，使用者可能因為空間不足或升級程式的錯誤，把完好的帳本移開。

### 帳本資料庫升到第 2 版，移除兩張遷移用的表

**Supersedes**: 05-shared-ledger-database / 遷移狀態表是鍵值表，清空只清帳本

**Supersedes**: 13-finalize-ios-3-0-0 / 不升共用資料庫的 schema (新的 `MigrationMeta` 鍵不需要 `.sqm`)，所以 TestFlight 期間仍可裝回前一個 3.0.0 build。

**Supersedes**: 08-primary-store-switch / Phase 3 期間共用資料庫 schema 不升版

`1.sqm` 只有 `DROP TABLE MigrationMeta` 與 `DROP TABLE MigrationIssue`。`countRecords` 和遷移無關，搬到 `LedgerMaintenance.sq`；`clearLedger` 只剩種子使用，依下面的做法不再需要，一併刪除。

第 1 版的快照 `1.db` 已經隨 build 發出，不修改；新增 `2.db`。

升到第 2 版之後不能裝回 432，那些 build 會回報 `NewerSchema`。使用者已經知道並接受 (2027-01-02)。

替代做法：保留兩張空表，維持可以退回。沒有採用：使用者要求移除所有遷移內容。

### 依固定清單刪除舊檔案

**Supersedes**: 13-finalize-ios-3-0-0 / 冷備份與移開目錄的保留

**Supersedes**: 06-legacy-store-import / 冷備份納入裝置備份並保留原始一份

清單放在一個型別，只比對 Application Support 的第一層：

| 項目 | 名稱 |
| --- | --- |
| SwiftData 資料庫 | `BuyLedger.store`、`BuyLedger.store-wal`、`BuyLedger.store-shm` |
| 更早的 SwiftData 資料庫 | `default.store`、`default.store-wal`、`default.store-shm` |
| SwiftData 的外部儲存目錄 | `.BuyLedger_SUPPORT/`、`.default_SUPPORT/` |
| 打不開而隔離的 SwiftData 資料庫 | `Recovered-<正整數>/` |
| 冷備份 | `MigrationBackups/` |
| 切換期間移開的帳本 | 名稱以 `BuyLedger-shared-retired-` 開頭的目錄 |
| 狀態檔 | `BuyLedger-migration-state.json`、`BuyLedger-migration-sequence.json`，以及名稱以 `BuyLedger-migration-state-unreadable-` 開頭、`.json` 結尾的檔案 |

下列條件都成立才刪除：

- 這次啟動開啟的是既有的帳本，完整性檢查通過
- 帳本至少有一筆訂單，而且訂單引用的照片檔都在
- 之前已經有另一次啟動符合以上條件，並記在啟動紀錄
- 啟動紀錄沒有標記「保留舊檔案」

也就是第一次以 433 啟動只做升級與記錄，第二次啟動才刪除。這樣全新的啟動程式、不能退回的升級與刪除不會發生在同一次啟動。

有舊檔案時，如果帳本沒有訂單、帳本遺失，或使用者移開了帳本，就在啟動紀錄標記「保留舊檔案」，之後都不自動刪除：這時舊檔案可能是唯一的一份資料，不能因為使用者後來新增一筆訂單就刪掉。照片檔不齊時只是這次不刪，不標記。

這個標記在回報可以使用之前就要判斷並寫好。有舊檔案、帳本沒有訂單而標記寫不進去時，不進入主內容，只提供再試一次；否則使用者之後新增訂單，舊檔案就會被當成可以刪除。這時帳本是空的，擋住不影響使用者的資料。

刪除在背景執行，某一項失敗時記錄原因、繼續下一項，下次啟動再試。清單上沒有東西時不做任何事。

使用者的裝置都清理完之後，這份清單、刪除程式與「有舊檔案就不當成第一次安裝」的判斷就沒有用途：以刪除之後的 Finder 備份確認手機上已經沒有舊檔案後，由下一個 change 移除。

`default.store*`、外部儲存目錄與 `Recovered-<n>` 沒有在討論時逐項列給使用者，依「所有跟 SwiftData 相關的內容全數移除，不留任何檔案」納入。

替代做法：刪除帳本目錄以外的所有檔案。沒有採用，因為會刪到 Firebase 等其他元件的檔案。

### 帳本打不開時的移開改用新的目錄與紀錄檔

**Supersedes**: 06-legacy-store-import / 遷移狀態檔與主要來源標記

**Supersedes**: 06-legacy-store-import / 單一清空入口

移開的帳本放在 Application Support 的 `LedgerMovedAside/<UTC 時間>/`，和 Android 相同，也不會被舊檔案的清單比對到。移開使用共用入口，不再經過 `:migration` 的 `LedgerReset`。

`BuyLedger-launch.json` 記五件事，改其中一項時保留其他的：

- 還沒做完的移開：目標名稱與原因
- 連續幾次在開啟帳本途中被中斷
- 有沒有成功開啟過帳本
- 使用者有沒有確認從空白帳本開始，直到新的帳本可以使用為止
- 舊檔案的狀態：還沒確認、已經確認過一次、保留不刪

移開的規則和 Android 相同，另外加上紀錄共用一個檔案與帳本遺失時需要的規則：

- 先寫好紀錄才移動任何檔案，目標、確認與「保留不刪」在同一次寫入；中斷後以同一個目標接著做。
- 移開做完時只清目標，不刪除整個檔案；取消移開時也撤回使用者的確認，Android 以重新建立「曾經開啟過」的檔案表示。
- Android 的目標與確認是兩個檔案：接著做移開時先確定「曾經開啟過」的檔案已經刪除，才清除目標。
- 帳本遺失時不寫目標，不論目錄還在不在 (Android 也一樣)，只寫確認與「保留不刪」，再建立空的帳本。寫了目標而清不掉時，下次啟動會把使用中的帳本當成還沒移開。
- 目標目錄與新的帳本都存在就是已經做完 (新的帳本只有空檔案時接著建立，不當成遺失)，紀錄刪不掉也照常開啟。
- 使用者改選再試一次時，先清掉紀錄並寫進儲存裝置，清不掉就不開啟帳本。否則使用者繼續記帳之後，下次啟動會照舊紀錄把使用中的帳本移走。

### 連續三次中斷的保護兩個平台都有

連續三次從開始開啟帳本到回報可不可以使用之間被中斷，就不再自動開啟，改成提供再試一次與確認後移開。這是 iOS 現有的保護，這次 Android 也加上，兩個平台一致 (使用者決定，2027-01-02)。中斷可能發生在升級途中，帳本其實是好的，所以再試一次排在前面；仍提供移開，是因為每次都中斷時沒有其他出口，而且移開的檔案會保留。

- 原因、處置與「三次」這個上限定義在共用入口，計數由各平台記錄：iOS 寫在 `BuyLedger-launch.json`；Android 寫在 `no_backup/` 的另一個檔案，不和移開的紀錄共用，因為那個檔案做完就刪除。
- 開啟既有的帳本之前先加一並寫入，再試一次也一樣。回報可以使用或不能使用時才歸零，所以升級、檢查與清理照片都算在內；只算到檢查為止，清理照片時一直當掉就永遠擋不住。
- 沒有資料庫檔案時不計數也不擋，否則第一次安裝可能被要求移開不存在的帳本。
- 移開完成時也歸零，而且不晚於清除移開的紀錄：iOS 在同一次寫入完成，Android 先歸零再刪除紀錄。啟動時發現移開其實已經做完，也要歸零。
- Android 以刪除計數檔歸零，刪不掉時只寫進紀錄；最多讓使用者多按一次再試一次。
- 計數讀不到或寫不進去時照常開啟，不因為這項保護擋住可以使用的帳本。
- 還沒做完的移開先做完，不受計數影響。

iOS 有兩項行為和現在不同，是刻意的：移開不再計次，被擋住時也會自動做完還沒做完的移開。使用者已經確認過移開，擋住之後能選的再試一次也只是接著做同一件事，而且原本的帳本會保留。

替代做法：兩個平台都不提供。沒有採用：帳本讓 App 在開啟時結束，使用者每次啟動都會遇到同樣的情況，沒有其他出口。

### iOS 啟動紀錄讀不懂與備份時的處理

紀錄檔讀不懂時，移開的狀態從檔案的現況判斷，中斷次數重新計算，並寫一份新的紀錄，記為曾經開啟過帳本，舊檔案標記「保留不刪」。

紀錄檔進裝置備份：iOS 的備份包含帳本、移開的目錄與舊檔案，紀錄要和它們同一個時間點。Android 的紀錄不備份，是因為它的雲端備份不含移開的目錄。

### 移除資料集 checksum，保留寫入種子用的資料型別

**Supersedes**: 05-shared-ledger-database / 資料集 checksum 的正規化序列化

checksum 只用來證明匯入前後的內容相同。刪除雜湊、合計、報告、`shared/fixtures/dataset/`、parity 主題與 `ledger-dataset-checksum` 規格，以及依賴它的 `LedgerInspector`、`LedgerSnapshot` 與 `RawDatasetReport`。

正規化序列化還有使用者：`repository-scenarios` 的期望值以 `LedgerDataset.lines()` 與 `readDataset()` 產生，是 repository 寫入規則的回歸保護。這兩個函式、欄位對照與它的測試搬到測試來源集，案例檔一個字都不改；刻意不寫進快照的欄位仍列在守門測試，理由改寫成不提 SwiftData；快照格式的規則併入 `shared-ledger-database`。

`LedgerDataset` 與 `DatasetEntity` 仍由 `LedgerDatasetRepository`、`LedgerContentWriter` 與 `LedgerSeeder` 使用，搬出 `checksum` 套件後留在 `:data`。

### 一併移除只為 SwiftData 存在的介面

刪除匯入、切換與比對之後，下列項目不再有正式的使用者，一起移除：

| 範圍 | 項目 |
| --- | --- |
| 共用的啟動介面 | `LaunchReadiness.RelaunchRequired`、`LaunchPhase.RelaunchRequired`、`hidesContentWhileLocked` |
| 共用的導覽 | `Destination.MigrationStatus`、設定與啟動 Store 的遷移頁意圖與狀態、`navigation-cases.json` 的案例 |
| `:data` 與 `:bridge` 給 Swift 讀原始帳本的入口 | `OrderLedger`、`CampaignLedger`、`LookupLedger`、`RawLookupCatalog`；`Raw*` 紀錄留下，由 repository 的比對與測試寫入使用 |
| iOS | `PersistenceFailure/`、`SharedRecordDecoder` 與它的擴充、`SharedLookupConverter`、`StorageFailureWrapping`、`App/Testing/Seed/` 的 Swift 種子 |
| Android | `RelaunchRequiredScreen` |

阻擋畫面只留 `LaunchBlock/` 這一套。

要刪的目錄裡有仍在使用的型別，先搬走再刪：`PersistenceError` 與 `CurrencyMetadataPersistenceError` 搬到 `Core/Currency/`，`ResultCodeReporting` 搬到 `Core/SharedBridge/`。Preview 改用記憶體內的幣別快取，檔案位置與背景時間改由新的啟動組裝提供。

### 種子以帳本有沒有內容判斷是否寫過

`LedgerSeeder` 目前以 `IMPORT_COMPLETED_AT` 標記寫過種子。改成資料庫裡有任何帳本紀錄就視為寫過。`LedgerDatasetRepository.insertAll` 在一次交易內寫入整份種子，所以不會有只寫一半的紀錄。照片檔在交易之前放好，中斷時只會留下沒有引用的檔案。

替代做法：在資料庫加一張種子標記表。沒有採用，正式的資料表不該為了測試存在。

### UI 測試改用空的種子組合代表第一次安裝

移除 `-BLUITestMigration`。空的種子組合不建立資料庫，讓 App 走和第一次安裝相同的路徑。

UI 測試模式只在目錄裡還沒有資料庫檔案時寫入種子。所以弄壞帳本之後啟動不會先撞上種子寫入失敗，移開之後重新啟動也不會再放一次種子。`-BLUITestDamageSharedDatabase` 只需要檔案資料庫，不再要求先切換。

### 舊規格中仍有效的兩項規則搬到新的位置

`primary-store-switch` 整份移除，其中兩項和 SwiftData 無關，內容保留：

- 「Every ledger write passes through one ledger writer」搬到 `shared-ledger-database`
- 帳本打不開時擋住一般介面，搬到 `persistence-failure-recovery`，改寫成新的流程

五份整份移除的規格在封存後會留下空檔案，要手動刪除；封存不會更新既有規格的 Purpose，提到已移除規格的 Purpose 也要手動改。

### 用一個 change 與一個 PR，提交分成可以單獨審查的步驟

`kmp-migration-governance` 規定一個 change 一個 PR，而且刪除舊程式與換掉啟動流程分開合併時，中間的版本會有兩套啟動流程。提交依 tasks 的順序切開，每個提交都能建置。審查分三段：新的開啟入口與啟動準備、移除舊程式、資料庫第 2 版。

替代做法：拆成兩個 change。沒有採用：兩者共用同一個 build 與同一次手機確認，拆開只會多一次合併與 CI。

## Implementation Contract

**使用者看得到的行為**

- 帳本正常時，啟動直接進入主內容，訂單、主檔、開團與照片和安裝前相同。
- 「更多 > 設定」沒有「資料遷移」。
- 帳本打不開時的處置，除了最後一項只有 iOS，兩個平台相同：

| 原因 | 畫面說明 | 可以做的事 |
| --- | --- | --- |
| 升級沒有完成 | 帳本的更新沒有完成，檔案都還在，請確認儲存空間 | 再試一次 |
| 這次打不開 | 這次沒能開啟，檔案都還在，還是打不開時清出儲存空間 | 再試一次、確認後移開 |
| 連續三次中斷 | 前幾次開啟帳本時 App 被中斷 | 再試一次、確認後移開 |
| 毀損或遺失內容 | 帳本需要使用者處理，部分內容可能不完整，檔案都會保留 | 再試一次、確認後移開 |
| 帳本遺失 | 找不到帳本 | 確認後從空白帳本開始 |
| 版本太新 | 請安裝較新的 App | 確認後移開 |
| 建立不出帳本 | 無法建立帳本，請確認儲存空間 | 再試一次 |
| 要保留舊檔案而紀錄寫不進去 | 這次沒能開啟，檔案都還在，請確認儲存空間 | 再試一次 |

**介面與資料**

- `UnreadableReason` 有 `DAMAGED`、`NOT_OPENED`、`NOT_UPGRADED` 三個值。
- 帳本資料庫的 `user_version` 是 2，沒有 `MigrationMeta` 與 `MigrationIssue`。
- `LaunchReadiness` 只有 `Preparing`、`NeedsResolution` 與 `DataAvailable`；`DataAvailable` 沒有參數，`NeedsResolution` 沒有 `offersMigrationStatus` 與 `hidesContentWhileLocked`。
- 共用的啟動 Store 進入 `DataAvailable` 之後忽略之後的啟動結果，開著的畫面不會失去帳本。
- `BuyLedger-launch.json` 的內容如「帳本打不開時的移開改用新的目錄與紀錄檔」。

**失敗時**

- 升級、開啟、檢查或移開失敗都以回傳值表示，不結束 App，也不建立新的帳本。
- 刪除舊檔案失敗只寫進紀錄，不影響使用，也不通知使用者。
- 診斷紀錄不含路徑、訂單內容、姓名與金額。

**驗收**

- 從第 1 版升級的測試逐表比對升級前後的內容，涵蓋訂單、主檔、開團、提醒與照片紀錄。
- 啟動準備的測試涵蓋上表每個原因、移開中斷後接著做，以及刪除舊檔案的每個條件。
- 在 `apps/`、`shared/`、`.claude/`、`.github/` 與根目錄文件搜尋 `SwiftData`、`ModelContext`、`MigrationMeta`、`LegacyDataState`、`BuyLedger.store`、`RelaunchRequired`、`資料遷移`，只在舊檔案清單與它的測試、禁止 `import SwiftData` 的守門測試、`1.sqm` 與說明它們的文件出現。再以 `Migration`、`Legacy`、`遷移`、`匯入`、`退役`、`checksum` 搜尋一次，逐項確認留下的和 SwiftData 無關。`.archify/` 是標有日期的架構圖，不更新。
- 手機安裝 433 之後，由使用者確認訂單數、照片與主檔。

**範圍**

- 包含：iOS App、共用模組、Android 因介面改變而要配合的部分、CI、規格、規則與文件。
- 包含：Android 加上連續三次中斷的保護與帳本遺失的判斷。
- 不包含：Android 的其他新功能、App Store 送審、Google Play、隱私權政策的部署。

## Risks / Trade-offs

- [升級程式有錯，讓使用者的帳本打不開] → 升級只有兩個 `DROP TABLE`，在交易內執行；升級前先檢查毀損；以第 1 版快照和從模擬器 432 取得的資料庫測試；安裝前有 Finder 備份；失敗時只提供再試一次。
- [刪除之後才發現帳本少了資料] → 刪除前要通過完整性檢查、有訂單、照片檔都在，而且不在第一次啟動刪除；安裝前先在 432 確認沒有移開的帳本，備份裡也有全部舊檔案。
- [不能退回 432] → 已告知使用者。問題以新的 build 修正。
- [啟動流程重寫造成現有保護消失] → 刪除舊的啟動判斷之前，先逐項對照它的測試，列出仍適用的情況並移到新測試。
- [改動很大，審查容易漏看] → 提交依步驟切開；審查等級 `xhigh` 並加派架構審查。
- [和 432 的改動衝突] → 等 432 合併後才開始寫程式。
- [`15-android-feature-screens` 也改到同名的需求，封存時後套用的整段取代前面的] → `15` 先封存，本 change 的 `android-app` 與 `persistence-failure-recovery` 已經以 `15` 的內容為底；開工時再核對一次。

## Migration Plan

1. 432 完成並由使用者在手機確認，它的改動合併進 `features/kmp-3.0.0`。
2. 把 `features/kmp-3.0.0` 併入本分支後開始實作，通過測試與審查後開 PR。
3. 使用者同意後合併。
4. 上傳之前：使用者關閉這個 App 的 TestFlight 自動更新，做 Finder 備份並核對內容；在資料遷移頁確認沒有移開的帳本 (沒有移開過時不會顯示這一欄)。自動更新開著時，上傳之後手機可能在備份之前就裝上 433。
5. 使用者同意後上傳 433 並安裝，備份要和安裝在同一天；第一次啟動先確認訂單、照片、主檔，再重新啟動 App (這時才刪除舊檔案)，並重走受影響的操作。安裝前的備份先封存，之後再做一次備份，確認舊檔案都不在了。
6. 確認後 `features/kmp-3.0.0` 合併進 `main` (PR #78)，由使用者決定。

回退：433 安裝後不能裝回 432。問題以新的 build 修正；帳本無法修復時，由使用者決定是否還原安裝前的 Finder 備份。
