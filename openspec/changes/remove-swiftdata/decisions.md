# 決策紀錄

來源標示：「使用者」是使用者在對話中明確回覆的決定；「主對話」是主對話代選，等使用者審閱。

## 使用者的決定 (2027-01-02)

- 在 3.0.0 (433) 完整移除 SwiftData，不留匯入路徑，也不提示先安裝 432。理由：現行沒有 2.x 版本，3.0.0 還沒有上架。
- 手機上的舊檔案也刪除，包含冷備份、切換期間移開的帳本與狀態檔。
- 移除「更多 > 設定 > 資料遷移」頁與它的入口。
- 推翻 `13-finalize-ios-3-0-0` 等 change 保留 SwiftData 的決定，逐項列在 `design.md` 的 `**Supersedes**`。
- 同意移除兩張遷移用的表，帳本升到第 2 版之後不能裝回 432。
- 連續三次中斷的保護兩個平台一致。主對話依此讓 Android 也加上，不是從 iOS 拿掉，因為拿掉會讓每次開啟都中斷的使用者沒有出口。計數的存放位置與歸零時機由主對話選定，寫在 `design.md`。
- 雙平台行為保持一致。主對話據此逐項比對啟動時的行為，補上兩處：Android 也認得帳本遺失；iOS 移開沒有完成時的說明和 Android 相同。剩下的三項差異與理由列在 `design.md` 的「啟動時的行為兩個平台一致」。
- 這一次只寫規劃文件，不改程式。實作等 432 的改動合併之後，由使用者另外決定。

## 主對話代選

| 項目 | 決定 | 理由 | 沒有採用的做法 |
| --- | --- | --- | --- |
| change 與 PR 的數量 | 一個 change、一個 PR，提交依步驟切開 | 規格規定一個 change 一個 PR；分開合併時中間會有兩套啟動流程 | 先前對使用者提過的兩個 PR |
| iOS 啟動準備 | 順序與紀錄以 Swift 寫，開啟帳本的入口、原因與處置放在共用模組 | 最容易走樣的判斷只寫一份，又不必在這次重寫 Android 的啟動 | 整個 `AndroidLaunchPreparer` 搬成 Kotlin 共用，留給之後 |
| 升級失敗 | 升級前先檢查毀損；新增 `NOT_UPGRADED`，兩個平台都只提供再試一次 | 帳本沒有發現毀損，移開會讓使用者看到空白帳本 | 沿用 `NOT_OPENED`，會提供移開 |
| 有舊檔案而沒有帳本 | 顯示帳本遺失，不建立空帳本，也不刪除檔案 | 代表帳本不見了，不是第一次安裝 | 視為第一次安裝 |
| 刪除舊檔案的條件 | 通過檢查、有訂單、照片檔都在，而且之前已經有另一次啟動符合；舊檔案可能是唯一的資料時永久保留 | 升級與刪除不在同一次啟動；避免使用者從空白帳本新增一筆後就刪掉舊資料 | 第一次啟動就刪除 |
| 刪除清單多出的項目 | 加入 `default.store`、SwiftData 的外部儲存目錄、`Recovered-<n>` 與讀不到而改名的狀態檔 | 都是 SwiftData 留下的檔案，符合「不留任何檔案」；沒有逐項問過使用者 | 只刪除討論時列出的項目 |
| 備份的時間 | 排在上傳 TestFlight 之前，並先關閉自動更新 | 自動更新可能在備份之前就裝上 433 | 上傳之後、安裝之前才備份 |
| 資料集 checksum | 一起移除 | 雜湊與合計只有匯入使用；`repository-scenarios` 需要的序列化留在測試來源集 | 留給之後的匯出功能；屆時依需要重新設計 |
| 審查 | `xhigh`，加派架構審查 | 刪除使用者的檔案、改資料庫版本，也刪除模組 | `high` |

## 規劃時的檢查

- `spectra validate remove-swiftdata` 通過。`spectra analyze` 沒有 Critical 與 Warning，只有建議：既有情況沒有範例，以及既有文字的用詞。這些文字不是本 change 新增的，或情況本身已經具體，所以不改。
- `design.md` 的每個 `**Supersedes**` 都和 `spectra decisions --json` 的內容逐字相同。
- `15-android-feature-screens` 還沒有封存，也改到兩條同名的需求。本 change 以它的內容為底，封存的順序是它先。
- 沒有為規格差異另外產生中文譯本：`13` 與 `15` 都沒有，而且它不影響實作與封存。
- 沒有執行建置與測試，因為沒有改程式。

## 規劃審查 (2027-01-02)

審查的提交是 `8fa58648f`。兩位審查者都沒有參與規劃，也只讀不改：`opus-xhigh-reviewer` 看完整差異 (必修 9 項、建議 12 項)，`fable-arch-reviewer` 看架構 (必修 4 項、建議 7 項)。主對話對照程式確認後，必修都採納；兩份重複的合併列出。

| 必修 | 處理 |
| --- | --- |
| Swift 沒有開啟、建立、移開帳本的入口，守門規則也不允許 | 新增共用入口的決策與 2.1 |
| iOS 先升級才檢查，會改寫已經毀損的帳本 | 升級前先檢查，兩份規格與 2.2 |
| 取消移開時紀錄清不掉，下次啟動會移走使用中的帳本 | 規格補上條件與情況，3.2 測試 |
| `repository-scenarios` 依賴 checksum 的序列化 | 序列化搬到測試來源集，規則併入 `shared-ledger-database` |
| iOS 測試靠匯入程式建立帳本 | 新增 4.1 |
| 第 1 版時無法測試升級 | schema 可由測試傳入，實際升級在 5.2 驗證 |
| 移除共用介面時 Android 無法編譯 | 兩個平台併入 4.3 |
| UI 測試模式的程式在 4.3 就編不過 | App 端併入 4.2 |
| `PersistenceError` 等仍在使用的型別會一起被刪 | design 寫明新位置，4.4 先搬再刪 |
| 「Load failure injection」仍提到匯入與切換 | 加入規格差異 |
| 刪除清單漏了讀不到而改名的狀態檔 | 加入清單，1.2 再對照一次 |

建議採納：刪除前確認照片、有資料風險時永久保留舊檔案、升級與刪除分開兩次啟動、可以使用之後忽略之後的啟動結果、一併移除只為 SwiftData 存在的介面、守門測試與規則檔寫明去向、UI 測試的種子時機、清理程式的退場條件、保留一個和 SwiftData 無關的規格範例。

建議不採納：

- 紀錄檔排除裝置備份：iOS 的備份包含帳本、移開的目錄與舊檔案，紀錄要和它們一致；排除反而會失去「保留舊檔案」的標記。
- 三次中斷時依版本改成只提供再試一次：每次都中斷時使用者會沒有其他出口，移開的檔案也會保留。
- 更新 `.archify/` 的架構圖：它是標有日期的紀錄。
- 另建兩個平台共用的啟動案例表：原因與處置已經只有一份，其餘差異由各自的規格約束。

### 修正的複查

`opus-xhigh-reviewer` 複查 `8fa58648f..123cc6012`，唯讀。上一輪它提出的 9 項必修有 8 項已解決，1 項部分解決，另有 2 項新的必修。主對話對照程式確認都成立，已修正：

| 必修 | 處理 |
| --- | --- |
| 沒有帳本目錄時確認移開，留下的目標清不掉，下次啟動會移走使用中的帳本 | 這個情況不寫目標，只寫「保留不刪」 |
| 「保留不刪」寫不進去、跟著移開的紀錄一起被刪，或紀錄讀不懂時，之後可能刪掉唯一一份舊資料 | 回報可以使用之前就寫好，寫不進去就擋住；紀錄逐項更新 |
| 快照規則要求每個欄位都寫入，和現有案例檔矛盾 | 補回「刻意排除的欄位列在守門測試」 |

建議都採納：守門規則跟著新入口調整、補上漏列的測試、刪除後以備份確認、統一用詞，以及舊檔案刪除後仍認得帳本遺失。最後一項原本只有 iOS 做，之後依使用者的要求改成兩個平台都有。

最後一輪複查 `123cc6012..573e74dd5` 沒有必修，也沒有找到會移走使用中的帳本、刪掉唯一一份資料或沒有出口的路徑。兩項建議已採納：紀錄讀不懂時，新紀錄記為曾經開啟過帳本；補上一個漏掉的逗號。這兩處沒有再複查，開工前的 1.1 會再核對全文。

審查之後，依使用者的決定加入 Android 的連續三次中斷保護 (規格、design 與 2.3)。`opus-xhigh-reviewer` 另外審查了這部分 (`a1ef4abae..ed28a5b21`，唯讀)，沒有必修，也沒有找到會自動移走使用中帳本或刪除資料的新路徑。7 項建議都採納：

- 計數涵蓋到清理照片，直到回報可不可以使用為止。
- 移開完成時，歸零不晚於清除移開的紀錄。
- 兩份規格使用相同的規則與情況。
- iOS 的兩項行為改變寫明理由：移開不計次，還沒做完的移開會自動做完。
- 沒有資料庫檔案時不計數也不擋。
- 新文字使用兩個平台同名的資源，由現有的測試比對。
- 2.3 補上要改的檔案與測試，8.1 寫明模擬的做法。

### 兩個平台一致的複查

`opus-xhigh-reviewer` 複查 `ed28a5b21..f419de4e5`，唯讀。沒有找到會移走使用中帳本的新路徑，有兩項必修，主對話對照程式確認後都已修正：

| 必修 | 處理 |
| --- | --- |
| 確認移開後新帳本沒有建立完成，會被說成「找不到帳本」 | 記下使用者的確認，新帳本可以使用之前直接接著建立 |
| Android 帳本遺失而等使用者決定時，備份照常進行，可能取代完整的舊備份 | 備份代理中止備份，加入 `android-backup-and-transfer` 的規格差異 |

5 項建議都採納：阻擋畫面的全部文字使用同名的資源、Android 補上遺失時的確認內容與解鎖、修正三項差異的說明、改掉兩處互相矛盾的文字，以及補充 task。

最後複查 `f419de4e5..7abb7e497` 沒有必修。兩項建議已採納：design 寫明取消移開時也撤回確認，2.4 與 3.2 補上對應的測試；內容都是規格已經有的規則。

## 開工 (2027-01-02)

- 使用者在 432 打包完成之後要求開工 (使用者)。當時 432 的改動已經合併，但手機上的確認還沒回覆，`15-android-feature-screens` 也還有 6.3、7.9、7.5、7.7。這兩項不影響寫程式，改成 9.1 合併之前的條件 (主對話)。
- 432 改了帳本打不開的文字與處置：毀損也先提供再試一次，兩個平台共用標題、說明與移開的文字。規格差異、處置表與 2.2 改成以它為底 (主對話)。升級沒有完成時沿用同樣的寫法：說明檔案都還在，不說帳本有問題。
- 1.1：`openspec/specs/` 在規劃之後沒有改變；`15` 只有 `android-app` 的帳本毀損需求和本 change 同名，已經以它的全文重寫。每條 MODIFIED 與 REMOVED 都找得到原本的需求。

## 舊測試的盤點 (1.2)

「涵蓋」是之後由哪一項 task 的測試負責；「改變」是刻意不同的行為；同一個檔案沒有列名的測試都隨 SwiftData 移除，因為它們只驗證匯入、切換、比對、退役、寫回或遷移狀態檔。

| 檔案 | 仍適用的測試 | 涵蓋 |
| --- | --- | --- |
| `LaunchDeciderTests` | `decide_每一步都做不成_每一步最多做一次就有結果`、`decide_每一種出口_阻擋後重試有下一步`、`resolutions_每一種阻擋原因_只有狀態檔較新時沒有動作` (改成每個原因都有動作) | 2.1、3.2 |
| `LaunchDeciderTests` | `decide_沒有檢查完_停在阻擋畫面而且不移開` | 3.1 |
| `LaunchExplanationTests` | `text_每一種阻擋原因_還原後內容相同`、`text_相同與不同的內容_文字跟著相同與不同`、`init_不是說明的文字_沒有結果`、`resolutions_各種說明_決定可以選的動作與狀態頁入口` (不含狀態頁) | 2.1 |
| `LaunchResolutionTests` | `rawValue_每一種動作_還原成同一種動作並帶著條件` | 2.1 |
| `LaunchGateInvariantTests` | `send_關卡已經開啟_任何工作都不改變關卡` | 4.3 |
| `LaunchPreparationTests` | `perform_切換後連續終止三次_重試進入主內容`、`perform_切換前連續終止且不重試_兩次啟動都不開啟資料庫`、`perform_重試途中終止_下次啟動顯示同一個畫面`、`perform_重試時狀態檔寫不進去_下次啟動仍不開啟共用資料庫`、`perform_檢查途中_這次啟動已經計入次數` | 3.2 |
| `LaunchPreparationTests` | `perform_切換後連續終止而移開_不開啟舊檔並顯示復原畫面` (改成直接從空白帳本開始)、`perform_不開啟舊檔移開做到一半_重試做完只留一份`、`perform_移開做不完_重試做完後切換` (改成開啟空的帳本) | 3.2 |
| `LaunchPreparationTests` | 改變：移開途中中斷不再計次，次數是三時也自動做完還沒做完的移開 (舊的做法混在上面三個測試與 `MoveAsideStop` 裡) | 3.2 |
| `LegacyStoreUnavailableTests` | `perform_切換後SwiftData讀不出來_照常使用而且不開啟它` | 3.3 |
| `MigrationLaunchPreparerTests` | `prepare_準備到資料可用_依序送出結果`、`prepare_阻擋_交出選項與條件`、`prepare_重試後仍然阻擋_換成新的原因`、`prepare_取消_丟出取消錯誤且不再送出`、`resolve_交給引擎的動作_帶著原因並等到做完`、`resolve_復原時原因已經改變_不搬移檔案`、`resolve_讀不懂的內容_丟出錯誤且不執行` (改成不執行，和 Android 相同) | 3.1、3.2 |
| `NewInstallationTests` | `perform_第一次安裝_以空的共用資料庫為主`、`perform_共用資料庫建立不出來_阻擋且重試後開始使用` | 3.1 |
| `SharedLedgerUnavailableTests` | `perform_放回共用資料庫後重試_顯示主內容` (改成檔案恢復可以讀取後重試；帳本遺失時只能從空白開始) | 3.1 |
| `SharedPrimaryRecoveryTests` | `perform_共用資料庫不能使用_只顯示阻擋畫面`、`perform_確認移開_保留原本的檔案並顯示復原畫面`、`perform_移開途中終止_下次啟動移開後顯示復原畫面`、`perform_狀態檔寫不進去_移開沒有開始` | 3.1、3.2 |
| `RetiredStoreRecoveryTests` | `perform_選擇從空白開始_顯示空的帳本並保留舊資料`、`perform_選了動作之後終止_下次啟動可以做完`、`send_原因已經改變_之前的選擇不執行` | 3.2、3.3 |
| `UnreadableStateFileTests` | `perform_狀態檔讀不到而沒有任何資料庫_確認後從空白開始` (改成啟動紀錄) | 3.1、3.2 |
| `PersistenceContainerTests` | `makeBootstrap_資料庫無法遷移_原地保留資料庫` | 2.2、5.2 |
| `PersistenceContainerTests` | `makePersistentForTesting_資料庫目錄不存在_建立目錄並回傳容器`、`makePersistentForTesting_父路徑是檔案_回報容器建立錯誤` | 現有的 `DatabaseHandleTest` 與 3.1 |
| `MigrationOwnershipScanTests` | `callPaths_App原始碼_只在組裝的位置出現`、`callPaths_合成原始碼_只列出真正的呼叫` | 3.1 |
| `EmptyLegacyStoreTests`、`LegacyStoreLagTests`、`LegacyStoreRetirementRecordTests`、`MigrationLaunchPreparerEngineTests`、`MigrationSwitchSummaryTests`、`PrimarySwitchTests`、`RollbackUpgradeTests`、`SwitchAbortTests`、`SwitchInterruptionTests`、`UnconfirmedSwitchRecordTests`、`WriteBackStoppedTests` | 沒有 | |

舊程式在 Application Support 第一層建立的名稱只有 `BuyLedger.store*`、`default.store*`、兩個外部儲存目錄、`Recovered-<n>`、`BuyLedger-shared`、`BuyLedger-shared-retired-…`、`MigrationBackups`、兩個狀態檔與讀不到而改名的狀態檔。除了使用中的 `BuyLedger-shared`，都在刪除清單上；`landing-`、`alignment-` 與 `.partial-` 都在 `MigrationBackups/` 裡面。

## 實作紀錄

以下都由主對話決定。

### 2.1 共用的開啟入口

- 原因與處置的型別命名為 `LaunchFailure`、`LaunchFailureReason`、`LaunchResolution`：iOS 匯出的模組已經有 `LedgerFailure`，4.x 刪除之前不能同名。
- 每個原因可以選的處置直接列在 `LaunchFailureReason`，要不要先確認與解鎖由 `LaunchResolution.startsEmptyLedger` 決定，兩個平台都不另外對照。清單的元素用 `LaunchResolutionChoice` 包住列舉，Swift 才讀得到。
- 移開時帳本目錄不存在就不建立 `LedgerMovedAside/`，只建立空的帳本。這一點在 `DatabaseHandle.moveDirectory` 修正，iOS 現有的移開也一起改變。
- `AndroidSharedEnvironment.databaseHandle()` 改成只給測試使用，正式程式由 `SourceRulesTest` 擋下，所以開啟帳本只剩 `LaunchLedger` 一個入口。
- 驗證：`:data` 的 `LaunchLedgerTest`、`LaunchFailureTest`、`LedgerMoveAsideTest`、`DatabaseHandleTest`，`:bridge` 與 `:build-logic` 的測試，`checkModuleLayers`、`checkKDoc`、`ktlintCheck`，Android 全部單元測試與截圖比對都通過。Swift 的橋接測試編譯通過，還沒有執行：指定的 iPhone 17 模擬器已經不存在，等使用者決定用哪一台。

### 2.2 升級失敗與檔案毀損分開回報

- 升級前的檢查由 `DatabaseHandle` 決定時機，兩個平台的 `DriverFactory.isIntact` 各自以不會升級的連線執行。Android 每次開啟前原本就會檢查，升級那一次因此多檢查一次；帳本很小，不為它另外分支。
- 檢查通過之後的失敗都回報 `NOT_UPGRADED`，包含升級之前連線就打不開的情況：剛確認過檔案完好，不該提供移開。SQLite 回報毀損時仍是 `DAMAGED`。
- 升級不成功的測試 schema 在失敗之前先刪除全部訂單，才能確認交易真的復原。
- 驗證：拿掉升級前的檢查與新的原因時，`SchemaUpgradeTest` 的五個測試有四個失敗；恢復後 `:data` 的電腦測試全部通過。Android 單元測試通過，新增兩張參考圖並看過淺色的那一張。iOS 與 Android 系統內建 SQLite 的測試編譯通過，還沒有執行。

### 2.3 連續三次中斷的保護

- 計數檔是 `no_backup/launch-interruptions.txt`，以 `replaceContent` 寫入並同步到儲存裝置，讀不懂時當成零次。上限 `LaunchFailureReason.MAX_INTERRUPTIONS` 放在共用模組。
- 移開已經做完、但移開的紀錄一直刪不掉時，每次啟動都會歸零，這段期間擋不住連續中斷。這是依規格「啟動時發現移開已經做完也要歸零」的結果；同一個目錄寫不進去時計數本來也不能用，所以不另外處理。
- 既有測試「移開的紀錄刪不掉」改成只確認有留下那一則記錄：同一個目錄不能寫入時，計數也會各留下一則。
- 驗證：Android 全部單元測試、`LaunchFailureTest`、`checkKDoc` 與 `ktlintCheck` 通過；新增兩張參考圖並看過淺色的那一張。

### 2.4 帳本不見時不當成第一次安裝

- 「開啟過帳本」的紀錄是 `no_backup/ledger-opened`，內容是空的。確認移開或從空白帳本開始時刪除，新的帳本可以使用之後再建立。
- 新增處置 `START_EMPTY`，和移開分開：沒有帳本可以移開，也不記移開的目標。按鈕沿用 iOS 已有的「以空白帳本開始」；標題、說明與確認框是新的文字。
- 刪除這個紀錄只在 `finishMove` 與 `startEmpty` 兩處。移開時刪不掉就不移開，並說明下次啟動會接著處理；已經記下的目標不收回，使用者可以按重試取消。
- 取消移開時先恢復紀錄，再刪除移開的紀錄；順序相反而中途結束時，會忘記帳本存在過。
- 移開的目標存在，而且「開啟過帳本」的紀錄也在時，視為移開已經做完：移開的紀錄一直刪不掉、新的帳本後來不見時，才會說明遺失，不會直接再建立一份。
- 三個紀錄檔的刪除方式相同，所以抽成 `File.deleteDurably()`。
- 驗證：Android 全部單元測試與截圖比對、`:data` 測試、`checkModuleLayers`、`checkKDoc`、`ktlintCheck` 與 Lint 通過；新增兩張參考圖並看過淺色的那一張；`androidTest` 編譯通過，還沒有執行。

### 2.1 至 2.4 需要模擬器的測試

- iOS (iPhone 17、27.2)：`LaunchLedgerBridgeTests` 與 `SharedLedgerBridgeTests` 共 11 個通過；`:bridge` 的 iOS 測試 35 個通過；`:data` 的 300 個中 289 個通過，其餘 11 個以較小的組別執行都通過。
- 那 11 個失敗是因為檔案描述元用完：在已開機的模擬器執行時上限是 256，既有的照片與讀取測試沒有關閉資料庫，累積後超過。新增的升級、移開與毀損流程執行後沒有殘留開啟的檔案，正式程式也沒有。CI 以獨立模式執行，不受這個上限影響，所以這次不改既有的測試。
- Android (API 36 與 37.2)：`:data` 的裝置測試、`LedgerFailureFlowTest` 20 個與備份的測試都通過。兩個「移開途中中斷」的測試直接改目錄名稱，現在也先刪除開啟過帳本的紀錄，和 App 移開時相同；另外新增帳本不見之後從空白帳本開始的完整流程。

### 3.1 iOS 的啟動準備

- 分成四個型別：`LedgerLaunchPreparer` 只和共用的啟動階段溝通，`LedgerLaunchProcedure` 是開啟與處置的步驟，`LaunchRecordStore` 讀寫啟動紀錄，`LegacyStoreFiles` 是舊檔案的清單。Android 全部寫在一個型別；iOS 多了紀錄檔共用與舊檔案的規則，合在一起太長。
- 帳本可以使用時 `prepare` 就返回，和 Android 相同。處置被取消時回到原本的原因，不停在準備中。
- 啟動紀錄寫進檔案但無法確認已經存到儲存裝置時，回報沒有存下；取消移開遇到這種情況時，記憶體仍當成移開存在，下一次再試會重新寫入，不會先開啟帳本。
- 列不出 Application Support 的內容時當成有舊檔案：寧可說明帳本遺失，也不在看不清楚時建立空的帳本。
- 紀錄的錯誤只寫 `domain` 與 `code`，不寫訊息，因為訊息會有檔案路徑。
- 新的啟動準備還沒有接上 App，舊的流程不變，4.2 才更換。
- 驗證：新增的單元測試與守門測試，加上 `LayerBoundaryTests`、`UncheckedSendableScanTests`、`DependencyConventionScanTests`，在 iPhone 17 (27.2) 通過。測試抓到一個錯誤：寫入失敗時仍回報已經存下，已修正。

### 3.2 iOS 的移開、中斷保護與帳本失敗畫面

- 新的畫面 `LedgerFailureView` 先寫好並測試，4.2 才接上 App 取代 `LaunchBlockView`；舊畫面與它的快照不變，4.3 一起刪除。
- 兩個平台的文字改成同名，由 `CrossPlatformTextTest` 比對。「剛才的操作沒有完成」使用新的 `actionUnfinished`，不改舊畫面使用的 `resolutionFailed`：改了要重錄即將刪除的快照。
- 失敗說明每次都由 VoiceOver 朗讀：說明出現或使用者再執行一次處置時朗讀，並先等 0.3 秒。執行期間不顯示說明，所以按下重試時不會再讀一次上次的說明。替代做法是按下就立刻朗讀，沒有採用，因為成功之前會先聽到失敗。
- 讀不懂原因時顯示「這次沒能開啟帳本」並記錄欄位名稱，不說成毀損或不見。
- 驗證：移開、中斷與取消的單元測試 41 個通過；畫面的值與快照 (七種原因的深淺色、英文最大字級) 在 iPhone 17 (27.2) 通過並看過圖片；Android 的文字比對、字串掃描與 Lint 通過，裝置測試已編譯。VoiceOver 實際讀出的內容要等 4.2 接上 App 之後才能確認。

### 3.3 刪除舊版 App 留下的檔案

- 第一次確認帳本可用只記在啟動紀錄，下一次啟動再確認才刪除。確認和「開啟過帳本」寫在同一次寫入；記不下來就不算，不會提早刪除。
- 帳本沒有訂單而保留的標記寫不進去時，新增原因 `RECORD_NOT_WRITTEN`，只提供重試。畫面沿用「這次沒能開啟帳本」的文字：它說明檔案都還在，並請使用者清出空間再試，正是這時要做的事。Android 沒有舊檔案，不會回報這個原因。
- 照片不齊或讀取失敗時，這次不刪除也不標記；已經確認過的次數不取消，之後再確認一次就刪除。
- 帳本只剩照片時也標記保留；檔案毀損但還在時不標記，因為使用者移開它時會標記，重試成功則表示帳本完好。
- 刪除在送出可以使用之後以低優先順序執行。失敗時只記錯誤的 `domain` 與 `code`，不記檔名。
- 驗證：在暫存目錄以真的檔案測試每個情況，包含標記寫不進去、紀錄讀不懂後啟動三次、清除移開的紀錄後標記仍在、一項刪除失敗與名稱相近的檔案；刻意改壞三處規則 (第一次就刪除、忽略標記寫不進去、不標記保留) 時有 6 個測試失敗，還原後全部通過。共用模組與 Android 的啟動測試也通過。
- 守門測試發現之前匯出的查詢函式沒有測試，已補上。`decodeLaunchFailure` 看起來重複，但 `LaunchFailure` 要由 `:bridge` 提到才會匯出給 Swift，所以保留，畫面也改用它。

### 4.1 iOS 測試不再依賴匯入程式

- `:debug-support` 新增 `LedgerContentReader`，一次讀回照片以外的全部內容；任何一種讀不出來就是失敗，不會當成沒有資料。替代做法是訂單、開團與主檔各一個函式，會多三種結果型別，測試卻不需要分開的失敗原因，所以沒有採用。
- 建立空帳本沒有另外加入口，直接使用 2.1 的 `LaunchLedger.create()`：它就是正式的建立方式，再包一層會有兩個做同一件事的入口。
- App 型別和共用模組型別的互轉寫在測試支援 (`SharedContentTestConverter`、`SharedContentTestDecoder`)，不沿用正式程式的 `SharedRecordDecoder` 與 `LegacyRecordConverter`，它們在 4.4 刪除。
- `OrderLedger`、`CampaignLedger` 與 `LookupLedger` 在 4.5 之前仍會匯出，守門測試要求每個匯出的函式都有測試，所以它們的四個測試搬到 `SharedRawLedgerBridgeTests`；匯入與切換的四個測試搬到 `SharedImportBridgeTests`。之後刪除入口時，整個檔案一起刪。
- 測試支援建立的空帳本不再有遷移狀態，所以三個匯入程式的測試改成先開始匯入。
- 仍使用 SwiftData 的測試只剩匯入程式、舊的啟動流程、舊的種子與 `Legacy…Reader` 自己的測試，以及 `LedgerQueryFaultTests` 裡切換的那一個，分別在 4.2 至 4.4 處理。
- 驗證：`:debug-support` 的讀回測試 (每一種內容、資料庫已關閉) 通過；iOS 單元測試在 CI 的範圍內 2235 個通過、1 個略過，原有的測試都還在，另外新增兩個讀回內容的測試。

### 4.2 App 改用新的啟動準備

- 啟動組裝只剩三步：取得共用物件、建立啟動準備、建立視窗共用的物件。啟動準備等啟動設定執行完才開啟帳本，帳本不能使用的原因才送得到 Crashlytics。
- 等待的條件由 `LedgerLaunchPreparer` 的必填參數 `waitUntilReady` 傳入，UI 測試的種子也在這時寫入。替代做法是另外包一層啟動準備，沒有採用：會多一個只轉送的型別，取消也要處理兩次。
- 進入背景時等開啟或移開帳本結束 (`waitUntilIdle`)，等待使用者選擇時不算在工作中。
- 已經有資料庫檔案時不寫入種子，判斷只看檔案在不在：打不開的帳本與移開後的空帳本都要保留。
- Swift 種子測試裡仍適用的檢查搬到 `LedgerSeedLookupsTest` 與 `LedgerSeedCategoryFilterTest`；費用項目與訂單來源逐欄比對常數的測試沒有搬，因為它只是把種子再寫一次。
- 單一組裝入口的掃描移到 `LaunchOwnershipScanTests`，`MigrationOwnershipScanTests` 只留引擎與讀取程式，4.4 一起刪除。
- `LaunchRecoveryUITests` 與 `DataMigrationStatusUITests` 驗證的是舊的匯入流程，預期會失敗而沒有執行，依規劃在 4.3 與 6.1 刪除或改寫。
- 驗證：
  - iOS 單元測試在 CI 的範圍內 2198 個通過、1 個略過；比 4.1 少，因為刪除了舊種子、舊啟動組裝與復原流程的測試。
  - `RootNavigationLaunchUITests` 與 `TelemetryConsentUITests` 在 iPhone 17 (27.2)：7 個通過、1 個略過 (只適用 iPad)；第一次安裝的測試第一次執行時在設定頁捲動逾時，單獨重跑通過，原因還沒有查明，6.1 改 UI 測試時再確認。
  - 在模擬器實際操作：弄壞帳本後出現阻擋畫面，重試會說明沒有完成，確認改用新的帳本後是空的，重新啟動仍是空的，原本的檔案在移開的目錄。
  - 阻擋畫面使用的 25 則文字在 Android 都有同名的資源，`CrossPlatformTextTest` 通過。
  - VoiceOver 實際讀出的內容無法以 UI 自動化確認，仍未驗證。

### 4.3 移除資料遷移頁與舊的阻擋畫面

- 兩個平台都沒有資料遷移頁、重新啟動畫面與它們的導覽、文字、識別碼和測試；共用的啟動 Store 可以使用之後，忽略之後送來的結果。
- 設定頁不再有輸出，`SettingsOutput` 改成沒有實例的型別，和 `AppSessionOutput` 相同。替代做法是連輸出型別一起拿掉，沒有採用：Store 的共同介面需要它。
- 選擇的動作改用 `PendingResolution` 保存，進入背景只上鎖，不清掉確認訊息：回到 App 並解鎖後，使用者仍在原本的步驟。
- `MigrationLaunchPreparer`、`LaunchExplanation`、`LaunchOutcome`、`LaunchProgress` 與 `PersistenceRecoveryService` 提早在這裡刪除：它們只接舊的畫面，4.2 之後沒有人使用。`MigrationEngine` 的狀態還用到 `LegacyDataState`，所以把它搬到引擎的目錄並拿掉共用模組的對映，4.4 一起刪除。
- `LaunchPreparingView` 仍在使用，搬到 `AppSession/`；它和 `LaunchPhaseView` 的快照搬到 `SnapshotLaunchPhaseTests`，基準圖內容沒有改變。
- 刪除 94 則沒有程式引用的文字；`LaunchBlockReason` 的說明文字還有引用，4.4 一起刪除。
- `LaunchRecoveryUITests` 提早在這裡改寫：舊的兩個測試操作已刪除的畫面，留著不能編譯。
- 文件先改和現況矛盾的部分：專案結構、阻擋畫面的表格，以及提到已刪除型別的規則；匯入、切換與換回之前的 build 在 7.1 一起改寫。
- 驗證：
  - `:capabilities`、`:presentation`、`:bridge` 在 JVM 與 iOS 模擬器的測試、KDoc、排版、分層與 Swift 介面檢查通過；Android 單元測試、Lint 與截圖比對通過。
  - iOS 單元測試在 CI 的範圍內執行 2113 個，第一次有 1 個失敗：英文字串的核對清單還列著三則已刪除的文字。移除後只重跑 `LocalizationCatalogTests` (22 個通過)，沒有再跑一次完整範圍。
  - 設定頁的四張基準圖重錄，逐像素比對後差異只有「資料遷移」那一列；阻擋畫面的基準圖沒有改變並通過。
  - `LaunchRecoveryUITests` 與 `TelemetryConsentUITests` 在 iPhone 17 (27.2) 共 7 個通過：移開毀損的帳本後是空的，重新啟動仍是空的。這次沒有出現 4.2 的捲動逾時。


### 4.4 刪除 SwiftData 與匯入程式

- App 與測試都不再匯入 SwiftData：`Core/Persistence`、`Core/Migration`、`App/Migration`、讀取與比對程式、遷移摘要的紀錄，以及只測試它們的檔案全部刪除。
- 和 design 不同的兩處：
  - `ResultCodeReporting` 直接刪除，沒有搬到 `Core/SharedBridge/`：讀取代碼的只有遷移的狀態與紀錄，刪除後沒有人使用。共用模組的代碼仍在 `SharedLedgerError.failed(diagnosticCode:)` 裡。
  - `CurrencyMetadataService.previewValue` 直接回傳排序後的範例幣別，不另外做記憶體內的快取：Preview 只需要這兩個結果，多一個快取型別沒有其他使用者。
- `PersistenceError` 依規格只剩 `fetchFailed` 與 `saveFailed`。
- 只有落盤才需要的內容一起移除：訂單、商品、客戶、費用、付款方式與開團的 `Codable`、自訂的商品編碼，以及沒有人使用的排序、時間與旗標方法。`PaymentMethodFlags`、幣別與列舉的 `Codable` 保留，對照檔仍在使用。
- `PersistedValueShapeTests` 刪除：它守住的是 SwiftData 的落盤格式。幣別代碼的測試移到 `CurrencyCodeTests`；狀態等列舉的字串由寫入共用資料庫再讀回的測試與對照檔涵蓋。
- `FeeItemInfo`、`OrderSourceInfo`、`CampaignReminderLink` 與 `LookupCatalog` 只剩測試準備與讀回帳本時使用，搬到測試的 `Support/`。
- 守門測試：
  - App、單元測試與 UI 測試都不得匯入 SwiftData，包含只匯入一個型別與 SwiftUI 的附加模組。刪除程式之前先執行，如預期失敗並列出現有的檔案；五個違規案例確認每種寫法都會失敗。
  - Feature 不得直接使用的資料庫型別改成 `LaunchLedger` 與幣別快取。`SharedEnvironment` 不列入：建立共用 Store 時一定要用到它，它也不提供帳本的寫入。
  - 「每個功能至多一個資料庫服務」依規格刪除，跨功能引用的檢查保留。
  - 1.2 標為仍適用的兩個掃描在 4.2 已移到 `LaunchOwnershipScanTests`，都還在。
- 刪除 28 則沒有程式引用的文字；`ci.yml`、測試計畫與文件不再提到 `SharedLedgerPerformanceTests`。
- `SharedMigration` 命名空間留到 4.5：`SharedImportBridgeTests` 還在測試那些入口。規則檔與 README 裡 SwiftData 的章節依計畫在 7.1 一起改寫。
- 驗證：
  - iOS 單元測試在 CI 的範圍內 1653 個全部通過；4.3 是 2113 個，少掉的是只測試已刪除程式的案例 (測試函式刪除 464 個、新增 1 個)。
  - Android 的 `CrossPlatformTextTest` 13 個通過：刪除 iOS 文字後，兩個平台仍然對得上。

### 4.5 刪除 `:migration` 模組與它的入口

- 刪除模組本身、`:bridge` 的遷移入口與 `sharedFindingCodes`，以及給 Swift 讀原始帳本的 `OrderLedger`、`CampaignLedger`、`LookupLedger`。`Raw*` 紀錄留下，repository 的比對與測試仍在使用。
- `@LedgerLifecycleApi` 的使用名單只剩 `:debug-support`，以及 `:data` 的 `LaunchLedger.kt`。
- `mapSuccess` 與 `flatMapSuccess` 只剩幣別快取使用，搬進 `CurrencyCache.kt` 並改成私有。
- `:bridge` 的 iOS 入口少了七個取得函式，Swift 介面清單只有刪除、沒有新增，也沒有遷移用的型別。
- UI 測試種子的單元測試改用測試專用的讀取物件；「資料庫沒有開啟時以結果回報失敗」仍由 `SharedLedgerBridgeTests` 驗證。
- `shared/README.md` 與 `shared/CLAUDE.md` 刪除匯入、清空與 `LedgerReset` 的說明；iOS 已經能區分升級失敗與檔案毀損，所以「新增第一個 `.sqm` 之前」的前提也一起刪除。
- 驗證：
  - `:bridge:allTests` 與建置設定的測試共 167 個通過，KDoc、排版、分層與 Swift 介面檢查通過；`:data` 只重跑改到的三個測試類別，通過。
  - Android 的 Debug 建置通過。
  - iOS 單元測試在 CI 的範圍內 1641 個全部通過，比 4.4 少的 12 個是遷移與原始帳本入口的測試。

### 5.1 種子改以帳本有沒有內容判斷，移除 checksum

- `LedgerSeeder` 開啟或建立資料庫後先數筆數，八種紀錄有任何一筆就視為已經放過種子，不再寫入；空的組合每次都會重做一次，結果仍是空的帳本。
- 不再清空寫到一半的種子：整份種子在同一個交易內寫入，中斷時資料庫裡沒有任何紀錄，留下的照片檔由下次啟動的清理處理。
- `LedgerDataset` 與 `DatasetEntity` 移到 `data` 套件，只供寫入種子使用；序列化搬到測試來源集，`repository-scenarios` 以它記錄期望值，格式的說明移到 `fixtures/parity/README.md`。
- `LedgerOrder.sq` 的 `selectPhotos` 保留：啟動時檢查照片檔齊不齊仍要使用。
- `LedgerInspector` 與快照、逐筆雜湊、比對報告一起刪除。iOS 遺失照片的測試改成重新開啟訂單表單，逐張核對照片檔的雜湊，不再經過它。
- 驗證：
  - `repository-scenarios.json` 沒有改變，49 個案例在 Android host 與 iOS 模擬器都通過。
  - `:data` 在 Android host 253 個、iOS 模擬器 262 個通過 (iOS 一次全跑會超過同時開啟的檔案數上限，分組執行)，`:debug-support` 52 個、`:bridge` 76 個通過。
  - Android 的 Debug 建置與裝置測試的編譯通過；iOS 單元測試在 CI 的範圍內 1640 個全部通過，比 4.5 少的 1 個是 `LedgerInspector` 的測試。

### 5.2 帳本資料庫升到第 2 版

- `1.sqm` 只有兩個 `DROP TABLE`；`2.db` 和 `1.db` 的差別只有這兩張表，`1.db` 的 SHA-256 沒有改變。
- `countRecords` 搬到 `LedgerMaintenance.sq`；遷移狀態的型別、讀寫程式與 `clearLedger` 刪除。
- 測試以 `FirstVersionSchema` 建立第 1 版的帳本，再由電腦上的測試確認它的結構和已經發出的 `1.db` 相同；每個平台都能建立第 1 版的檔案，不必把快照帶進裝置。
- 升級後 SQLite 自己的 `sqlite_sequence` 仍在，全新建立的第 2 版沒有它；SQLDelight 的結構比對不看這張表，`verifySqlDelightMigration` 通過。
- 驗證：
  - 每一張資料表都有資料的第 1 版帳本升級後，逐表逐列比對相同，照片檔不變；有一頁毀損時不升級，檔案維持第 1 版；只認得第 1 版的程式開啟第 2 版時回報版本較新，檔案不變。
  - iOS 的啟動準備與 Android 的 App 都以第 1 版的檔案測試升級成功與毀損頁不升級。
  - `:data` 在 Android host 249 個、iOS 模擬器 257 個、Android API 36 與最新版的模擬器各 254 個通過；`:debug-support` 52 個、`:bridge` 76 個通過。
  - Android 的帳本失敗流程與啟動測試在兩個版本的模擬器各 22 個通過；iOS 單元測試在 CI 的範圍內 1642 個全部通過。

### 5.3 共用帳本其他需求的覆核

- 九條需求的每一個情境都指得出測試。新增兩個：收款狀態不是已知的值時讀取失敗並指出訂單編號與欄位；寫入幣別快取時變更序號不變。
- 測試標註改成規格現在的位置：`LedgerWriter` 的五個情境從 `primary-store-switch` 搬到 `shared-ledger-database`，寫入整份帳本、阻擋畫面與 App 鎖定的情境也改用新名稱。
- 只描述舊阻擋流程、已經沒有對應情境的標註刪除，測試本身保留。
- 指向 Android 畫面規格而找不到情境的標註不在這次處理：那些規格屬於還沒有封存的 `15-android-feature-screens`。
- 驗證：`:data` 在 Android host 全部通過，改到的四個測試類別在 iOS 模擬器 27 個通過。

### 6.1 UI 測試不再使用遷移參數

- `LaunchOptions` 移除 `migration` 與 `-BLUITestMigration`；第一次安裝的測試改用 `empty` 種子，它不建立資料庫，走正式的第一次啟動流程。
- `LaunchBlockScreen` 只留實際使用的「改用新的帳本」：「以空白帳本開始」、重試按鈕與文字清單都沒有測試使用。帳本遺失的流程由啟動準備的單元測試涵蓋，並在 8.1 以模擬器實測。
- 驗證 (iPhone 17、27.2)：`LaunchRecoveryUITests`、`TelemetryConsentUITests` 與 `AppLockLoadFailureUITests` 共 9 個測試實際執行並通過，其中包含帳本毀損後移開、重新啟動仍是空的帳本。
- 4.2 時第一次安裝的測試曾在設定頁捲動逾時一次：這次連同上面共執行 4 次都通過，沒有再出現，原因仍不明。
- 從「更多」開啟設定頁時，測試紀錄出現「Invalid frame dimension」的警告，不影響結果。這個 change 沒有改設定頁的版面，8.1 以 432 的版本確認是不是原本就有。
