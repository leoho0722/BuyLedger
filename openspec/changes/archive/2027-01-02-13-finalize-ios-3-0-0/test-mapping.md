# 被刪測試的對照

以 change 12 完成時的測試為基準，逐一對照這個 change 刪除或改名的 748 個測試。使用者 2026-12-27 回覆之後改寫的測試另列在「使用者回覆之後改寫的測試」，不計入統計。「處理」一欄的意思：

- 接手：其他測試驗證同一個行為，寫出測試名稱。
- 改名：同一個測試換了名稱或檔案，期望值有改變時寫在後面。
- 行為不再存在：這個行為隨架構移除，寫出理由。留下的規則由其他測試驗證時，也寫出名稱。

共用模組的測試前面標 Kotlin。沒有標類別的測試名稱，類別和前一個相同；第一個就沒有標時，類別是這一節的標題。

對照檔指 `shared/fixtures/parity/` 的案例檔，由建置時產生的 Kotlin 測試 `<主題>ParityTest.compute_所有案例_和對照檔相同` 逐案例比對，下表寫出接手的案例名稱。`repository-scenarios` 的每個案例會執行一連串寫入，再比對每一步的結果與最後的完整帳本 (包含照片的雜湊)。

沒有測試接手的部分列在最後的「缺口」。

## 統計

| 分組 | 接手 | 改名 | 行為不再存在 | 合計 |
| --- | --- | --- | --- | --- |
| 舊元件的樣式 | 4 | 1 | 3 | 8 |
| 主檔管理的畫面 | 0 | 3 | 0 | 3 |
| App 啟動與共用狀態 | 13 | 16 | 5 | 34 |
| 遷移：匯入、比對與引擎 | 14 | 21 | 31 | 66 |
| 遷移：啟動判斷、切換與復原 | 15 | 31 | 37 | 83 |
| 遷移：寫回、對齊與狀態 | 13 | 11 | 128 | 152 |
| 開團 | 28 | 3 | 2 | 33 |
| 主檔 | 143 | 1 | 13 | 157 |
| 訂單 | 48 | 11 | 11 | 70 |
| 設定、狀態頁與其他 | 10 | 14 | 14 | 38 |
| 守門、對照檔與快照 | 1 | 7 | 3 | 11 |
| 共用模組 | 30 | 30 | 33 | 93 |
| 合計 | 319 | 149 | 280 | 748 |

## 舊元件的樣式

| 測試 | 原本驗證的行為 | 處理 |
| --- | --- | --- |
| `ContrastComplianceTests.onSurface_膠囊文字疊在膠囊底色_對比達文字下限` | 狀態膠囊的文字對比 | 接手：`badgeTone_標記文字疊在標記底色_對比達文字下限`，涵蓋六種色調與四種外觀 |
| `ContrastComplianceTests.onIndicator_計數徽章數字疊在實心底_對比達文字下限` | 實心徽章的數字對比 | 接手：同一個測試的 `.count` |
| `ContrastComplianceTests.onSurface_文字疊在卡片表面_對比達文字下限` | 色調文字疊在卡片上的對比 | 接手：`text_LeoKit文字疊在底色_對比達文字下限` |
| `ContrastComplianceTests.onSurface_開啟提高對比_換成高對比的色值` | 舊色調有高對比色值 | 行為不再存在：LeoKit 0.3.0 沒有高對比色值；提高對比時仍達下限由上面兩個測試驗證 |
| `ContrastComplianceTests.gradientColors_代表色相的頭像漸層_白色縮寫達文字對比下限` | 依姓名產生的底色上，縮寫看得清楚 | 行為不再存在：頭像統一用中性底色，對比由 `text_LeoKit文字疊在底色_對比達文字下限` 驗證 |
| `ContrastComplianceTests.hueValue_兩個不同姓名_色相不同` | 不同客戶的頭像顏色不同 | 行為不再存在：頭像統一用中性底色，旁邊一定有姓名 |
| `SnapshotSharedTests.blTagPill_英文且類別名稱等於本地化鍵_顯示原文` | 使用者輸入的文字等於字串鍵時不翻譯 | 接手：`SnapshotOrdersTests.orderRowView_英文且類別名稱等於本地化鍵_顯示原文` |
| `DesignSystemSourceScanTests.findViolations_從原始分量建構色彩_僅出現在色盤與頭像` | 只有色盤與頭像能從原始分量建立顏色 | 改名：`findViolations_從原始分量建構色彩_僅出現在色盤`，例外只剩色盤 |

## 主檔管理的畫面

編輯主檔的畫面沒有刪除測試，以下只改名：

| 原本的名稱 | 現在的名稱 |
| --- | --- |
| `LookupManagementViewStateTests.init_存檔中的改名表單_欄位逐一對映` | `init_存檔中的編輯表單_欄位逐一對映` |
| `OrderSourceManagementViewStateTests.init_各種讀取結果_決定項目與讀取結果` | `init_各種清單內容_決定項目與讀取結果` |
| `FeeItemManagementViewStateTests.init_各種讀取結果_決定項目與讀取結果` | `init_各種清單內容_決定項目與讀取結果` |

## App 啟動與共用狀態

### `AppCoordinatorSessionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `dataAvailabilityChanged_資料還不能使用_不建立Store` | 改名 | `init_資料還不能使用_不建立Store` |
| `dataAvailabilityChanged_重複通知可以使用_各建立一個Store` | 改名 | `session_可以使用之後狀態再改變_各建立一個Store` |
| `dataAvailabilityChanged_變成不能使用再恢復_關閉後重新建立` | 改名 | `session_變成不能使用再恢復_關閉後重新建立` |

### `AppCoordinatorTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `dataAvailabilityChanged_建立常駐分頁_只有總覽在畫面上` | 改名 | `init_建立常駐分頁_只有總覽在畫面上` |
| `receive_設定頁改變語言_所有視窗都更新` | 改名 | `language_共用狀態改變語言_所有視窗都更新`，語言改由共用的 App 狀態提供 |

### `AppLanguageSettingTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `preferencesChanged_語言改變_換成新的語言` | 接手 | Kotlin `AppSessionStoreTest.send_改變語言_換成新的語言`、`AppCoordinatorTests.language_共用狀態改變語言_所有視窗都更新` |
| `preferencesChanged_其他偏好改變_語言不變` | 接手 | Kotlin `AppSessionStoreTest.send_改變語言_換成新的語言`，先改預設幣別並確認語言不變 |

### `LaunchPersistenceTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_資料庫開得起來_匯入讀取同一個檔案`、`database_容器已有資料_讀到同一份資料` | 接手 | `AppLaunchConfiguratorLegacyStoreTests.makeLegacyStore_有資料庫檔案_匯入時才開啟並讀到資料` |
| `init_資料庫打不開_沒有可以匯入的資料庫` | 接手 | `AppLaunchConfiguratorLegacyStoreTests.makeLegacyStore_資料庫打不開_不能匯入並送出診斷`、`LegacyStoreTests.open_資料庫打不開_記為打不開且不再嘗試` |
| `init_UI測試的記憶體資料庫_視為正常而且沒有檔案` | 行為不再存在 | 沒有指定遷移的 UI 測試不再有 SwiftData，由 `AppPlatformBLUITestTests.prepareLegacyStoreIfNeeded_沒有指定遷移_裝置上沒有SwiftData` 驗證 |
| `init_UI測試的檔案資料庫_匯入讀取測試的檔案` | 接手 | `AppPlatformBLUITestTests.prepareLegacyStoreIfNeeded_指定參考時間_讀到由它推算的測試資料` |

### `LedgerMirroringCompositionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `writeRunner_三種帳本寫入_都寫入共用資料庫並寫回` | 行為不再存在 | 寫入共用資料庫之後不再寫回 SwiftData，由 `WriteBackStoppedTests.perform_退役後新增修改與刪除訂單_不寫入SwiftData` 驗證 |
| `fetch_切換之後讀取_只使用共用資料庫` | 接手 | `LaunchDeciderTests.decide_已經切換或退役_不開啟也不匯入SwiftData`、`MigrationOwnershipScanTests.legacyReaders_App原始碼_只在比對使用` |

### `MigrationAssemblyTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `makeRuntime_準備後要求匯入_依序發布模式並提供筆數` | 改名 | `makeRuntime_第一次啟動_切換後發布模式並提供筆數` |
| `makeRuntime_從主執行緒要求匯入_在背景讀取` | 改名 | `makeRuntime_從主執行緒開始準備_在背景讀取` |

### `AppPlatformBLUITestTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `prepareDatabaseIfNeeded_指定參考時間_資料庫讀到由它推算的測試資料` | 改名 | `prepareLegacyStoreIfNeeded_指定參考時間_讀到由它推算的測試資料` |
| `prepareDatabaseIfNeeded_沒有指定遷移_SwiftData是空的` | 改名 | `prepareLegacyStoreIfNeeded_沒有指定遷移_裝置上沒有SwiftData`，期望值由空的 SwiftData 改成沒有 SwiftData |

### `BLUITestHarnessMigrationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `applyMigrationPolicy_各種啟動_只有指定遷移的UI測試先匯入並比對` | 改名 | `applyMigrationPolicy_各種啟動_只有指定遷移的UI測試先做完收尾` |

### `BLUITestHarnessNormalLaunchTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `prepareDatabaseIfNeeded_沒有UI測試參數_由正式路徑開啟資料庫` | 改名 | `prepareLegacyStoreIfNeeded_沒有UI測試參數_由正式路徑準備` |

### `BLUITestSeedSwitchTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `prepare_沒有指定遷移_直接寫入而不匯入也不比對` | 改名 | `prepare_沒有指定遷移_直接寫入而不匯入也不切換` |

### `AppSessionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `changeScenePhase_主內容可以出現_回到前景才要求比對` | 改名 | `changeScenePhase_每一種階段_回到前景才通知共用模組`，每日比對移除，回到前景只通知共用模組 |
| `changeScenePhase_主內容不能出現_不要求比對` | 改名 | `changeScenePhase_主內容不能出現_仍通知共用模組` |

### `LaunchBlockReasonTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `title_以這台裝置上的資料繼續_只在確定較舊時說成舊資料`、`legacyOrdersTitle_空間不足_不說成舊資料` | 接手 | `legacyOrdersTitle_各種原因_確定較舊時才說成舊資料` |
| `confirmationMessage_可能看不到部分資料的動作_依原因說明後果` | 接手 | `isDestructive_每一種動作_之後看不到現在的資料才警示`、`LaunchBlockTests.confirmationMessage_每一種動作_需要確認時才有說明`、`confirmationMessage_裝置上的各種資料_寫出接下來怎麼開始` |
| `switchAborted_每一種原因_只能重試` | 接手 | `resolutions_每一種阻擋原因_列出可以選擇的動作`，每一種原因的說明由 `switchNotCompleted_每一種原因_各有自己的說明` 驗證 |

### `LaunchBlockTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `resolutions_兩個資料庫都打不開_先復原SwiftData` | 行為不再存在 | 切換後不再開啟 SwiftData，不會有兩個資料庫都打不開的畫面。沒有切換而 SwiftData 打不開時顯示資料庫失敗畫面，由 `SnapshotLaunchBlockTests.launchPhaseView_SwiftData打不開_只顯示失敗畫面` 驗證 |
| `resolutions_狀態檔不能用而SwiftData打不開_只能重試` | 接手 | `resolutions_沒有SwiftData_不列出要用到它的動作` |
| `resolutions_SwiftData正常_由原因決定` | 接手 | `resolutions_有SwiftData_由原因決定` |

### `CampaignListLanguageSwitchTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `preferencesChanged_清單停在失敗畫面_標題與文字換成新的語言` | 改名 | `body_清單停在失敗畫面時換語言_標題與文字換成新的語言` |

### `MoreCoordinatorTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `select_設定頁離開時有等待中的設定變更_送達一次` | 行為不再存在 | 設定直接寫入共用模組，不再通知父層。離開設定頁時的寫入由 Kotlin `SettingsStoreTest.close_修改後立刻離開_仍會寫入` 驗證 |

### `AppSessionStoreFactoryTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `send_確認復原_停在失敗畫面直到要求重新啟動` | 改名 | `send_確認復原_停在阻擋畫面直到要求重新啟動` |
| `send_復原失敗後放棄_說明原因再回到阻擋畫面` | 行為不再存在 | 失敗的原因直接寫在阻擋畫面，其他選項還在，不必先放棄；由 `send_復原失敗後重試_說明原因直到重試` 驗證 |

## 遷移：匯入、比對與引擎

### `MigrationEngineTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `send_匯入中送兩次重新檢查_之後只執行一次` | 改名 | `send_匯入中送兩次重新讀取_之後只執行一次` |
| `send_匯入結束後再要求匯入_不再執行` | 接手 | `send_主內容出現後再要求準備_不再執行`。匯入併入準備帳本的工作，不再是單獨的一種請求 |

### `ComparisonOutcomeTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_疑點與兩邊是否相同_決定結果` | 行為不再存在 | 疑點只給寫回與每日比對使用，一起移除。由差異決定結果的規則由 `LedgerComparisonResultTests.init_依差異的種類_決定結果` 驗證 |
| `sharedOutcome_每一種結果_轉換後再讀出相同` | 接手 | `LedgerComparisonResultTests.sharedOutcome_每一種結果_對應共用模組的同一種` |

### `LedgerComparisonPhotoTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `compare_共用資料庫的照片不同_記下訂單編號` | 改名 | 同名測試搬到 `LedgerComparisonTests` |

### `LedgerDifferenceTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `excludingPhotos_各種差異_只略過訂單的照片欄位` | 行為不再存在 | 只有每日比對會先略過照片。切換一律比對完整內容，照片不同由 `LedgerComparisonTests.compare_共用資料庫的照片不同_記下訂單編號` 驗證 |

### `MigrationComparisonSummaryTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `telemetryValues_訂單不同_只有規定的欄位`、`telemetryValues_每個統計都不同_各自對應自己的鍵`、`telemetryValues_讀不到統計_不列出那些鍵` | 行為不再存在 | 每日比對與它的遠端摘要移除。切換的摘要由 `MigrationSwitchSummaryTests.telemetryValues_切換完成_只有結果筆數與耗時` 驗證 |

### `MigrationComparisonTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `perform_各種疑點與差異_依分類表計數並決定重建` | 接手 | `LedgerComparisonResultTests.init_依差異的種類_決定結果`、`PrimarySwitchTests.perform_兩邊不同_重建後切換`。疑點與計數隨影子期統計移除 |
| `perform_讀取少一筆訂單_記下編號且不重建` | 接手 | `LedgerReadPairTests.readProbe_兩邊內容不同_先讀SwiftData並列出欄位`、`SwitchAbortTests.perform_只有讀取的結果不同_不重建就中止` |
| `perform_讀取的順序不同_不符次數加一且不重建` | 接手 | `SwitchAbortTests.perform_只有讀取的結果不同_不重建就中止`。不符次數隨影子期統計移除 |
| `perform_連續五次比對中斷_重新檢查才再比對`、`perform_比對進行中_狀態檔已計入一次` | 接手 | `SwitchAbortTests.perform_連續中斷五次_重試才切換`，次數在開始之前就寫進狀態檔 |
| `perform_比對時讀不出SwiftData_不重建且恢復許可` | 接手 | `SwitchAbortTests.perform_比對時讀不出SwiftData_不切換` |
| `perform_相同的結果沒有記下_保留疑點` | 接手 | `SwitchAbortTests.perform_記不下比對的結果_不切換` |
| `perform_同一天與跨日的每日比對_一天只比對一次`、`perform_同一天有寫入結果不明_再比對一次` | 行為不再存在 | 每日比對移除，只在切換之前比對一次 |

### `MigrationFormulaCheckTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `perform_每日比對_以同一份快照對照公式且同一天一次`、`run_一筆訂單的獲利不同_記下編號與項目`、`run_同一筆訂單再次不同_只累計次數且不重建`、`perform_使用者要求對照_只對照公式`、`perform_還沒匯入就要求對照_不做事`、`perform_沒有訂單_不計對照次數`、`perform_資料不同而重建_重建後仍對照一次`、`perform_對照進行中_不擋存檔且已計入一次`、`perform_讀不出訂單_不計次數並顯示需要處理` | 行為不再存在 | 兩邊公式的對照移除。公式由共用模組的測試與對照檔驗證 |

### `FormulaComparisonTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `mismatches_各種訂單_兩邊每一項相同`、`mismatches_手算的訂單_兩邊都等於手算的數值`、`mismatches_獲利的捨入不同_只指出訂單編號與獲利`、`mismatches_有無法計算的訂單_指出各自的原因`、`mismatches_沒有訂單_回傳空的結果`、`formulaMismatch_數值不同與缺少項目_逐項列出名稱`、`formulaMismatch_結果相同但順序不同_沒有不同` | 行為不再存在 | 兩邊公式的對照移除。公式由共用模組的測試與對照檔驗證 |

### `MigrationImportFlowTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `perform_全新裝置匯入_先備份再完成匯入` | 改名 | `perform_全新裝置_先備份再匯入並切換` |
| `perform_資料只在記憶體_略過備份並完成匯入` | 改名 | `perform_資料只在記憶體_略過備份並匯入` |
| `perform_匯入完成後的啟動_清掉沒有使用的舊照片` | 改名 | `perform_切換完成後的啟動_清掉沒有使用的舊照片` |
| `perform_連續失敗三次_重新檢查才再匯入` | 改名 | `perform_連續失敗三次_使用者重試才再匯入` |
| `perform_重新檢查仍然失敗_失敗次數重新計算` | 改名 | `perform_重試仍然失敗_失敗次數接著累計`，期望值由重新計算改成接著累計 |
| `perform_連續五次匯入中斷_重新檢查才再匯入` | 改名 | `perform_連續五次匯入中斷_使用者重試才再匯入` |
| `perform_有寫到一半的冷備份_刪掉後重新備份` | 改名 | `perform_有寫到一半的冷備份_重新備份並刪掉` |
| `perform_正在寫冷備份時存檔_不等匯入就返回` | 行為不再存在 | 匯入只在主內容出現之前執行，這時沒有存檔 |

### `MigrationModeTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_兩個資料庫的紀錄_依優先順序決定模式` | 接手 | `LaunchDeciderTests.decide_每一種狀況_回傳對應的下一步` |

### `MigrationMoveAsideTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `perform_已保留三份_重新檢查才再移開` | 改名 | `perform_已保留三份_使用者重試才再移開` |
| `perform_已保留三份而讀不出狀態_重新檢查後下次啟動移開` | 改名 | `perform_已保留三份而讀不出狀態_重試時移開並匯入`，期望值由下次啟動移開改成同一次啟動移開並匯入 |
| `perform_狀態檔遺失且寫不出來_仍然記錄狀態檔遺失` | 改名 | `perform_狀態檔遺失且寫不出來_阻擋並記錄狀態檔遺失`，寫不出狀態檔時改為阻擋 |

### `MigrationPreconditionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `perform_SwiftData沒有正常開啟_不匯入也不建立檔案` | 改名 | `perform_SwiftData沒有正常開啟_不匯入也不建立共用資料庫` |
| `perform_匯入完成後又新增訂單_下次啟動不再匯入` | 改名 | `perform_匯入完成後SwiftData又有新訂單_下次啟動不再匯入` |
| `perform_狀態檔讀不到_恢復後重新檢查才匯入` | 改名 | `perform_狀態檔讀不到_恢復後重試才匯入` |

### `MigrationRebuildTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `perform_共用資料庫少做一步_記下欄位後重建` | 改名 | `perform_共用資料庫少一個欄位_記下欄位後重建並切換` |
| `perform_落地過的裝置不符_就地重建並保留統計` | 改名 | `perform_改回SwiftData之後兩邊不同_就地重建並切換` |
| `perform_保留共用資料庫時比對相同_之後不符就地重建` | 改名 | `perform_要保留共用資料庫而兩邊相同_不移開就切換` |
| `perform_清空之前中斷_下次啟動重新匯入且不再計數` | 改名 | `perform_清空之前中斷_下次啟動重新匯入並切換` |
| `perform_清空之後中斷_下次啟動重新匯入` | 改名 | `perform_清空之後中斷_下次啟動重新匯入並切換` |
| `perform_SwiftData沒有訂單時匯入_不清空共用資料庫` | 改名 | `perform_SwiftData沒有訂單_不清空共用資料庫` |
| `perform_差異沒有記下_不重建並停止重做` | 接手 | `SwitchAbortTests.perform_記不下比對的結果_不切換` |
| `perform_SwiftData沒有訂單_不重建並需要處理` | 接手 | `LedgerComparisonTests.compare_SwiftData沒有訂單而共用資料庫有_不算資料不同`、`EmptyLegacyStoreTests.perform_SwiftData沒有訂單_顯示筆數而不改變資料` |
| `perform_兩邊都沒有訂單_照常匯入與比對` | 接手 | `PrimarySwitchTests.perform_沒有匯入過_匯入後切換` 的 0 筆案例、`EmptyLegacyStoreTests.perform_毀損而兩邊都沒有訂單時重試_移開後切換` |

### `MigrationSuspicionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `perform_上次只寫SwiftData_啟動時比對並重新匯入`、`perform_啟動時有疑點_比對中就讓主內容出現`、`perform_遺失之後有寫入重做成功_仍然比對`、`perform_結果不同後終止_啟動時比對並算不符`、`perform_沒有序號檔_啟動時比對並在過時時重建`、`perform_沒有影子期開始的時間_啟動時補上` | 行為不再存在 | 疑點只給寫回使用，一起移除。還沒切換的裝置每次啟動都會先匯入或比對再切換，由 `PrimarySwitchTests.perform_兩邊不同_重建後切換` 驗證 |

### `LegacyLedgerExporterTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `run_讀出帳本之後存檔_匯入完成後仍有疑點` | 行為不再存在 | 疑點移除，而且匯入只在主內容出現之前執行，沒有同時的寫入 |

### `MirroredPairTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `readProbe_兩個方向_先讀主要來源` | 接手 | `LedgerReadPairTests.readProbe_兩邊內容不同_先讀SwiftData並列出欄位`，方向固定為先讀 SwiftData |

## 遷移：啟動判斷、切換與復原

### `LaunchSelectionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `code_每一件事_還原成同一件事並帶著條件` | 改名 | `LaunchResolutionTests.rawValue_每一種動作_還原成同一種動作並帶著條件` |
| `init_不認得的代碼_沒有結果` | 接手 | `MigrationLaunchPreparerTests.resolve_讀不懂的內容_丟出錯誤且不執行` |
| `allCases_每一種動作_都有例子` | 行為不再存在 | 預期的條件以列出每一種動作的 `switch` 寫成，少一種就無法編譯 |

### `LaunchExplanationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `selections_各種說明_決定可以選的事與狀態頁入口` | 改名 | `resolutions_各種說明_決定可以選的動作與狀態頁入口` |

### `SwitchAbortTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `makeRuntime_切換中止而阻擋_之後的工作都不執行` | 改名 | `makeRuntime_切換中止而阻擋_之後的工作都不改變資料` |

### `EmptyLegacyStoreTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `perform_選擇還原_填回全部資料並以SwiftData為主`、`perform_以共用資料庫為主的版本選擇還原_切換後填回全部資料` | 改名 | `perform_選擇還原_改用共用資料庫而不寫入SwiftData`，還原改用共用資料庫，不再填回 SwiftData |
| `perform_以共用資料庫為主的版本還原途中失敗_下次啟動接著完成` | 接手 | `perform_狀態檔寫不進去_還原沒有開始`，還原只剩一次狀態檔的寫入 |
| `perform_還原到第六筆時終止_下次啟動接著完成` | 接手 | `perform_還原的狀態檔寫入之後終止_下次啟動使用共用資料庫`，還原不再逐筆寫入 SwiftData |
| `perform_裝置時間早於上次寫回_還原記下的時間仍較晚` | 改名 | `perform_裝置時間早於上次改回的時間_還原記下的時間仍較晚` |
| `perform_連續終止後新增訂單再重新檢查_原本的訂單留在移開的目錄` | 改名 | `perform_連續終止後新增訂單再重試_原本的訂單留在移開的目錄` |
| `perform_連續終止後仍沒有訂單而重新檢查_下次啟動由使用者選擇` | 改名 | `perform_連續終止後仍沒有訂單而重試_由使用者選擇` |
| `perform_毀損而沒有訂單時重新檢查_不移開並由使用者選擇` | 改名 | `perform_毀損而沒有訂單時重試_確認後才移開` |
| `perform_毀損而兩邊都沒有訂單時重新檢查_記下移開` | 改名 | `perform_毀損而兩邊都沒有訂單時重試_移開後切換` |
| `perform_毀損而讀不到SwiftData的筆數時重新檢查_不移開` | 改名 | `perform_毀損而讀不到SwiftData的筆數時重試_不移開` |
| `perform_讀不到SwiftData的筆數_不阻擋主內容` | 改名 | `perform_讀不到SwiftData的筆數_阻擋且不改變共用資料庫`，讀不到時改為阻擋 |

### `LandingFailureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `sharedStop_每一種原因_代碼固定且讀得回來`、`init_不認得的代碼_回傳nil` | 行為不再存在 | 把共用資料庫寫回 SwiftData 再以 SwiftData 進入的落地程序移除。換回 2.7.0 時由 2.7.0 自己的程式執行 |

### `LandingInterruptionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `perform_照片寫到一半中斷_下次啟動只寫剩下的並沿用備份`、`perform_刪除訂單之後中斷_完成時的筆數包含之前刪除的`、`perform_第二次寫回刪除訂單之後中斷_筆數不含第一次的`、`perform_照片兩次都找不到_第三次啟動仍指出訂單`、`perform_狀態檔改回之後中斷_下次啟動只補寫落地時間`、`perform_落地時間補寫不進去_仍顯示主內容`、`perform_更新兩次仍然不同_維持共用資料庫為主並阻擋`、`perform_兩次落地都中斷_使用者重試才再執行`、`perform_記不下次數_不改動資料並保留出口`、`perform_狀態檔寫不進去_維持阻擋且重試後完成`、`perform_空間不夠寫冷備份_不開始落地也不計次`、`perform_冷備份已經寫好而空間不夠_沿用後完成` | 行為不再存在 | 落地程序移除。落地到一半再升級由 `SwitchInterruptionTests.perform_寫回到一半再次升級_清除進度並使用共用資料庫` 驗證 |

### `LandingProcedureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `perform_共用資料庫有較新的資料_寫回後才顯示主內容`、`perform_狀態檔不見而共用資料庫沒有寫回過_一樣先寫回`、`perform_裝置時間早於切換時間_落地時間較晚且之後可以重建`、`perform_只有一邊記下切換時間_落地時間仍較晚`、`perform_之前留下寫入的疑點_落地後結清而不再比對`、`perform_共用資料庫的照片檔不見_由SwiftData補回後完成`、`perform_照片在兩邊都找不到_寫回其他差異並指出訂單`、`perform_共用資料庫沒有的訂單_留下紀錄後刪除`、`perform_落地之後_不重新匯入且比對相同` | 行為不再存在 | 落地程序移除。換回 2.7.0 並新增訂單之後再升級由 `RollbackUpgradeTests.perform_退役後換回並新增訂單再升級_重新切換並退役` 驗證 |

### `MigrationLandingSummaryTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `telemetryValues_新增訂單並刪除類別_只有筆數與耗時`、`telemetryValues_照片在兩邊都找不到_帶著已經寫回的筆數`、`init_各種沒有完成的原因_對應到自己的代碼` | 行為不再存在 | 落地程序與它的遠端摘要移除 |

### `LaunchDecisionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `next_以共用資料庫為主的出口_阻擋後重試有下一步` | 改名 | `LaunchDeciderTests.decide_每一種出口_阻擋後重試有下一步` |
| `next_共用資料庫版本的任何狀況_不以SwiftData進入` | 改名 | `LaunchDeciderTests.decide_任何狀況_共用資料庫可以使用而且SwiftData已經退役才進入主內容` |
| `resolutions_落地沒有完成_試過兩次才可以用現有的資料繼續` | 行為不再存在 | 落地的阻擋原因移除 |

### `LaunchPreparationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `perform_SwiftData為主而連續終止三次_之後兩次啟動都不開啟資料庫` | 改名 | `perform_切換前連續終止且不重試_兩次啟動都不開啟資料庫` |
| `perform_共用資料庫為主而連續終止三次_重試後寫回` | 改名 | `perform_切換後連續終止三次_重試進入主內容` |
| `perform_連續終止後以現有的資料繼續_下次啟動才移開` | 改名 | `perform_切換後連續終止而移開_不開啟舊檔並顯示復原畫面`，移開之後由使用者選擇從空白開始或再匯入 |
| `perform_寫不出狀態檔_以裝置上的資料繼續後切換` | 改名 | `perform_寫不出狀態檔_可以寫入之後重試就切換`，寫不出狀態檔時只能重試 |

### `LegacyStoreContinuationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `perform_以現有的資料繼續_備份後移開並重新匯入` | 接手 | `SharedPrimaryRecoveryTests.perform_確認移開_保留原本的檔案並顯示復原畫面`、`RetiredStoreRecoveryTests.perform_選擇再匯入一次_備份後匯入並再次退役` |
| `perform_共用資料庫讀得到時繼續_沿用影子期統計` | 行為不再存在 | 影子期統計移除 |
| `perform_照片找不到時繼續_沿用冷備份並保留更新的資料` | 行為不再存在 | 「照片找不到」的阻擋原因只來自寫回，一起移除 |
| `perform_寫好狀態檔後終止_下次啟動移開而不落地` | 接手 | `SharedPrimaryRecoveryTests.perform_移開途中終止_下次啟動移開後顯示復原畫面` |
| `perform_狀態檔讀不到_繼續後保留原本的檔案` | 接手 | `UnreadableStateFileTests.perform_沒有切換過的狀態檔讀不到_確認後保留共用資料庫並匯入`、`perform_狀態檔與共用資料庫都讀不到_確認後才匯入` |
| `perform_裝置時間早於切換時間_繼續後的時間仍較晚` | 行為不再存在 | 移開共用資料庫時不再寫入改回 SwiftData 的時間，原本的時間保持不變，由 `MigrationStateStoreUpdateTests.beginMoveAside_之前改回過_保留改回的時間` 驗證 |
| `perform_空間不夠寫冷備份_不改變任何檔案` | 接手 | `RetiredStoreRecoveryTests.perform_再匯入而空間不夠_不改變檔案並可以回到復原畫面` |
| `perform_冷備份寫不出來_維持阻擋並說明沒有做成` | 接手 | `RetiredStoreRecoveryTests.perform_再匯入沒有做成_維持復原畫面並可以從空白開始` |

### `LegacyStoreUnavailableTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `perform_SwiftData打不開_存檔只進共用資料庫` | 改名 | `perform_切換後SwiftData讀不出來_照常使用而且不開啟它` |
| `perform_SwiftData恢復正常_對齊之後才繼續寫回` | 行為不再存在 | 切換後不再寫回，也不開啟 SwiftData |
| `perform_兩個資料庫都打不開_只能重試或先復原SwiftData` | 行為不再存在 | 切換後不開啟 SwiftData，不會有這個狀況 |
| `perform_狀態檔讀不出來而SwiftData打不開_只能重試` | 接手 | `UnreadableStateFileTests.perform_狀態檔與共用資料庫都讀不到_確認後才匯入`、`LaunchBlockTests.resolutions_沒有SwiftData_不列出要用到它的動作` |
| `perform_只有共用資料庫恢復後重試_存檔只進共用資料庫且下次先對齊` | 接手 | `SharedLedgerUnavailableTests.perform_放回共用資料庫後重試_顯示主內容` |
| `perform_復原SwiftData之後共用資料庫恢復_對齊而填回訂單` | 行為不再存在 | 切換後不再提供復原 SwiftData |
| `perform_復原SwiftData後以空白的資料繼續_保留兩個原本的資料庫` | 改名 | `perform_復原SwiftData並重新啟動_從空白開始並保留原本的檔案` |

### `MigrationInterruptionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `perform_寫回途中終止_下次啟動得到相同的結果` | 行為不再存在 | 寫回移除 |
| `perform_以舊資料繼續途中終止_SwiftData不變並完成匯入` | 接手 | `SharedPrimaryRecoveryTests.perform_移開途中終止_下次啟動移開後顯示復原畫面`、`RetiredStoreRecoveryTests.perform_選了動作之後終止_下次啟動可以做完` |

### `MigrationLaunchPreparerEngineTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `observe_還沒匯入_匯入完成後更新` | 改名 | `prepare_還沒匯入_匯入並切換後資料可用` |
| `resolve_兩個資料庫都打不開_復原後要求重新啟動` | 改名 | `resolve_SwiftData讀不出來_復原後要求重新啟動` |

### `MigrationLaunchPreparerTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `observe_準備到匯入完成_依序送出結果` | 改名 | `prepare_準備到資料可用_依序送出結果` |
| `observe_主內容可以出現_依模式回報匯入狀態` | 改名 | `prepare_主內容可以出現_回報舊資料的狀況` |
| `resolve_復原失敗後放棄_回到阻擋畫面` | 行為不再存在 | 復原失敗的原因直接寫在阻擋畫面，其他選項還在，不必先放棄；由 `resolve_復原失敗後改選其他動作_不再說明失敗的原因` 驗證 |

### `PrimarySwitchTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `perform_寫回之後再次升級_重新切換並保留訂單` | 接手 | `RollbackUpgradeTests.perform_退役後換回並新增訂單再升級_重新切換並退役` |
| `perform_裝置時間往回調_切換時間仍晚於寫回時間` | 改名 | `perform_裝置時間往回調_切換時間仍晚於改回的時間` |

### `RollbackUpgradeTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `perform_切換後換回再升級_每次啟動的資料都完整` | 改名 | `perform_退役後換回並新增訂單再升級_重新切換並退役` |
| `perform_換回途中終止後升級再換回_自動寫回並另寫備份` | 接手 | `SwitchInterruptionTests.perform_寫回到一半再次升級_清除進度並使用共用資料庫`。寫回由 2.7.0 自己執行 |

### `SharedPrimaryRecoveryTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `perform_連續終止後以舊資料繼續_同一次啟動移開並切換` | 接手 | `LaunchPreparationTests.perform_切換後連續終止而移開_不開啟舊檔並顯示復原畫面` |
| `perform_對齊連續中斷後以舊資料繼續_同一次啟動切換` | 行為不再存在 | 對齊移除，而且開始移開時就把匯入與對齊沒有結束的次數歸零，由 `MigrationStateStoreUpdateTests.beginMoveAside_有沒有結束的次數_改回時才清除` 驗證 |
| `perform_確認以舊資料繼續_保留原本的檔案並重新切換` | 改名 | `perform_確認移開_保留原本的檔案並顯示復原畫面`，移開之後由使用者選擇從空白開始或再匯入 |
| `perform_以舊資料繼續途中終止_下次啟動接著完成` | 改名 | `perform_移開途中終止_下次啟動移開後顯示復原畫面` |

### `SharedStoreUnavailableTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `perform_共用資料庫不能使用_只顯示阻擋畫面` | 接手 | `SharedPrimaryRecoveryTests.perform_共用資料庫不能使用_只顯示阻擋畫面`，兩個測試內容相同 |
| `perform_推斷之後讀得到共用資料庫_保留SwiftData的訂單` | 改名 | `SharedLedgerUnavailableTests.perform_推斷之後讀得到共用資料庫_匯入SwiftData的訂單` |
| `perform_放回共用資料庫後重試_寫回後顯示主內容` | 改名 | `SharedLedgerUnavailableTests.perform_放回共用資料庫後重試_顯示主內容` |

### `SwitchInterruptionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `perform_寫回到一半再次升級_清除進度並先對齊` | 改名 | `perform_寫回到一半再次升級_清除進度並使用共用資料庫` |

## 遷移：寫回、對齊與狀態

### `LedgerPhotoRestorerTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `restorePhotos_照片檔不見與內容毀損_都補回`、`restorePhotos_照片只在其他訂單_從其他訂單補回一次`、`restorePhotos_SwiftData也沒有_記下訂單並補回其他照片`、`restorePhotos_找不到的照片寫不進紀錄_丟出錯誤`、`restorePhotos_照片都正常_不讀取也不記錄`、`restorePhotos_共用資料庫已關閉_丟出錯誤` | 行為不再存在 | 以 SwiftData 補回照片的程式移除。照片檔不見由 Kotlin `LedgerInspectorTest.checkPhotos_照片檔不在_回傳毀損的照片且報告沒有整體的checksum` 指出，讀不到或毀損時不顯示內容由 `OrderPhotoLoaderTests.load_檔案不在_丟出讀不到`、`load_內容不符_丟出毀損` 驗證 |

### `MigrationAlignmentSummaryTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `telemetryValues_對齊三筆且缺一張照片_只有代碼與筆數` | 行為不再存在 | 對齊與它的遠端摘要移除 |

### `ReverseAlignmentTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `align_三種差異_對齊後兩邊的checksum相同`、`align_每一種紀錄都不同_在一次寫入內改成相同`、`align_共用資料庫沒有的紀錄_刪除並留下不含名稱的紀錄`、`align_沒有匯入完成的標記_拒絕且沒有寫入`、`align_只有SwiftData有訂單_拒絕且沒有寫入`、`align_兩邊都沒有訂單_對齊其他紀錄`、`align_兩邊相同_不寫入`、`align_主檔名稱只差Unicode寫法_換成共用資料庫的寫法`、`align_訂單備註只差Unicode寫法_換成共用資料庫的寫法`、`align_SwiftData有編號重複的訂單_只留下一筆`、`align_訂單的照片找不到_只保留那筆訂單的照片`、`align_訂單只有一張照片找不到_其餘的照片照常寫入`、`remainingDifferences_其餘的照片沒有寫入_仍然不同`、`align_兩次刪除同一個位置_各留一筆紀錄`、`align_照片檔的內容毀損_停止且不改動照片`、`align_刪除的紀錄寫不進去_停止且沒有寫入`、`align_找出差異後SwiftData被改動_停止且沒有改寫`、`align_第一次寫入失敗_SwiftData沒有改動`、`align_寫到一半中斷後重做_只寫剩下的差異`、`align_合併過的訂單_新舊兩邊在同一次寫入`、`align_一千筆訂單的照片不同_每次最多寫入50筆` | 行為不再存在 | 對齊移除，沒有程式再以共用資料庫的內容改寫 SwiftData，由 `MigrationOwnershipScanTests.databaseWrites_App原始碼_不寫回訂單開團與主檔` 驗證 |

### `SharedPrimaryAlignmentInterruptionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `perform_前一個版本落地到一半_啟動就對齊並移除落地紀錄` | 接手 | `SwitchInterruptionTests.perform_寫回到一半再次升級_清除進度並使用共用資料庫`，改為清除進度並使用共用資料庫 |
| `perform_寫回之前終止_下次啟動就對齊`、`perform_對齊停在任何一步_下次啟動做完`、`perform_一半的訂單寫入後終止_下次啟動只寫剩下的`、`perform_刪除訂單之後中斷_完成時的筆數包含之前刪除的`、`perform_對齊連續終止五次_重新檢查才再對齊` | 行為不再存在 | 對齊移除。前一個版本留下的紀錄由 `LegacyStoreRetirementRecordTests.perform_之前的版本已經切換_記下退役並清除統計` 驗證 |

### `SharedPrimaryAlignmentTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `perform_照片內容毀損而SwiftData沒有_每天都不備份並記下訂單` | 行為不再存在 | 每日比對移除。照片毀損改由讀取時發現，由 `OrderPhotoLoaderTests.load_內容不符_丟出毀損` 驗證 |
| `perform_寫回失敗_備份後對齊並繼續寫回`、`perform_兩邊相同_一天只比對一次且不備份`、`perform_共用資料庫的照片檔不見_由SwiftData補回`、`perform_照片內容毀損而大小相同_要求比對時由SwiftData補回`、`perform_照片在兩邊都找不到_繼續寫回並記下訂單`、`perform_共用資料庫沒有訂單_拒絕對齊並停止寫回`、`perform_讀不出共用資料庫_停止寫回且不對齊`、`perform_對齊兩次仍然不同_重新檢查才再對齊`、`perform_讀取的順序不同_記下不符但不對齊`、`perform_新增類別而目錄的順序不同_只記下讀取的不符`、`perform_資料與讀取的順序都不同_對齊後記下讀取的不符`、`perform_對齊途中換掉照片_恢復後兩邊相同`、`perform_比對途中換照片與新增訂單_不算不符` | 行為不再存在 | 以共用資料庫為主之後的每日比對、對齊與照片補回都移除 |

### `SharedPrimaryWriteBackTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `saveReminderLink_切換後重新啟動_兩邊都保留到開團刪除` | 接手 | 共用資料庫這一邊由 Kotlin `CampaignRepositoryTest.saveReminderLink_重新開啟資料庫_讀得到識別碼與時間`、`saveReminderLink與removeCampaign_同一個開團有兩筆提醒_更新最早的一筆並全部刪除` 驗證；SwiftData 不再寫入 |
| `makeRuntime_讀到毀損的照片_補回之後讀得到` | 行為不再存在 | 補回移除。毀損的照片不顯示內容，由 `OrderPhotoLoaderTests.load_內容不符_丟出毀損` 驗證 |
| `makeRuntime_讀到兩邊都沒有的照片_只比對一次` | 行為不再存在 | 每日比對移除。照片檔不在時由 `OrderPhotoLoaderTests.load_檔案不在_丟出讀不到` 驗證 |
| `makeRuntime_切換後寫入訂單_照片與內容都寫回`、`makeRuntime_寫回失敗_自動對齊` | 行為不再存在 | 寫回與對齊移除，由 `WriteBackStoppedTests.perform_退役後新增修改與刪除訂單_不寫入SwiftData` 驗證不寫入 SwiftData |

### `LedgerWriteBackIntegrationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `saveOrder_兩條路徑同時儲存同一筆_依提交的順序寫回` | 接手 | Kotlin `LedgerWriterTest.write_同時送出多筆_依到達的順序一次一筆`、Kotlin `OrderBaseCheckTest.saveOrder_兩個存檔同時使用相同的基底_一個成功一個衝突` |
| `createOrder_編號已經存在_不寫回而且序號相同` | 接手 | Kotlin `OrderBaseCheckTest.createOrder_二十個新增同時使用相同的編號_只新增一筆`、Kotlin `LedgerWriterTest.write_被業務規則拒絕_變更序號不變` |
| `createOrder_共用資料庫已經關閉_立刻失敗而且沒有寫回` | 接手 | Kotlin `LedgerWriterTest.write_資料庫已關閉_回報無法使用` |
| `takeSnapshot_等待寫入時取消呼叫端_照樣交出快照並放開鎖` | 接手 | Kotlin `LedgerWriterTest.readAfterWrites_等待途中取消_之後的寫入照常` |
| `createOrder_前一筆寫回還沒返回_立刻返回而寫回排在後面`、`perform_比對期間每50毫秒寫入一筆_相同而且沒有不符`、`createOrder_對齊正在寫入SwiftData_立刻返回並在恢復後寫回`、`send_恢復之後寫回才失敗_引擎閒置時再比對一次`、`createOrder_提交後還沒排入寫回就終止_下次啟動對齊`、`createOrder_寫完SwiftData而序號還沒存檔就終止_下次啟動再確認`、`createOrder_前一筆寫回結果不明_已套用的序號不越過它`、`createOrder_前一筆寫回丟出取消錯誤_下一筆照常寫回`、`removeOrder_新增還沒寫回_不寫入SwiftData而且比對後相同`、`saveOrder_寫回之前照片檔毀損_SwiftData的照片不變並補回檔案`、`applyPaymentMethodEdit_已經寫入而讀不懂結果_仍寫回並要求比對`、`createOrder_共用資料庫寫入失敗後終止_再次啟動不比對`、`createOrder_在排他區段內呼叫_回報誤用`、`createOrder_以SwiftData為主_只寫SwiftData而且切換時重新匯入` | 行為不再存在 | 寫回、疑點與對齊移除，由 `WriteBackStoppedTests.perform_退役後新增修改與刪除訂單_不寫入SwiftData` 驗證不寫入 SwiftData |

### `LedgerWriteCoordinatorTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `write_同時開始多筆_主要來源不交錯且重做的順序相同` | 接手 | Kotlin `LedgerWriterTest.write_同時送出多筆_依到達的順序一次一筆` |
| `takeSnapshot_有寫入還沒完成_等它完成才讀取` | 接手 | Kotlin `LedgerWriterTest.readAfterWrites_前面還有寫入_讀到寫入後的內容` |
| `waitUntilIdle_存檔還沒進入寫入器_等它結束` | 接手 | `LedgerBackgroundTimeTests.request_寫入還沒結束_不等遷移也不歸還` |
| `finishWrite_重做還沒結束_已經返回`、`write_重做永遠不返回_之後的存檔與快照的讀取仍完成`、`write_只寫主要來源_不重做並記錄缺口`、`beginWrite_寫入之前_序號已經存檔`、`finishWrite_沒有寫入_不留下疑點`、`finishWrite_前一筆還沒重做而這筆沒有寫入_已套用的序號不前進`、`startIfTrusted_上次有寫入沒有重做_不開始`、`markUnverified_兩邊原本相同_留下疑點直到比對`、`use_共用資料庫_改變主要來源`、`write_重做結束_疑點與序號檔符合結果`、`resume_取快照後有寫入_恢復後才依序重做`、`takeSnapshot_還沒恢復時再取一次_先重做留在佇列的寫入`、`takeSnapshot_反覆恢復再取快照_每次之後的寫入都留在佇列`、`takeSnapshot_讀取失敗_許可不變`、`resume_快照之後才出現不同_疑點保留`、`stop_佇列還有寫入_丟棄並記錄缺口`、`stop_重做中的寫入還沒結束_等它結束才返回`、`init_上次還沒重做就終止_視為有寫入沒有重做`、`resume_遺失一筆後又套用一筆_再次啟動仍看得出遺失`、`startOutside_在排他區段內啟動_不算在區段內執行`、`requireOutside_在排他區段內呼叫控制方法_回報誤用`、`waitUntilIdle_在排他區段內而有進行中的存檔_先回報誤用` | 行為不再存在 | 管理寫回順序、許可與排他區段的協調者移除。共用模組只有一條寫入佇列 |

### `MirrorSequenceTrackerTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `suspicion_走過所有先後與終止_每一步都符合規則`、`init_不能確定兩邊相同_視為有缺口` | 行為不再存在 | 序號不再寫入。之前的版本留下的序號只用來判斷資料日期，由 `LegacyStoreLagTests.init_之前的版本留下的紀錄_依序判斷原因` 驗證 |

### `SerialWorkQueueTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `append_前一件還沒做完_依加入的順序執行`、`suspend_之後加入的工作_恢復後才執行`、`removeAll_有執行中的工作_只丟棄還沒開始的`、`append_加入的人已取消_工作照樣執行` | 行為不再存在 | 寫回的佇列移除 |

### `PendingWorkCounterTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `waitUntilIdle_沒有工作_立刻返回` | 接手 | `LedgerBackgroundTimeTests.request_沒有遷移物件_寫入結束後才歸還` |
| `waitUntilIdle_還有工作_等到最後一件結束` | 接手 | `LedgerBackgroundTimeTests.request_寫入還沒結束_不等遷移也不歸還`、Kotlin `StoreTest.waitForCommits_寫入結果啟動第二個寫入_等到第二個結束` |

### `ShadowStatisticsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `elapsedDays_各種經過時間_只算整天`、`elapsedDays_還沒開始_沒有天數` | 行為不再存在 | 影子期天數的統計移除 |

### `SharedLedgerAccessTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `markers_各種開啟結果_判斷是否開啟與能否使用` | 改名 | `markers_各種開啟結果_對應到推斷用的紀錄` |

### `SharedLedgerRecordWriteTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `recordWrite_三種結果_計入次數並只記下不同與不明` | 行為不再存在 | 影子期寫入次數的統計移除 |

### `SharedLedgerStatusTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_記錄過切換與寫回_時間對應到各自的欄位` | 改名 | `init_記錄過切換改回與退役_時間對應到各自的欄位` |
| `init_記錄過寫回的結果_內容對應到各自的欄位` | 改名 | `init_之前的版本留下比對與寫回的紀錄_內容對應到各自的欄位` |
| `init_記錄過切換後的對齊_內容對應到各自的欄位` | 行為不再存在 | 對齊的統計不再讀取 |

### `SharedLedgerPerformanceTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `testFetchOrders_千筆訂單_耗時不超過SwiftData兩倍` | 行為不再存在 | 畫面不再讀取 SwiftData，沒有比較的對象 |
| `testDailyComparison_兩邊相同_寫入等待不超過一秒` | 行為不再存在 | 每日比對移除 |
| `testAlignment_全部訂單都不同_更新後兩邊相同` | 行為不再存在 | 對齊移除 |

### `MigrationStateStoreSequenceTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `recordWriteIntent_沒有序號檔_另一個序號為0`、`recordSecondaryResult_已有序號與不符_只更新收到的內容` | 行為不再存在 | 不再寫入序號 |
| `recordWriteIntent_含不認得的欄位_原樣保留` | 改名 | `recordUnfinishedLaunch_含不認得的欄位_原樣保留` |
| `recordWriteIntent_寫檔失敗_序號保持原值` | 改名 | `recordUnfinishedLaunch_寫檔失敗_內容保持原值` |
| `recordSwitch_與序號並行更新_兩邊都不遺失` | 改名 | `recordImportStart_與序號檔並行更新_兩邊都不遺失` |

### `MigrationStateStoreUpdateTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `recordLaunchOnSwiftData_版號不同_寫入目前版號`、`recordLaunchOnSwiftData_版號相同_不寫檔`、`recordLaunchOnSwiftData_共用資料庫為主_不改寫檔案` | 行為不再存在 | 以 SwiftData 進入主內容的紀錄移除 |
| `recordLanding_共用資料庫為主_一次寫檔改回SwiftData` | 行為不再存在 | 落地程序移除。改回 SwiftData 的紀錄只剩移開共用資料庫，由 `beginMoveAside_使用者確認_記下目錄並改回SwiftData` 驗證 |
| `beginMoveAside_帶寫回時間_記下目錄與時間並改回SwiftData` | 改名 | `beginMoveAside_使用者確認_記下目錄並改回SwiftData`，移開時不再寫入改回的時間 |
| `beginMoveAside_有沒有結束的次數_只清除對齊的次數` | 改名 | `beginMoveAside_有沒有結束的次數_改回時才清除` |
| `beginMoveAside_沒有寫回時間_保留原本的寫回時間` | 改名 | `beginMoveAside_之前改回過_保留改回的時間` |
| `beginMoveAside_共用資料庫為主而沒有寫回時間_拒絕且不改寫檔案` | 改名 | `beginMoveAside_共用資料庫為主而沒有確認_拒絕且不改寫檔案` |

### `PersistedValueShapeTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `rawValue_比對結果與紀錄種類_等於落盤字面值集合` | 改名 | `rawValue_紀錄種類_等於落盤字面值集合`。比對結果的代碼改由 Kotlin `PrimarySwitchJournalTest.recordComparison_各種結果_記下結果與差異並只在資料不同時標記待重建` 驗證 |

### `SharedLedgerErrorTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_寫入回報的失敗_分辨有沒有寫入` | 行為不再存在 | Swift 不再寫入帳本，不需要分辨失敗時有沒有寫入。共用模組直接回傳結果，由 Kotlin `LedgerWriterTest.write_交易丟出例外_回報失敗而且下一筆照常寫入` 驗證 |

### `SharedPhotoStagingTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `withFiles_兩筆訂單的照片_執行後刪除全部檔案`、`withFiles_操作失敗_刪除檔案並丟出原本的錯誤`、`withFiles_暫存目錄不在_不執行操作` | 行為不再存在 | 只有 Swift 的寫入流程使用。畫面的暫存檔由 `StagedPhotoWriterTests.stage_兩張照片_正規化並依順序寫入`、`stage_暫存目錄不存在_算成失敗`、`discard_混入已存檔的照片_只刪除暫存檔` 驗證，寫入後的清理由 Kotlin `PhotoStorageTest.write_寫入列失敗_暫存檔留在原處可以再試一次` 驗證 |

### `SharedWriteRunnerTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `run_呼叫端已取消_照樣做完並交回結果` | 接手 | Kotlin `LedgerWriterTest.write_等待途中取消呼叫端_仍寫入一次並收到結果` |
| `run_操作失敗_只有結果不明時先確認再返回` | 接手 | Kotlin `LedgerWriterTest.write_交易丟出例外_回報失敗而且下一筆照常寫入`，共用模組直接回傳有沒有寫入，不再有結果不明 |
| `writeWithLatestBase_第一次基底不同_再寫一次`、`writeWithLatestBase_兩次基底都不同_回報內容已經改過` | 行為不再存在 | 畫面以開啟時的內容當基底，不同時回報衝突，不再自動重寫，由 Kotlin `OrderBaseCheckTest.saveOrder_基底有一個欄位不同_回報衝突且不寫入` 驗證 |

### `LedgerWriterBridgeTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `attachWriteBack_成功拒絕與失敗_掛勾收到序號與結果`、`write_還沒接上掛勾_寫入失敗而且資料庫不變`、`attachWriteBack_已經接上_維持第一個掛勾`、`runExclusive_工作丟出錯誤_等待中的寫入照常完成` | 行為不再存在 | 寫回的掛勾與排他區段移除 |

### `CampaignWriteBackTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `replay_每一種寫入_SwiftData和共用資料庫相同`、`replay_刪除時行事曆事件不同_記為不同`、`replay_狀態讀不懂_結果不明而且SwiftData不變` | 行為不再存在 | 寫回移除 |

### `LookupWriteBackTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `replay_每一種寫入_SwiftData和共用資料庫相同`、`replay_SwiftData沒有寫入_記為不同`、`replay_預設值讀不懂_結果不明而且SwiftData不變` | 行為不再存在 | 寫回移除 |

### `OrderWriteBackTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `replay_每一種寫入_SwiftData和共用資料庫相同`、`replay_只改一個欄位_整筆相同而且照片不變`、`replay_批次更新兩筆狀態_全部套用而且照片不變`、`replay_照片檔讀不出來_結果不明而且SwiftData不變`、`replay_編號已存在_記為不同`、`replay_金額讀不懂_結果不明而且整批不寫入` | 行為不再存在 | 寫回移除 |

## 開團

### `CampaignServiceDecodingTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `fetchCampaigns_狀態無法解碼_保留四個診斷欄位`、`fetchCampaigns_合法狀態原始值_還原相同領域值` | 改名 | 同名測試搬到 `LegacyCampaignReaderTests` |

### `CampaignServiceDeleteFailureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `removeCampaign_交易儲存失敗_保留開團訂單與提醒` | 接手 | Kotlin `CampaignRepositoryTest.removeCampaign_刪除提醒失敗_開團與訂單都不變` |

### `CampaignServiceDeleteTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `removeCampaign_有訂單名稱與提醒連結_一併移除並回傳事件識別值` | 接手 | 對照檔 `repository-scenarios` 的 `removing a campaign` |
| `removeCampaign_沒有提醒連結_回傳空值` | 接手 | 對照檔 `repository-scenarios` 的 `removing one of two same named campaigns` |
| `removeCampaign_識別值不存在_保留訂單` | 接手 | Kotlin `CampaignBaseCheckTest.removeCampaign_開團不存在_不寫入` |

### `CampaignServiceRemindersTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `saveReminderLink_新的開團識別值_新增提醒連結`、`saveReminderLink_開團識別值相同_覆寫原連結`、`saveReminderLink_開團識別值不同_新增另一筆連結`、`removeReminderLink_指定識別值_只移除相符連結`、`removeReminderLink_識別值不存在_保留既有連結` | 接手 | 對照檔 `repository-scenarios` 的 `campaign reminders` |

### `CampaignServiceRenameTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `renameCampaign_陣列含重複舊名稱_替換每個相符項目` | 接手 | 對照檔 `order-mutation` 的 `rename category that appears twice`，類別與開團共用同一個改名函式，以及對照檔 `order-mutation` 的 `rename campaign` |
| `renameCampaign_目標名稱為空白_開團更新但訂單保留舊名稱`、`renameCampaign_目標名稱未變_開團更新但訂單保留舊名稱` | 接手 | 對照檔 `repository-scenarios` 的 `renaming a campaign without a new name` |
| `renameCampaign_改寫開團名稱_訂單照片保持不變` | 接手 | 對照檔 `repository-scenarios` 的 `renaming a payment method` 比對照片雜湊，開團與主檔改名用同一個函式改寫訂單 |
| `renameCampaign_改名成功_一次交易同時更新開團與訂單` | 接手 | 對照檔 `repository-scenarios` 的 `renaming a campaign`、Kotlin `WriteFunctionsTest.write_每個寫入函式成功_變更序號各前進一次` |
| `renameCampaign_儲存失敗_開團與訂單皆維持舊名稱` | 接手 | Kotlin `CampaignRepositoryTest.renameCampaign_改寫訂單失敗_開團與訂單都是舊名稱` |

### `CampaignServiceSaveFailureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `saveCampaign_儲存失敗_丟出儲存錯誤並保留原有開團` | 接手 | Kotlin `LedgerWriterTest.write_交易丟出例外_回報失敗而且下一筆照常寫入`、Kotlin `CampaignRepositoryTest.renameCampaign_改寫訂單失敗_開團與訂單都是舊名稱`，所有寫入共用同一個交易復原 |

### `CampaignServiceTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `fetchCampaigns_全新資料庫_回傳空陣列` | 改名 | 同名測試搬到 `LegacyCampaignReaderTests` |
| `fetchCampaigns_多筆開團_依開團日期由新到舊排序`、`fetchCampaigns_開團日期相同_依編號排列` | 接手 | `LegacyCampaignReaderTests.fetchCampaigns_日期不同與相同_依日期再依編號排列` |
| `saveCampaign_開團識別值相同_更新既有開團`、`saveCampaign_結單與結算日期_往返後保留原日期` | 接手 | 對照檔 `repository-scenarios` 的 `saving campaigns`、Kotlin `CampaignLedgerTest.fetchCampaigns_日期有值與沒有值_讀出寫入的內容` |
| `removeCampaign_識別值相符_刪除開團` | 接手 | 對照檔 `repository-scenarios` 的 `removing a campaign` |
| `renameCampaign_訂單更新儲存失敗後_改名不帶入失敗欄位` | 行為不再存在 | SwiftData 的 context 殘留只發生在 SwiftData 的寫入，由 `BuyLedgerDatabaseWriteFailuresTests.write_前次交易失敗_後續不帶入未儲存模型` 驗證。共用資料庫以交易復原，由 Kotlin `CampaignRepositoryTest.renameCampaign_改寫訂單失敗_開團與訂單都是舊名稱` 驗證 |

### `SharedCampaignLedgerTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `saveCampaign_新增與更新_讀回相同的內容` | 接手 | 對照檔 `repository-scenarios` 的 `saving campaigns`、`SharedLedgerBridgeTests.campaignLedger_已有開團與提醒_讀回相同的內容` |
| `renameCampaign_訂單使用舊名稱_一起更新` | 接手 | 對照檔 `repository-scenarios` 的 `renaming a campaign` |
| `removeCampaign_有提醒的開團_交回行事曆事件並清理訂單` | 接手 | 對照檔 `repository-scenarios` 的 `removing a campaign` |
| `saveReminderLink_新增更新與刪除_讀回目前的提醒` | 接手 | 對照檔 `repository-scenarios` 的 `campaign reminders` |
| `renameCampaign_呼叫之間已經改名_以目前的內容當基底` | 行為不再存在 | 畫面以開啟時的內容當基底，不同時回報衝突，不再改用目前的內容重寫，由 Kotlin `CampaignBaseCheckTest.saveCampaign與renameCampaign_基底有一個欄位不同_回報衝突且不寫入` 驗證 |
| `renameCampaign_開團已經不存在_回報寫入失敗` | 接手 | Kotlin `CampaignBaseCheckTest.saveCampaign與renameCampaign_開團已刪除_回報衝突且不新增`，改為回報衝突 |
| `saveCampaign_所在的工作被取消_照樣寫完` | 接手 | Kotlin `LedgerWriterTest.write_等待途中取消呼叫端_仍寫入一次並收到結果` |
| `service_資料庫沒有開啟_回報無法使用` | 接手 | Kotlin `CampaignLedgerTest.fetchCampaigns與fetchReminderLinks_資料庫已關閉_都回報資料庫無法使用`、Kotlin `LedgerWriterTest.write_資料庫已關閉_回報無法使用` |

## 主檔

### `OrderSourceInfoFeeItemReferencesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `renamingFeeItem_只有舊名稱在自身費用_改成新名稱且位置與數值不變`、`renamingFeeItem_多個組合都有舊名稱_各自改成新名稱`、`renamingFeeItem_舊名與新名分屬不同付款方式_兩個組合都保留` | 接手 | Kotlin `OrderSourceEditingTest.renamingFeeItem_同一處沒有新名稱_改名且位置與數值不變` |
| `renamingFeeItem_同一清單並存_保留既有名稱的位置與數值`、`renamingFeeItem_自身費用有舊名稱且組合有新名稱_保留組合的並移除自身的`、`renamingFeeItem_自身費用有新名稱且組合有舊名稱_保留自身的並移除組合的` | 接手 | Kotlin `OrderSourceEditingTest.renamingFeeItem_已有新名稱_保留新名稱的位置與數值` |
| `renamingFeeItem_沒有引用舊名稱_原樣回傳` | 接手 | Kotlin `OrderSourceEditingTest.renamingFeeItem_同一處沒有新名稱_改名且位置與數值不變` |
| `removingFeeItem_自身費用與多個組合都有該名稱_全部移除且接受的付款方式保留`、`removingFeeItem_沒有引用_原樣回傳` | 接手 | Kotlin `OrderSourceEditingTest.removingFeeItem_自身與付款方式都有_全部移除且付款方式保留` |

### `OrderSourceInfoMergingTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `merging_兩邊都有設定_取聯集且衝突以既有名稱為準`、`merging_兩邊接受同一付款方式_費用逐筆聯集`、`merging_兩邊項目不同_既有項目維持原順序且新增項目接在後面`、`merging_同一費用項目跨位置_保留既有名稱那邊的位置與數值`、`merging_既有與被併入的不同組合各有同一費用項目_兩邊都保留`、`merging_被併入的沒有設定_回傳既有名稱那筆` | 接手 | Kotlin `OrderSourceEditingTest.merging_兩個訂單來源的設定_以既有的為準並補上沒有的` |

### `OrderSourceInfoPaymentMethodReferencesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `renamingPaymentMethod_只有舊名稱在接受清單_改成新名稱且費用與位置不變`、`renamingPaymentMethod_舊名稱在前且新名稱已存在_保留既有名稱的費用並移除舊名稱`、`renamingPaymentMethod_新名稱在前且舊名稱在後_保留既有名稱的費用並移除舊名稱`、`renamingPaymentMethod_沒有接受舊名稱_原樣回傳` | 接手 | Kotlin `OrderSourceEditingTest.renamingPaymentMethod_有無新名稱_改名或移除舊名稱` |
| `removingPaymentMethod_接受清單有該付款方式_移除該筆且其他保留`、`removingPaymentMethod_沒有接受該付款方式_原樣回傳` | 接手 | Kotlin `OrderSourceEditingTest.removingPaymentMethod_接受多個付款方式_只移除指定的` |

### `FeeItemRulesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `violation_名稱與數值都不合法_優先回傳空白名稱` | 接手 | Kotlin `FeeItemRulesTest.violation_名稱與數值都不合法_優先回傳空白名稱` |
| `violation_名稱與值依計算方式檢查_回傳第一個違規或nil` | 接手 | Kotlin `FeeItemRulesTest.violation_名稱與值依計算方式檢查_回傳第一個違規或null` |
| `orderSourcesBlockingCalculationChange_自身費用引用_列出引用的訂單來源` | 接手 | Kotlin `FeeItemRulesTest.orderSourcesBlockingCalculationChange_自身費用引用_列出引用的訂單來源` |
| `orderSourcesBlockingCalculationChange_組合引用且多個來源_依名稱排序` | 接手 | Kotlin `FeeItemRulesTest.orderSourcesBlockingCalculationChange_組合引用且多個來源_依名稱排序` |
| `orderSourcesBlockingCalculationChange_算法未變_回傳空陣列` | 接手 | Kotlin `FeeItemRulesTest.orderSourcesBlockingCalculationChange_算法未變_回傳空清單` |
| `orderSourcesBlockingCalculationChange_沒有來源引用_回傳空陣列` | 接手 | Kotlin `FeeItemRulesTest.orderSourcesBlockingCalculationChange_沒有來源引用_回傳空清單` |
| `mergeBlockers_被改名那筆被引用且送出算法不同於已存_列出引用的訂單來源` | 接手 | Kotlin `FeeItemRulesTest.mergeBlockers_被改名那筆被引用且送出算法不同於已存_列出引用的訂單來源` |
| `mergeBlockers_既有名稱被引用且送出算法與它不同_列出引用的訂單來源` | 接手 | Kotlin `FeeItemRulesTest.mergeBlockers_既有名稱被引用且送出算法與它不同_列出引用的訂單來源` |
| `mergeBlockers_被改名那筆被引用且兩邊算法不同_列出引用被改名那筆的訂單來源` | 接手 | Kotlin `FeeItemRulesTest.mergeBlockers_被改名那筆被引用且兩邊算法不同_列出引用被改名那筆的訂單來源` |
| `mergeBlockers_兩邊都被引用且算法不同_列出全部引用者且不重複` | 接手 | Kotlin `FeeItemRulesTest.mergeBlockers_兩邊都被引用且算法不同_列出全部引用者且不重複` |
| `mergeBlockers_算法都相同_回傳空陣列` | 接手 | Kotlin `FeeItemRulesTest.mergeBlockers_算法都相同_回傳空清單` |
| `mergeBlockers_算法不同但沒有被引用_回傳空陣列` | 接手 | Kotlin `FeeItemRulesTest.mergeBlockers_算法不同但沒有被引用_回傳空清單` |

### `LookupCatalogTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `paymentMethodFlags_重複名稱_採用第一筆的旗標` | 接手 | Kotlin `LookupCatalogTest.paymentMethodFlags_重複名稱_採用第一筆的旗標` |
| `replaceItems_指定種類_只更新該種類`、`replaceItems_費用項目_只更新費用項目清單`、`replaceItems_訂單來源_連同費用與接受的付款方式一起替換` | 行為不再存在 | 替換 Swift 目錄的函式沒有使用者，一起移除。畫面的主檔由共用模組重新讀取 |

### `LookupItemRenameTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `normalizedNewName_新名稱含前後空白_回傳去除空白後的名稱` | 接手 | Kotlin `LookupItemRenameTest.normalizedNewName_新名稱含前後空白_回傳去除空白後的名稱` |
| `normalizedNewName_新名稱為空白_回傳nil` | 接手 | Kotlin `LookupItemRenameTest.normalizedNewName_新名稱為空白_回傳null` |
| `normalizedNewName_去除空白後與舊名稱相同_回傳nil` | 接手 | Kotlin `LookupItemRenameTest.normalizedNewName_去除空白後與舊名稱相同_回傳null` |

### `LookupServiceCatalogResultTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `addItem_新增類別_回傳完整目錄且等於另一次讀取`、`addItem_已有費用項目與訂單來源設定_回傳含五種資料的完整目錄且等於另一次讀取` | 接手 | 對照檔 `repository-scenarios` 的 `adding names`，每次寫入都比對回傳的完整目錄 |
| `removeItem_刪除類別_回傳完整目錄且等於另一次讀取` | 接手 | 對照檔 `repository-scenarios` 的 `removing names used by orders` |
| `renameItem_新名稱與原名稱相同_回傳nil` | 接手 | 對照檔 `repository-scenarios` 的 `renaming a category without a new name` |
| `applyPaymentMethodEdit_改名並改旗標_回傳訂單與完整目錄且目錄等於另一次讀取` | 接手 | 對照檔 `repository-scenarios` 的 `renaming a payment method`、`merging payment methods` |
| `addItem_交易結尾讀取目錄失敗_丟出查詢失敗且主檔不變` | 接手 | Kotlin `LookupRepositoryTest.addItem_寫入後讀不出全部主檔_復原並回傳失敗` |
| `fetchCatalog_五種主檔都有資料_讀回費用項目與訂單來源設定` | 接手 | `LegacyLookupReaderTests.fetchCatalog_五種主檔都有資料_讀回全部內容`、對照檔 `repository-scenarios` 的 `reading the catalog` |

### `LookupServiceFeeItemCascadeTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `updateFeeItem_改名成不存在的名稱_訂單費用與訂單來源設定都改用新名稱`、`updateFeeItem_改名成已刪除的名稱_訂單上的同名費用合成一筆` | 接手 | 對照檔 `repository-scenarios` 的 `renaming a fee item` |
| `updateFeeItem_改名後儲存失敗_費用項目設定與訂單都維持原名稱` | 接手 | Kotlin `LookupRepositoryTest.updateFeeItem_改寫訂單失敗_費用項目訂單來源與訂單都不變` |
| `updateFeeItem_改名_只回傳費用清單有變的訂單` | 接手 | 對照檔 `repository-scenarios` 的 `renaming a fee item`、Kotlin `LookupRepositoryTest.updateFeeItem_一筆訂單有兩筆只差寫法的費用_只回傳這筆訂單一次` |
| `removeFeeItem_刪除被引用的費用項目_訂單來源設定移除引用且訂單保留費用` | 接手 | 對照檔 `repository-scenarios` 的 `removing a fee item` |
| `updateFeeItem_撞名且政策為拒絕_回傳名稱已存在且全部不變` | 接手 | 對照檔 `repository-scenarios` 的 `renaming a fee item to a used name` |
| `updateFeeItem_合併並保留既有設定_訂單來源保留既有名稱的位置與數值`、`updateFeeItem_合併時同一清單並存_保留既有名稱的數值` | 接手 | 對照檔 `repository-scenarios` 的 `merging fee items keeping the existing` |
| `updateFeeItem_合併並改用新設定_留下送出的設定` | 接手 | 對照檔 `repository-scenarios` 的 `merging fee items using the edited` |
| `updateFeeItem_合併時兩邊算法不同且被引用_拒絕並列出引用的訂單來源且全部不變`、`updateFeeItem_合併時送出的算法與被引用的既有項目不同_拒絕並列出引用的訂單來源`、`updateFeeItem_既有名稱被引用且送出改算法並改用新設定_拒絕並列出引用的訂單來源` | 接手 | 對照檔 `repository-scenarios` 的 `merging different calculations`、Kotlin `FeeItemRulesTest.mergeBlockers_既有名稱被引用且送出算法與它不同_列出引用的訂單來源` |
| `updateFeeItem_原項目已不存在且既有算法被引用_拒絕合併且資料不變` | 行為不再存在 | 原項目不在時先回報衝突，不再進行合併的檢查，由 Kotlin `LookupBaseCheckTest.updateFeeItem與其他更新_項目已刪除_回報衝突且不新增` 驗證 |
| `updateFeeItem_被改名那筆被引用且送出的算法改成與既有相同_拒絕並列出引用的訂單來源` | 接手 | 對照檔 `repository-scenarios` 的 `changing a used calculation`、Kotlin `FeeItemRulesTest.mergeBlockers_被改名那筆被引用且送出算法不同於已存_列出引用的訂單來源` |
| `updateFeeItem_合併費用項目_訂單上的同名費用依範例表合成` | 接手 | 對照檔 `order-mutation` 的 `rename fee item into an earlier one`、`rename fee item into a later one`、`rename fee item into one with another calculation`、`rename fee item into one that rounds` |

### `LookupServiceFeeItemsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `addFeeItem_新增固定金額包材費_清單含固定金額三十且自動帶入新訂單`、`addFeeItem_新增國外刷卡基準的比例費用_存入比例基準尾數與自動帶入` | 接手 | Kotlin `LookupRepositoryTest.addFeeItem_固定金額與外幣刷卡的比例_讀回相同的設定` |
| `addFeeItem_名稱含前後空白與換行_修剪名稱且其他欄位不變`、`addFeeItem_名稱已被使用_回傳名稱已存在且既有項目不變` | 接手 | 對照檔 `repository-scenarios` 的 `adding fee items` |
| `addFeeItem_值不合法_回傳違規原因且不寫入` | 接手 | 對照檔 `repository-scenarios` 的 `adding invalid fee items` |
| `removeFeeItem_刪除費用項目_回傳完整目錄且等於另一次讀取` | 接手 | 對照檔 `repository-scenarios` 的 `removing a fee item` |
| `updateFeeItem_名稱不變_寫入編輯後的設定`、`updateFeeItem_未被引用時改算法_寫入新的計算方式`、`updateFeeItem_編輯後的值不合法_回傳違規原因且主檔不變` | 接手 | 對照檔 `repository-scenarios` 的 `updating a fee item in place` |
| `updateFeeItem_被訂單來源引用時改算法_拒絕並回傳引用的訂單來源且主檔不變`、`updateFeeItem_多個訂單來源引用_依名稱排序列出全部引用者` | 接手 | 對照檔 `repository-scenarios` 的 `changing a used calculation` |
| `fetchCatalog_費用項目寫入順序不同_依名稱自然排序` | 接手 | `LegacyLookupReaderTests.fetchCatalog_名稱含數字_依自然語言順序排序`、對照檔 `repository-scenarios` 的 `reading the catalog` |

### `LookupServiceOrderSourceCascadeTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `updateOrderSource_改名成不存在的名稱_保留設定且訂單改引用新名稱` | 接手 | 對照檔 `repository-scenarios` 的 `renaming an order source` |
| `updateOrderSource_改名_訂單照片與其他欄位保持不變` | 接手 | 對照檔 `repository-scenarios` 的 `renaming an order source`、`renaming a payment method`，後者比對照片雜湊，主檔改名用同一個函式改寫訂單 |
| `updateOrderSource_名稱為空白_拒絕並保留原主檔與訂單`、`updateOrderSource_撞名且政策為拒絕_回傳名稱已存在且全部不變` | 接手 | 對照檔 `repository-scenarios` 的 `refusing an order source name` |
| `updateOrderSource_名稱未變_只寫入設定且訂單與照片不變` | 接手 | 對照檔 `repository-scenarios` 的 `updating an order source in place` |
| `updateOrderSource_改名且有兩筆同名記錄_兩筆都改成新名稱並套用設定`、`updateOrderSource_名稱未變且有兩筆同名記錄_兩筆都套用設定`、`updateOrderSource_合併且既有名稱有兩筆同名記錄_兩筆都寫入合併結果` | 行為不再存在 | 共用資料庫的名稱是主鍵，不會有兩筆同名紀錄。SwiftData 的同名紀錄在匯入時指出，由 `LegacyLedgerScannerTests.findings_主檔同名_以位置指出` 驗證 |
| `updateOrderSource_合併_設定取聯集且訂單改引用既有名稱`、`updateOrderSource_合併時兩邊接受同一付款方式_補上缺少的費用並保留既有數值`、`updateOrderSource_合併時以送出的設定為準_不使用被改名那筆已存的設定` | 接手 | 對照檔 `repository-scenarios` 的 `merging order sources` |
| `updateOrderSource_合併時同一費用項目跨位置_保留既有名稱那邊的位置與數值` | 接手 | 對照檔 `repository-scenarios` 的 `merging order sources with crossed fees` |
| `updateOrderSource_改名時儲存失敗_訂單來源維持原本的名稱與設定` | 接手 | Kotlin `LookupRepositoryTest.renameItem_改寫訂單失敗_主檔與訂單都不變`，所有寫入共用同一個交易復原 |
| `applyPaymentMethodEdit_改名_接受清單跟著改名且費用保留` | 接手 | 對照檔 `repository-scenarios` 的 `renaming a payment method` |
| `applyPaymentMethodEdit_改名後接受清單兩筆同名_保留既有名稱的費用` | 接手 | 對照檔 `repository-scenarios` 的 `merging payment methods` |
| `removeItem_刪除付款方式_從接受清單移除且訂單保留付款方式與費用`、`removeItem_刪除訂單來源_設定一併刪除且訂單保留` | 接手 | 對照檔 `repository-scenarios` 的 `removing names used by orders` |

### `LookupServiceOrderSourceConfigurationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `updateOrderSource_設定平台費與接受的付款方式_整份設定寫入`、`updateOrderSource_名稱前後含空白_去除空白並覆寫原設定` | 接手 | 對照檔 `repository-scenarios` 的 `updating an order source in place` |
| `updateFeeItem_只改預設費率_既有訂單與訂單來源費率不變` | 接手 | 對照檔 `repository-scenarios` 的 `updating a fee item in place` |
| `updateOrderSource_主檔與來源費率改成百分之六_既有訂單仍保留原快照` | 接手 | Kotlin `LookupRepositoryTest.updateOrderSource_改費率_既有訂單的費用不變` |
| `updateOrderSource_空白名稱連同新設定送出_拒絕且資料不變` | 接手 | 對照檔 `repository-scenarios` 的 `refusing an order source name` |
| `updateOrderSource_不同付款方式各設同一費用項目_寫入成功且各自保留數值` | 接手 | Kotlin `OrderSourceConfigurationRulesTest.violation_訂單來源設定_回傳違反的規則或null` 允許這種設定，寫入後各自保留數值由對照檔 `repository-scenarios` 的 `merging order sources` 驗證 |
| `updateOrderSource_同一費用項目同時在來源與付款方式_被拒絕且維持原設定` | 接手 | 對照檔 `repository-scenarios` 的 `invalid order source fees` |
| `updateOrderSource_儲存失敗_訂單來源維持原本的名稱與設定` | 接手 | Kotlin `LedgerWriterTest.write_交易丟出例外_回報失敗而且下一筆照常寫入`、Kotlin `LookupRepositoryTest.updateFeeItem_改寫訂單失敗_費用項目訂單來源與訂單都不變`，所有寫入共用同一個交易復原 |
| `updateOrderSource_設定不合法_回傳違規原因且維持原設定` | 接手 | 對照檔 `repository-scenarios` 的 `invalid order source fees`、`invalid accepted payment methods` |
| `addAcceptedPaymentMethod_付款方式主檔沒有_新建主檔旗標照傳入並加入接受清單`、`addAcceptedPaymentMethod_付款方式主檔已有同名_旗標不變且加入接受清單`、`addAcceptedPaymentMethod_訂單來源記錄已刪除_重建記錄並接受該付款方式` | 接手 | 對照檔 `repository-scenarios` 的 `accepting a payment method` |
| `addAcceptedPaymentMethod_有兩筆同名記錄_兩筆都加入接受清單且費用為空`、`addAcceptedPaymentMethod_兩筆同名記錄其中一筆已接受_不重複加入且另一筆補上` | 行為不再存在 | 共用資料庫的名稱是主鍵，不會有兩筆同名紀錄 |

### `LookupServicePaymentMethodAtomicityTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `applyPaymentMethodEdit_交易儲存失敗_維持主檔與訂單原值` | 接手 | Kotlin `LookupRepositoryTest.applyPaymentMethodEdit_重新計算的訂單寫入失敗_分類與訂單都不變` |

### `LookupServicePaymentMethodEditsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `applyPaymentMethodEdit_付款方式變更_讀回更新主檔與正規化訂單`、`applyPaymentMethodEdit_訂單有照片_保留既有照片` | 接手 | 對照檔 `repository-scenarios` 的 `renaming a payment method` |
| `applyPaymentMethodEdit_新名稱為空白_不修改付款方式與訂單` | 接手 | 對照檔 `repository-scenarios` 的 `editing a payment method without a name` |

### `LookupServicePaymentMethodSelectionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `countOrders_三筆訂單中兩筆使用信用卡_回傳二筆` | 改名 | 同名測試搬到 `LegacyLookupReaderTests` |
| `applyPaymentMethodEdit_資料庫含其他付款方式_只重算當下使用原名稱的訂單` | 接手 | 對照檔 `repository-scenarios` 的 `changing the flags of a payment method` |
| `applyPaymentMethodEdit_新名稱為空白_不開交易且回傳nil` | 接手 | 對照檔 `repository-scenarios` 的 `editing a payment method without a name` |

### `LookupServicePaymentMethodsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `fetchCatalog_付款方式多種名稱_依自然語言順序排序` | 接手 | `LegacyLookupReaderTests.fetchCatalog_名稱含數字_依自然語言順序排序` |
| `addItem_付款方式名稱含空白或為空_移除空白並略過空名稱`、`addItem_付款方式各類旗標_讀回相同旗標`、`addItem_付款方式名稱已存在_以新旗標覆寫舊值` | 接手 | 對照檔 `repository-scenarios` 的 `adding payment methods` |
| `applyPaymentMethodEdit_名稱不變_仍套用新旗標` | 接手 | 對照檔 `repository-scenarios` 的 `changing the flags of a payment method` |
| `removeItem_付款方式名稱相符_刪除該筆記錄` | 接手 | 對照檔 `repository-scenarios` 的 `removing names used by orders` |
| `removeItem_付款方式名稱不存在_保留既有記錄` | 接手 | Kotlin `WriteFunctionsTest.write_沒有改變任何資料_變更序號不變` |

### `LookupServiceReconciliationStatusesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `fetchCatalog_對帳狀態多種名稱_依自然語言順序排序` | 接手 | `LegacyLookupReaderTests.fetchCatalog_名稱含數字_依自然語言順序排序` |
| `addItem_對帳狀態名稱含空白或為空_移除空白並略過空名稱` | 接手 | 對照檔 `repository-scenarios` 的 `adding names` |
| `addItem_對帳狀態名稱已存在_不新增重複記錄` | 接手 | Kotlin `LookupRepositoryTest.addItem_已有另一種寫法_不新增第二筆且付款方式更新分類`，逐一檢查每一種主檔 |
| `removeItem_對帳狀態名稱相符_刪除該筆記錄` | 接手 | 對照檔 `repository-scenarios` 的 `removing names used by orders` |
| `removeItem_對帳狀態名稱不存在_保留既有記錄` | 接手 | 對照檔 `repository-scenarios` 的 `removing names used by orders`，情境刪除不存在的類別，每一種名稱主檔用同一個函式 |

### `LookupServiceRenameFailuresTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `renameItem_真實儲存失敗_主檔與訂單維持原值` | 接手 | Kotlin `LookupRepositoryTest.renameItem_改寫訂單失敗_主檔與訂單都不變` |
| `renameItem_真實儲存失敗_之後仍可建立訂單` | 接手 | Kotlin `LedgerWriterTest.write_交易丟出例外_回報失敗而且下一筆照常寫入` |
| `renameItem_寫入後注入查詢錯誤_丟出查詢失敗並保留原資料` | 接手 | Kotlin `LookupRepositoryTest.renameItem_引用的訂單讀不懂_復原並指出訂單`、`addItem_寫入後讀不出全部主檔_復原並回傳失敗` |
| `renameItem_寫入後注入查詢錯誤_之後同資料庫仍可建立訂單` | 接手 | Kotlin `LedgerWriterTest.write_交易丟出例外_回報失敗而且下一筆照常寫入` |

### `LookupServiceRenameNoOpsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `renameItem_目標名稱為空白_不開交易且保留所有資料`、`renameItem_目標名稱未變_不開交易且保留所有資料` | 接手 | 對照檔 `repository-scenarios` 的 `renaming a category without a new name` |
| `renameItem_名稱主檔改名交易_照片保持不變` | 接手 | 對照檔 `repository-scenarios` 的 `renaming a payment method`、`renaming a fee item` 都比對照片雜湊，主檔改名用同一個函式改寫訂單 |

### `LookupServiceRenamesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `renameItem_多筆訂單引用舊類別_合併主檔並更新所有引用` | 接手 | 對照檔 `repository-scenarios` 的 `renaming a category to a used name` |
| `renameItem_目標類別不存在_新增主檔並更新訂單` | 接手 | 對照檔 `repository-scenarios` 的 `renaming a category` |
| `renameItem_對帳狀態改名成功_同步更新主檔與訂單` | 接手 | 對照檔 `repository-scenarios` 的 `renaming a reconciliation status` |

### `LookupServiceSourcesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `fetchCatalog_訂單來源多種名稱_依自然語言順序排序` | 接手 | `LegacyLookupReaderTests.fetchCatalog_名稱含數字_依自然語言順序排序` |
| `addItem_訂單來源輸入含空白或為空_移除空白並略過空名稱`、`addItem_訂單來源名稱已存在_不新增重複記錄` | 接手 | 對照檔 `repository-scenarios` 的 `adding names` |
| `removeItem_訂單來源名稱相符_刪除該筆記錄` | 接手 | 對照檔 `repository-scenarios` 的 `removing names used by orders` |
| `removeItem_訂單來源名稱不存在_保留既有記錄` | 接手 | 對照檔 `repository-scenarios` 的 `removing names used by orders`，情境刪除不存在的類別，每一種名稱主檔用同一個函式 |

### `LookupServiceTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `fetchCatalog_類別多種名稱_依自然語言順序排序` | 接手 | `LegacyLookupReaderTests.fetchCatalog_名稱含數字_依自然語言順序排序` |
| `addItem_類別名稱含空白或為空_移除空白並略過空名稱`、`addItem_類別名稱已存在_不新增重複記錄` | 接手 | 對照檔 `repository-scenarios` 的 `adding names` |
| `removeItem_類別名稱相符_刪除該筆記錄`、`removeItem_類別名稱不存在_保留既有記錄` | 接手 | 對照檔 `repository-scenarios` 的 `removing names used by orders` |
| `fetchCatalog_既有名稱主檔有資料且費用項目為空_回傳完整目錄且沒有失敗種類` | 接手 | 對照檔 `repository-scenarios` 的 `adding payment methods`，費用項目為空時仍回傳完整目錄；讀得到的種類不列為失敗由 `LegacyLookupReaderTests.fetchCatalog_五種主檔都有資料_讀回全部內容` 驗證 |

### `OrderSourceConfigurationRulesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `violation_訂單來源設定_回傳違反的不變式或nil` | 接手 | Kotlin `OrderSourceConfigurationRulesTest.violation_訂單來源設定_回傳違反的規則或null` |

### `SharedLookupLedgerTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `addItem_四種主檔_讀回相同的目錄` | 接手 | 對照檔 `repository-scenarios` 的 `adding names`、`adding payment methods`、`SharedLedgerBridgeTests.lookupLedger_已有主檔_讀回目錄與使用筆數` |
| `renameItem_使用中的主檔_訂單一起改寫` | 接手 | 對照檔 `repository-scenarios` 的 `renaming a category`、`renaming a reconciliation status` |
| `addFeeItem_新增編輯與刪除_讀回相同的內容` | 接手 | 對照檔 `repository-scenarios` 的 `adding fee items`、`updating a fee item in place`、`removing a fee item` |
| `updateOrderSource_設定費用與付款方式_讀回相同的內容` | 接手 | 對照檔 `repository-scenarios` 的 `updating an order source in place`、Kotlin `LookupLedgerTest.fetchCatalog_五種主檔都有內容_讀出寫入的內容並依名稱排序` |
| `updateFeeItem_呼叫之間已經改過_以目前的內容當基底` | 行為不再存在 | 畫面以開啟時的內容當基底，不同時回報衝突，不再改用目前的內容重寫，由 Kotlin `LookupBaseCheckTest.updateFeeItem_基底有一個欄位不同_回報衝突且不寫入`、`applyPaymentMethodEdit_基底的分類不同_回報衝突且不寫入` 驗證 |
| `service_要修改的項目不存在_回報寫入失敗而且不新增` | 接手 | Kotlin `LookupBaseCheckTest.updateFeeItem與其他更新_項目已刪除_回報衝突且不新增`、`renameItem_名稱已經在別處改名_回報衝突且不寫入`，改為回報衝突 |
| `addItem_所在的工作被取消_照樣寫完並交回目錄` | 接手 | Kotlin `LedgerWriterTest.write_等待途中取消呼叫端_仍寫入一次並收到結果` |
| `service_資料庫沒有開啟_回報無法使用` | 接手 | Kotlin `LookupLedgerTest.fetchCatalog_資料庫已關閉_五種都列為失敗`、Kotlin `LedgerWriterTest.write_資料庫已關閉_回報無法使用` |

### `SharedLookupRejectionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `feeItemRejection_每一種原因_可以來回轉換`、`orderSourceRejection_每一種原因_可以來回轉換`、`orderSourceRejection_讀不懂的原因_沒有結果` | 行為不再存在 | Swift 不再寫入主檔，也就不再轉換拒絕的原因。畫面顯示的原因由共用模組的主檔 Store 提供 |

## 訂單

### `OrderPhotoLoaderTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `load_內容相符_讀出內容且不要求補回` | 改名 | `load_內容相符_讀出內容`，照片補回移除 |
| `load_檔案不在_丟出讀不到並要求補回一次` | 改名 | `load_檔案不在_丟出讀不到` |
| `load_內容不符_丟出毀損並要求補回一次` | 改名 | `load_內容不符_丟出毀損` |
| `load_暫存檔不在_只丟出讀不到` | 接手 | `load_檔案不在_丟出讀不到`，不再補回之後兩個測試沒有差別 |

### `OrderServiceBatchWritesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `saveOrder_完整欄位更新_保留原有照片` | 接手 | 對照檔 `repository-scenarios` 的 `saving an order keeps its photos` |
| `updateStatus_部分訂單更新_不動未指定訂單`、`updateStatus_輸入為空_不改變既有訂單` | 接手 | 對照檔 `repository-scenarios` 的 `updating the status of orders` |
| `updateStatus_四筆訂單_只寫入一次`、`updateStatus_儲存失敗_全部訂單維持原狀` | 接手 | Kotlin `OrderRepositoryTest.updateStatus_四筆訂單_只寫入一次而失敗時都不變` |
| `saveCommittedOrders_儲存失敗_全部訂單維持原狀` | 行為不再存在 | 函式只給 Swift 的批次儲存使用，一起移除 |
| `updateStatus_批次含已刪除的訂單_略過並更新其餘` | 接手 | Kotlin `OrderBaseCheckTest.updateStatus_訂單另有修改又有不存在的編號_只改狀態並回傳更新後的訂單` |
| `updateStatus_大型批次只指定三筆_完整保留其餘狀態並抽樣照片`、`updateStatus_三百筆既有訂單_全部改為已確認` | 接手 | 對照檔 `repository-scenarios` 的 `updating the status of orders`、Kotlin `OrderRepositoryTest.updateStatus_四筆訂單_只寫入一次而失敗時都不變`。筆數的部分見最後的「缺口」第 1 項 |
| `createOrder_多張大型照片_保存每張照片位元組` | 接手 | 對照檔 `repository-scenarios` 的 `creating an order`、Kotlin `PhotoStorageTest.adopt_檔案比讀取的緩衝區大_雜湊與大小正確` |

### `OrderServiceConcurrencyTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `createOrder_並行建立相同識別值_只成功一筆其餘明確撞號` | 接手 | Kotlin `OrderBaseCheckTest.createOrder_二十個新增同時使用相同的編號_只新增一筆` |

### `OrderServiceCreateTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `createOrder_識別值尚不存在_新增完整訂單`、`createOrder_識別值已存在_丟出撞號並保留既有訂單` | 接手 | 對照檔 `repository-scenarios` 的 `creating an order` |

### `OrderServiceDecodingTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `fetchOrders_收款狀態無法解碼_保留診斷欄位並回報錯誤`、`fetchOrders_費用快照原始字串無法解碼_保留診斷欄位並回報錯誤`、`fetchOrders_合法收款狀態值_還原相同領域值` | 改名 | 同名測試搬到 `LegacyOrderReaderTests` |

### `OrderServiceFeeEntriesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `fetchOrders_訂單含費用快照_還原相同的領域費用快照` | 接手 | 對照檔 `repository-scenarios` 的 `creating an order`、Kotlin `RawLedgerRecordMappingTest.toLedgerOrder_全部欄位_逐一對應` |
| `saveOrder_更新既有訂單的費用快照_新值落盤並取代舊值` | 接手 | 對照檔 `repository-scenarios` 的 `saving an order keeps its photos` |

### `OrderServiceMergeFailureMappingTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `mergeOrders_資料庫回報讀取錯誤_保留持久層錯誤包裝` | 接手 | Kotlin `LedgerWriterTest.write_交易丟出例外_回報失敗而且下一筆照常寫入`、Kotlin `LedgerFailureTest.toLedgerFailure_七種失敗_欄位與代碼逐一對應` |

### `OrderServiceMergeTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `mergeOrders_合併訂單_新增結果並只標記已耗用來源`、`mergeOrders_指定兩筆來源_保留其他訂單狀態與照片` | 接手 | 對照檔 `repository-scenarios` 的 `merging orders` |
| `mergeOrders_結果識別值撞號_保留既有資料且不改來源狀態` | 接手 | 對照檔 `repository-scenarios` 的 `merging into a used id` |
| `mergeOrders_主體完成後寫入失敗_不落盤任何變更`、`mergeOrders_真正儲存失敗_不留下合併結果` | 接手 | Kotlin `OrderRepositoryTest.mergeOrders_寫入失敗_來源不變且其他訂單的修改保留` |

### `OrderServiceReadsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `fetchOrderPhotos_多張照片_保留儲存順序` | 接手 | Kotlin `PhotoStorageTest.write_沿用與新照片混合_依交出的順序保存`、`LedgerContentWriterBridgeTests.makeLedgerPhotoReader_有照片與照片檔不見_依序讀回或回報原因` |
| `fetchOrderPhotos_查無訂單_回傳空陣列` | 接手 | 對照檔 `repository-scenarios` 的 `removing an order`，刪除之後讀取照片得到空的清單 |
| `fetchOrders_全新資料庫_回傳空清單`、`fetchOrders_多筆訂單_依日期由新到舊排序`、`fetchOrders_日期相同_依編號排列`、`fetchOrders_讀取清單_不載入照片位元組`、`fetchOrders_資料庫讀取失敗_保留持久化錯誤型別` | 改名 | 同名測試搬到 `LegacyOrderReaderTests` |

### `OrderServiceResidueTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `removeOrder_刪除首次儲存失敗後重試_移除原訂單`、`createOrder_刪除儲存失敗後同編號建立_回報撞號並保留原訂單`、`saveOrder_刪除儲存失敗後同編號更新_只保留一筆更新訂單` | 行為不再存在 | SwiftData 的 context 殘留只發生在 SwiftData 的寫入，由 `BuyLedgerDatabaseWriteFailuresTests.write_前次交易失敗_後續不帶入未儲存模型` 驗證。共用資料庫以交易復原，由 Kotlin `LedgerWriterTest.write_交易丟出例外_回報失敗而且下一筆照常寫入` 驗證 |

### `OrderServiceWriteFailuresTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `createOrder_儲存失敗_不留下新增訂單`、`saveOrder_儲存失敗_不留下新增訂單`、`saveOrderPersistingPhotos_含照片儲存失敗_不留下新增訂單` | 接手 | Kotlin `PhotoStorageTest.write_寫入列失敗_暫存檔留在原處可以再試一次`、Kotlin `LedgerWriterTest.write_交易丟出例外_回報失敗而且下一筆照常寫入`、Kotlin `OrderRepositoryTest.saveOrderPersistingPhotos_有一張暫存檔不存在_訂單與照片都不變` |

### `OrderServiceWritesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `saveOrder_新照片輸入不為空_保留既有照片` | 接手 | Kotlin `OrderRepositoryTest.saveOrder_訂單已存在又傳入新照片_保留原本的照片並刪除暫存檔` |
| `saveOrderPersistingPhotos_更新既有訂單_更新欄位照片且不新增重複列` | 接手 | 對照檔 `repository-scenarios` 的 `saving an order with its photos`、`replacing the photos of an order` |
| `saveOrderPersistingPhotos_識別值不存在_插入含照片訂單`、`saveOrder_識別值不存在_插入含照片與對帳狀態` | 行為不再存在 | 訂單不存在時改為回報衝突，不再新增，由 Kotlin `OrderBaseCheckTest.saveOrder與saveOrderPersistingPhotos_訂單已刪除_回報衝突且不新增` 驗證 |
| `removeOrder_識別值相符_刪除指定訂單並保留其他資料`、`removeOrder_識別值不存在_不改變既有訂單` | 接手 | 對照檔 `repository-scenarios` 的 `removing an order` |

### `SharedOrderLedgerTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `createOrder_完整欄位的訂單_讀回相同的內容與照片` | 接手 | 對照檔 `repository-scenarios` 的 `creating an order`、`SharedLedgerBridgeTests.orderLedger_已有一筆訂單_讀回相同的內容`，照片由 `LedgerContentWriterBridgeTests.makeLedgerPhotoReader_有照片與照片檔不見_依序讀回或回報原因` |
| `insert_編號已存在_丟出編號衝突` | 接手 | 對照檔 `repository-scenarios` 的 `creating an order` |
| `saveOrder_更新既有訂單_保留原本的照片` | 接手 | 對照檔 `repository-scenarios` 的 `saving an order keeps its photos` |
| `saveOrderPersistingPhotos_已有照片_換成傳入的照片` | 接手 | 對照檔 `repository-scenarios` 的 `replacing the photos of an order` |
| `mergeOrders_合併後刪除_來源維持已合併` | 接手 | 對照檔 `repository-scenarios` 的 `merging orders`、`removing an order` |
| `mergeOrders_數量超出範圍_整批失敗` | 行為不再存在 | Swift 不再把訂單交給共用模組寫入，不會有超出範圍的數量需要轉換 |
| `saveOrder_讀出後原樣存回_成功且日期與識別碼不變` | 行為不再存在 | Swift 不再把讀出的訂單存回。讀出的內容能轉回原本的值由 Kotlin `RawLedgerRecordMappingTest.toRaw_由值型別轉出的領域型別_轉回原本的值` 驗證 |
| `saveOrder_基底的類別已經改名_丟出衝突並帶目前內容` | 接手 | Kotlin `OrderBaseCheckTest.saveOrder_基底有一個欄位不同_回報衝突且不寫入` |
| `saveOrder_訂單已經刪除_丟出衝突而不重新新增` | 接手 | Kotlin `OrderBaseCheckTest.saveOrder與saveOrderPersistingPhotos_訂單已刪除_回報衝突且不新增` |
| `saveOrderPersistingPhotos_基底過時_照片不變` | 接手 | Kotlin `OrderBaseCheckTest.saveOrderPersistingPhotos_基底過期又帶新照片_原本的照片與暫存檔都還在` |
| `updateStatus_批次中的訂單剛被合併_整批不寫入` | 接手 | Kotlin `OrderBaseCheckTest.updateStatus與updateReceiptStatus_有訂單剛被合併_整批不寫入並交出目前的內容` |
| `mergeOrders_來源已經改過_丟出衝突並帶目前內容` | 接手 | Kotlin `OrderBaseCheckTest.mergeOrders_有來源改過或刪除_不寫入並交出目前的來源` |
| `updateStatus_其他欄位改過之後_只改狀態` | 接手 | Kotlin `OrderBaseCheckTest.updateStatus_訂單另有修改又有不存在的編號_只改狀態並回傳更新後的訂單` |
| `updateReceiptStatus_和改狀態同時進行_兩項改動都保存` | 接手 | Kotlin `OrderBaseCheckTest.updateStatus與updateReceiptStatus_同時更新_兩個修改都留下` |
| `fetchOrders_照片檔都不在_讀出沒有照片的訂單` | 接手 | Kotlin `OrderRepositoryTest.fetchOrders_照片檔都刪除_仍讀出不含照片的訂單` |
| `fetchOrderPhotos_讀取途中照片被換掉_讀出新的照片` | 行為不再存在 | 一次讀出整筆訂單照片並重試的程式移除。畫面逐張讀取，換照片之後共用 Store 會送出新的照片清單 |
| `fetchOrderPhotos_檔案一直讀不出來_重試一次後失敗`、`fetchOrderPhotos_照片檔不在_讀取失敗` | 接手 | `OrderPhotoLoaderTests.load_檔案不在_丟出讀不到` |
| `fetchOrderPhotos_檔案內容毀損而大小相同_讀取失敗` | 接手 | `OrderPhotoLoaderTests.load_內容不符_丟出毀損` |
| `fetchOrderPhotos_讀取失敗_只有照片檔讀不出來才要求補回`、`fetchOrderPhotos_呼叫端已經取消_不要求補回` | 行為不再存在 | 照片補回移除 |
| `service_資料庫沒有開啟_回報無法使用` | 接手 | `SharedLedgerBridgeTests.orderLedger_資料庫沒有開啟_回傳無法使用`、Kotlin `LedgerWriterTest.write_資料庫已關閉_回報無法使用` |
| `createOrder_等待途中取消呼叫端_仍寫入一次並回報成功` | 接手 | Kotlin `LedgerWriterTest.write_等待途中取消呼叫端_仍寫入一次並收到結果` |

## 設定、狀態頁與其他

### `CurrencyMetadataServiceRefreshTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `refreshIfStale_沒有快取_只寫共用資料庫` | 改名 | `refreshIfStale_沒有快取_寫進共用資料庫且期限內不再取得` |

### `MigrationStatusModelTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `按鈕_按下_只送出對應的工作` | 改名 | `recheck_各種畫面_只送出對應的工作` |
| `recheck_連續失敗三次之後_失敗次數歸零並再匯入` | 接手 | `MigrationImportFlowTests.perform_連續失敗三次_使用者重試才再匯入`，失敗次數改成接著累計，不再歸零 |
| `compareStores_匯入完成之後_更新最後比對的時間與結果`、`compareStores_比對途中連按兩次_只再比對一次` | 行為不再存在 | 「立即比對」隨每日比對移除 |
| `checkFormulas_匯入完成之後_只對照公式` | 行為不再存在 | 兩邊公式的對照移除 |

### `MigrationStatusViewStateTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `receive_雙重儲存滿十五天_顯示天數與次數`、`shadow_還沒開始或讀不到_不顯示統計` | 行為不再存在 | 影子期的天數與次數不再統計，也不再顯示 |
| `isCheckAvailable_各種模式_只在引擎會執行時可以比對` | 行為不再存在 | 「立即比對」隨每日比對移除 |
| `isDualSaving_各種狀況_只在兩邊都寫入時成立` | 行為不再存在 | 切換後不再寫入兩邊 |
| `lastAlignment_寫回刪除過紀錄_顯示筆數備份與編號`、`lastAlignment_對齊刪除過訂單_顯示筆數備份與編號` | 行為不再存在 | 寫回與對齊移除，不再顯示它的筆數與備份 |
| `primary_切換之後_寫回進行中且可以換回` | 改名 | `receive_切換並退役之後_列出切換與退役的時間`。中途曾命名為 `primary_切換之後_以共用資料庫為主且不需要重新檢查` |
| `orderIDsMissingPhotos_照片在兩邊都找不到_列出編號且可以換回` | 行為不再存在 | 照片補回移除，不再列出兩邊都找不到的照片 |
| `primary_切換中止_仍以SwiftData為主且可以重新檢查` | 改名 | `receive_切換中止_顯示阻擋的原因且可以重新檢查` |
| `receive_阻擋中_帶出阻擋原因且不能比對` | 改名 | `receive_阻擋中_帶出阻擋原因` |
| `primary_切換後SwiftData打不開_不能寫回也不能換回` | 改名 | `countsContent_切換之後再啟動_仍是匯入當時的筆數`。中途曾命名為 `primary_切換後SwiftData打不開_不需要處理`，切換後不再開啟 SwiftData |
| `primary_對齊空間不足_停止寫回且可以重新檢查` | 行為不再存在 | 對齊移除 |

### `SettingsSnapshotMappingTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `sharedLanguage_兩種語言_互相對映` | 改名 | 同名測試搬到 `AppLanguageMappingTests` |
| `init_共用模組的偏好_欄位逐一對映`、`init_共用模組的預設偏好_和預設快照相同` | 行為不再存在 | 設定不再轉成 Swift 的快照交給父層。保存與讀出的內容由 Kotlin `PreferencesCodecTest.read_偏好案例表_讀寫結果和現行設定服務相同`、`read_沒有任何值_回傳預設偏好` 驗證 |
| `init_月度目標格式錯誤_使用預設目標並只記欄位名稱` | 接手 | Kotlin `PreferencesCodecTest.read_月目標無法寫成十進位字串_使用預設值` |
| `init_供應商讀不懂_供應商與模型都使用預設值` | 接手 | Kotlin `PreferencesCodecTest.read_偏好案例表_讀寫結果和現行設定服務相同` |
| `init_沒有選過模型_使用內建的預設模型` | 接手 | `SettingsServiceTests.load_已存供應商與模型的各種組合_依規則還原供應商與模型` 中供應商與模型都沒有寫過的情境，與 Kotlin `AIModelSelectionTest.modelInUse_保存的內容與選單的每種組合_使用對應的模型` |

### `SettingsViewStateTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `isPresentingModal_各種說明_只有沒有時為否` | 改名 | `isPresentingModal_各種呈現_只有沒有時為否`，多了自填金鑰的 sheet |

### `SettingsStoreFactoryTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `close_修改後立刻關閉_交出設定變更並完成寫入` | 改名 | `close_修改後立刻關閉_完成寫入` |

### `UnsetOperationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `unset_呼叫訂單Service沒有指定的操作_測試失敗並指名操作`、`unset_只指定存檔而呼叫刪除_測試失敗並指名刪除` | 接手 | `unset_呼叫沒有指定的操作_測試失敗並指名操作`、`unset_只指定讀取而受測程式呼叫寫入_測試失敗並指名寫入`。原本以訂單 Service 為例，規則相同 |

### `LedgerQueryFaultTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `injectLedgerQueryFault_每次都失敗_切換比對與寫回仍然完成` | 改名 | `injectLedgerQueryFault_每次都失敗_切換與寫入仍然完成` |

### `SharedLedgerBridgeTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `orderLedger_寫入一筆訂單_讀回相同的內容與照片` | 接手 | `orderLedger_已有一筆訂單_讀回相同的內容`，照片由 `LedgerContentWriterBridgeTests.makeLedgerPhotoReader_有照片與照片檔不見_依序讀回或回報原因` |
| `orderLedger_合併後刪除_只留下已合併的來源` | 接手 | 對照檔 `repository-scenarios` 的 `merging orders`、`removing an order` |
| `orderLedger_更新狀態與收款狀態_回傳更新後的訂單` | 接手 | 對照檔 `repository-scenarios` 的 `updating the status of orders` |
| `campaignLedger_改名後刪除_回傳提醒的行事曆識別碼` | 接手 | 對照檔 `repository-scenarios` 的 `renaming a campaign`、`removing a campaign`，讀取由 `campaignLedger_已有開團與提醒_讀回相同的內容` 驗證 |
| `lookupLedger_各種寫入_回傳目錄或拒絕的原因` | 接手 | 對照檔 `repository-scenarios` 的 `adding names`、`adding invalid fee items`、`invalid order source fees`，讀取由 `lookupLedger_已有主檔_讀回目錄與使用筆數` 驗證 |
| `ledgerInspector_照片檔不見_指出訂單並可以補回` | 改名 | `ledgerInspector_照片檔不見_指出訂單` |
| `journals_記錄影子期與落地_遷移狀態讀得到`、`sharedPrimaryJournal_記錄比對與對齊_遷移狀態讀得到` | 改名 | `primarySwitchJournal_匯入完成_遷移狀態讀得到每一項` |
| `formulaReconciliation_一筆訂單_回傳每一項結果` | 行為不再存在 | 兩邊公式的對照移除 |

## 守門、對照檔與快照

### `MigrationOwnershipScanTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `callPaths_App原始碼_只在組裝的位置出現一次` | 改名 | `callPaths_App原始碼_只在組裝的位置出現` |
| `primaryStore_App原始碼_只在啟動時決定` | 改名 | `recordSwitch_App原始碼_只在啟動時呼叫` |
| `swiftDataServices_App原始碼_只在鏡像和寫回建立` | 改名 | `legacyReaders_App原始碼_只在比對使用` |
| `databaseWrites_遷移原始碼_只在對齊改寫SwiftData` | 改名 | `databaseWrites_App原始碼_不寫回訂單開團與主檔`，由「只在對齊改寫」改成完全不寫入 |
| `rules_合成原始碼_不受前綴影響` | 改名 | `writesDatabase_合成原始碼_不受前綴影響` |

### `OrderServicePropertiesToFetchTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `propertiesToFetchExcludingPhotos_清單與呼叫端共用_包含除照片外全部欄位` | 改名 | `OrderRecordPropertiesToFetchTests` 的 `excludingPhotos_清單與呼叫端共用_包含除照片外全部欄位` |

### `MirroredRepositoryScenarioTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `run_切換後執行情境的操作_兩個資料庫相同` | 行為不再存在 | 不再寫入 SwiftData，沒有兩個資料庫可以比較 |

### `ParityFixtureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `check_repositoryScenarios_和對照檔相同` | 接手 | 對照檔 `repository-scenarios` 的所有案例，只由共用模組執行 |

### `SnapshotLaunchBlockTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `launchBlockView_兩個資料庫都打不開_提供復原` | 行為不再存在 | 切換後不再開啟 SwiftData，不會有兩個資料庫都打不開的畫面。最大字級的換行由 `launchBlockView_復原畫面且最大字級_文字完整換行` 驗證 |

### `DataMigrationStatusUITests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `testOpenDataMigration_匯入並切換的啟動_顯示已切換到共用資料庫` | 改名 | `testOpenDataMigration_匯入並切換的啟動_顯示匯入切換與停用的時間` |
| `testSaveOrder_預設啟動_寫入次數加一` | 行為不再存在 | 影子期的寫入次數移除 |

## 共用模組

### Kotlin `AndroidLedgerCompositionTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `removeOrder_android組裝沒有寫回掛勾_不因缺少掛勾而失敗` | 改名 | `removeOrder_android組裝_只因資料庫沒有開啟而失敗` |

### Kotlin `WriteFunctionRegistrationTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `writeFunctions_每個非私有的寫入函式_都登記了寫回操作` | 改名 | `writeFunctions_每個非私有的寫入函式_都登記在測試的清單`，清單內的函式由 Kotlin `WriteFunctionsTest.write_每個寫入函式成功_變更序號各前進一次` 逐一執行 |

### Kotlin `LedgerWriterTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `write_已接上掛勾_寫回排好之後變更序號才前進` | 改名 | `write_真的寫入_下一筆開始前變更序號已前進` |
| `write_被業務規則拒絕_只推進寫回的序號` | 改名 | `write_被業務規則拒絕_變更序號不變` |
| `write_需要寫回而還沒接上_失敗而且資料庫不變`、`attachWriteBack_已經接過_回傳false並沿用原本的`、`write_平台不需要寫回_沒有掛勾也能寫入` | 行為不再存在 | 寫回的掛勾移除 |
| `runExclusive_前後都有寫入_依序執行`、`runExclusive_工作丟出錯誤_之後的寫入照常`、`runExclusive_等待途中取消呼叫端_仍執行並放開鎖` | 行為不再存在 | 排他區段移除。讀取排在前面的寫入之後由 `readAfterWrites_前面還有寫入_讀到寫入後的內容`、`readAfterWrites_等待途中取消_之後的寫入照常` 驗證 |

### Kotlin `MigrationStateRepositoryTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `edit_計數讀不懂_當成0再加一`、`edit_只在沒有值時寫入_已經有值時維持原值` | 行為不再存在 | 累計次數與「只在沒有值時寫入」只給影子期統計使用，一起移除 |
| `edit_交易中途失敗_次數與問題都沒有寫入` | 改名 | `edit_交易中途失敗_值與問題都沒有寫入` |

### Kotlin `WriteBackOperationsTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `write_每個寫入函式_各交出一次正確的操作並讓變更序號前進` | 改名 | Kotlin `WriteFunctionsTest.write_每個寫入函式成功_變更序號各前進一次`，不再檢查寫回的操作，只檢查變更序號 |
| `write_在交易內被拒絕_沒有操作` | 改名 | Kotlin `WriteFunctionsTest.write_在交易內被拒絕_變更序號不變` |
| `write_內容已經在別處改過_沒有操作` | 改名 | Kotlin `WriteFunctionsTest.write_內容已經在別處改過_變更序號不變` |
| `write_沒有改變任何資料_沒有操作` | 改名 | Kotlin `WriteFunctionsTest.write_沒有改變任何資料_變更序號不變` |
| `write_開始交易之前就被拒絕_不取得序號` | 改名 | Kotlin `WriteFunctionsTest.write_開始交易之前就被拒絕_變更序號不變` |

### Kotlin `CampaignLedgerTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `saveCampaign_新增後再更新_讀回送出的內容` | 接手 | 對照檔 `repository-scenarios` 的 `saving campaigns` |
| `renameCampaign_訂單屬於這個開團_開團與訂單一起改名` | 接手 | 對照檔 `repository-scenarios` 的 `renaming a campaign` |
| `removeCampaign_有提醒與沒有提醒_回傳事件識別碼或null` | 接手 | 對照檔 `repository-scenarios` 的 `removing a campaign`、`removing one of two same named campaigns` |
| `removeReminderLink_開團有提醒_只刪除提醒` | 接手 | 對照檔 `repository-scenarios` 的 `campaign reminders` |
| `saveCampaign與renameCampaign_基底過期或開團已刪除_交出目前的內容且不寫入` | 接手 | Kotlin `CampaignBaseCheckTest.saveCampaign與renameCampaign_基底有一個欄位不同_回報衝突且不寫入`、`saveCampaign與renameCampaign_開團已刪除_回報衝突且不新增` |
| `saveCampaign與renameCampaign_日期差1毫秒_視為已經改過` | 接手 | Kotlin `CampaignBaseCheckTest.saveCampaign與renameCampaign_基底有一個欄位不同_回報衝突且不寫入`，日期的案例就是差 1 毫秒 |
| `saveCampaign與renameCampaign_狀態讀不懂_指出欄位且不寫入` | 行為不再存在 | iOS 的入口只剩讀取，不再收到 Swift 傳入的值。讀出時的檢查由 Kotlin `RawLedgerRecordMappingTest.toDomain_值讀不懂_指出紀錄與欄位` 驗證 |
| `讀取與寫入_資料庫已關閉_都回報資料庫無法使用` | 改名 | `fetchCampaigns與fetchReminderLinks_資料庫已關閉_都回報資料庫無法使用` |

### Kotlin `LedgerInspectorTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `takeSnapshot_各種紀錄_依快照的內容回傳` | 行為不再存在 | 完整的快照只給對齊使用。比對只取筆數與雜湊，由 `report_一般帳本的快照_和compute逐欄位相同`、`fieldHashes_字串欄位_是該欄位JSON的SHA256` 驗證 |
| `fetchPhotos_略過找不到的照片_其餘依順序回傳` | 行為不再存在 | 讀出照片內容只給對齊與補回使用，一起移除 |
| `restorePhoto_交出原本的內容_補回照片檔`、`restorePhoto_交出別的內容_回傳內容不符且不動既有的檔案` | 接手 | Kotlin `PhotoStorageTest.restore_照片檔遺失_只接受內容相符的檔案` |

### Kotlin `LookupLedgerTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `addItem_四種主檔_回傳依名稱排序的目錄` | 接手 | 對照檔 `repository-scenarios` 的 `adding names`、`adding payment methods` |
| `removeItem_四種主檔_目錄不再有這些名稱` | 接手 | 對照檔 `repository-scenarios` 的 `removing names used by orders` |
| `renameItem_類別與對帳狀態_改名寫入而沒有改變時回報Unchanged` | 接手 | 對照檔 `repository-scenarios` 的 `renaming a category`、`renaming a category without a new name`、`renaming a reconciliation status` |
| `主檔的更新與改名_基底過期或項目已刪除_回報衝突且不寫入` | 接手 | Kotlin `LookupBaseCheckTest.updateFeeItem_基底有一個欄位不同_回報衝突且不寫入`、`updateOrderSource_基底有一項設定不同_回報衝突且不寫入`、`applyPaymentMethodEdit_基底的分類不同_回報衝突且不寫入`、`updateFeeItem與其他更新_項目已刪除_回報衝突且不新增`、`renameItem_名稱已經在別處改名_回報衝突且不寫入` |
| `addAcceptedPaymentMethod_兩者都不存在_一起新增` | 接手 | 對照檔 `repository-scenarios` 的 `accepting a payment method` |
| `countOrders與applyPaymentMethodEdit_訂單使用這個付款方式_回傳依編號排序的改寫訂單` | 接手 | `countOrders_部分訂單使用這個付款方式_只計入這些訂單`、對照檔 `repository-scenarios` 的 `changing the flags of a payment method` |
| `費用項目_新增改名與刪除_回傳目錄與跟著改名的訂單` | 接手 | 對照檔 `repository-scenarios` 的 `adding fee items`、`renaming a fee item`、`removing a fee item` |
| `updateFeeItem_新名稱已被使用_依撞名的處理方式寫入` | 接手 | 對照檔 `repository-scenarios` 的 `renaming a fee item to a used name`、`merging fee items keeping the existing`、`merging fee items using the edited` |
| `updateOrderSource_帶有費用的設定_讀回的內容相同` | 接手 | 對照檔 `repository-scenarios` 的 `updating an order source in place` |
| `updateOrderSource_改名與撞名_依處理方式寫入並改寫訂單` | 接手 | 對照檔 `repository-scenarios` 的 `renaming an order source`、`refusing an order source name`、`merging order sources` |
| `費用項目的寫入_違反規則_回傳原因代碼與名稱且不寫入` | 接手 | 對照檔 `repository-scenarios` 的 `adding invalid fee items`、`changing a used calculation` |
| `訂單來源的寫入_違反規則_回傳原因代碼與名稱且不寫入` | 接手 | 對照檔 `repository-scenarios` 的 `invalid order source fees`、`invalid accepted payment methods`、`refusing an order source name` |
| `主檔的寫入_值讀不懂_指出欄位但不帶名稱且不寫入` | 行為不再存在 | iOS 的入口只剩讀取，不再收到 Swift 傳入的值。讀出時的檢查由 Kotlin `RawLedgerRecordMappingTest.toDomain_值讀不懂_指出紀錄與欄位` 驗證 |
| `寫入與計數_資料庫已關閉_都回報資料庫無法使用` | 改名 | `countOrders_資料庫已關閉_回報資料庫無法使用` |

### Kotlin `OrderLedgerTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `createOrder_含商品費用與照片_讀回的內容逐欄位相同` | 接手 | `fetchOrders_含商品與費用_讀出的內容逐欄位相同`，照片由 `LedgerContentWriterTest.readPhotoPaths_有照片與照片檔不見_依序讀回或回報失敗` |
| `createOrder_編號已存在_回報撞號且暫存檔還在原處` | 接手 | 對照檔 `repository-scenarios` 的 `creating an order`、Kotlin `PhotoStorageTest.write_寫入列失敗_暫存檔留在原處可以再試一次` |
| `saveOrder_基底是目前過期或已刪除的內容_只有目前的內容寫得進去` | 接手 | Kotlin `OrderBaseCheckTest.saveOrder_基底有一個欄位不同_回報衝突且不寫入`、`saveOrder與saveOrderPersistingPhotos_訂單已刪除_回報衝突且不新增` |
| `saveOrder_商品識別碼大小寫不同_存回後內容不變` | 行為不再存在 | Swift 不再把讀出的訂單存回，商品的識別碼不會被 Swift 換成大寫 |
| `帶基底的寫入_日期差1毫秒_視為已經改過` | 接手 | Kotlin `OrderBaseCheckTest.saveOrder_基底有一個欄位不同_回報衝突且不寫入`，日期的案例就是差 1 毫秒 |
| `updateStatus與updateReceiptStatus_一般與已合併的訂單_交出更新後或目前的內容` | 接手 | 對照檔 `repository-scenarios` 的 `updating the status of orders`、Kotlin `OrderBaseCheckTest.updateStatus與updateReceiptStatus_有訂單剛被合併_整批不寫入並交出目前的內容` |
| `saveOrderPersistingPhotos與removeOrder_已存在的訂單_換掉照片後刪除訂單` | 接手 | 對照檔 `repository-scenarios` 的 `replacing the photos of an order`、`removing an order` |
| `mergeOrders_合併兩筆訂單_來源訂單標記為已合併` | 接手 | 對照檔 `repository-scenarios` 的 `merging orders` |
| `讀取與寫入_資料庫已關閉_都回報資料庫無法使用` | 接手 | `fetchOrders_資料庫已關閉_回報資料庫無法使用` |
| `createOrder_金額讀不懂_指出欄位且不寫入也不動暫存檔`、`儲存與合併訂單_訂單基底或來源讀不懂_都不寫入也不動暫存檔` | 行為不再存在 | iOS 的入口只剩讀取，不再收到 Swift 傳入的值。讀出時的檢查由 Kotlin `RawLedgerRecordMappingTest.toDomain_值讀不懂_指出紀錄與欄位` 驗證 |
| `更新狀態_狀態讀不懂或改成已合併_回報失敗且訂單不變` | 接手 | 改成已合併由 Kotlin `OrderBaseCheckTest.updateStatus_新的狀態是已合併_失敗且訂單不變` 驗證。iOS 的入口不再收到 Swift 傳入的狀態 |

### Kotlin `FormulaReconciliationTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `evaluateOrder_外幣訂單含比例與固定費用_回傳每一項結果`、`evaluateOrder_金額讀不懂_回傳失敗並指出訂單與欄位` | 行為不再存在 | 兩邊公式的對照移除。公式由共用模組的測試與對照檔驗證 |

### Kotlin `LandingJournalTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `finish_落地開始之後_記下時間並清掉次數與備份名稱` | 改名 | Kotlin `PrimarySwitchJournalTest.recordLanding_留有沒有完成的寫回_記下時間並清除` |
| `record_資料庫沒有開啟_回傳沒有寫入` | 接手 | Kotlin `PrimarySwitchJournalTest.全部操作_資料庫沒有開啟_回報沒有寫入` |
| `recordAttempt_第二次開始_沿用第一次的備份名稱且切換時間不往回寫`、`recordAttempt_記錄的切換時間較舊_補寫成傳入的時間`、`recordAlignment_完成兩次_次數累加並保留最後一次的內容`、`recordAlignment_同一份備份記第二次_次數不變而新增與更新累加`、`recordStop_沒有完成而停下_下次開始之前都讀得到原因`、`recordStop_保存的內容讀不懂_當作沒有原因`、`recordRemovals_刪除之前_每一筆都記成問題` | 行為不再存在 | 落地與對齊的紀錄移除，只剩改回 SwiftData 的時間 |

### Kotlin `MigrationLedgerTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `status_影子期公式與落地的紀錄_讀得到每一項` | 改名 | `status_退役重建與寫回的紀錄_讀得到每一項` |
| `status_影子期公式與落地的紀錄讀不懂_只有那些項目當作沒有` | 接手 | `status_退役的時間不完整_當作沒有退役紀錄`、`status_寫回只留下其中一個鍵_當作沒有完成` |
| `status_切換與寫回的時間不同_各自回傳` | 改名 | `status_切換與改回的時間不同_各自回傳` |
| `resetImportFailures_已有失敗次數_歸零並保留最近的結果` | 行為不再存在 | 失敗次數不再歸零，重試之後接著累計，由 `MigrationImportFlowTests.perform_重試仍然失敗_失敗次數接著累計` 驗證 |

### Kotlin `ShadowJournalTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `recordComparison_各種結果_只加對應的次數與待重建標記` | 改名 | Kotlin `PrimarySwitchJournalTest.recordComparison_各種結果_記下結果與差異並只在資料不同時標記待重建` |
| `recordComparison_標記待重建之後重新匯入_標記視為過時` | 改名 | 同名測試搬到 Kotlin `PrimarySwitchJournalTest` |
| `record_資料庫沒有開啟_回傳沒有寫入` | 接手 | Kotlin `PrimarySwitchJournalTest.全部操作_資料庫沒有開啟_回報沒有寫入` |
| `recordWrite_同樣的問題記兩次_次數是2而問題只有一筆`、`recordWrite_結果相同_只加寫入次數`、`recordStart_第二次呼叫_不改第一次的時間`、`recordFormulaCheck_相同與不同各一次_不符次數只加一次` | 行為不再存在 | 影子期的寫入次數、開始時間與公式對照的統計移除 |

### Kotlin `SharedPrimaryJournalTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `recordSwitch_留有上一次的落地與對齊_記下切換並清除` | 改名 | Kotlin `PrimarySwitchJournalTest.recordSwitch_留有之前版本的紀錄_記下切換與退役並清除統計` |
| `recordSwitch_時間相同_只清除沒有完成的落地` | 改名 | Kotlin `PrimarySwitchJournalTest.recordSwitch_時間相同_保留切換並補上退役` |
| `recordSwitch_匯入沒有完成_不寫入` | 改名 | Kotlin `PrimarySwitchJournalTest.recordSwitch_沒有完成標記_不寫入` |
| `recordSwitch_補寫較新的時間_不留下舊的checksum`、`全部操作_資料庫沒有開啟_回報沒有寫入` | 改名 | 同名測試搬到 Kotlin `PrimarySwitchJournalTest` |
| `recordComparison_資料不同_記下差異與備份名稱而不標記待重建`、`recordComparison_對齊還沒結束_沿用第一次的備份名稱`、`finishAlignment_照片找不到的訂單_讀回原本的編號並由下一次取代`、`status_照片找不到的訂單讀不懂_當作沒有` | 行為不再存在 | 對齊與每日比對的紀錄移除 |

### Kotlin `CampaignEditFormStoreTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `send_名稱重複_不寫入且改名才清除提示` | 改名 | `send_名稱重複_留在表單且改名才清除提示`，不寫入改由 Kotlin `CampaignRepositoryTest.saveCampaign與renameCampaign_另一筆寫入先用了名稱_不寫入` 驗證 |

### Kotlin `SettingsStoreTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `send_選擇語言_保存整份設定並通知父層` | 改名 | `send_選擇語言_保存整份設定` |
| `send_開啟AI摘要_保存整份設定並通知父層` | 改名 | `send_開啟AI摘要_保存整份設定` |
| `send_選擇摘要模型_保存選取的模型並通知父層` | 改名 | `send_選擇摘要模型_保存選取的模型` |
| `send_修改月目標_保存正規化的目標並通知父層` | 改名 | `send_修改月目標_保存正規化的目標` |
| `close_修改後立刻離開_仍通知父層並寫入` | 改名 | `close_修改後立刻離開_仍會寫入`，不再通知父層 |

## 情境減少的測試

測試還在，只減少了情境：

| 測試與情境 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `SnapshotMigrationStatusTests.migrationStatusView_各種狀態_顯示對應內容` 的 `imported` | 行為不再存在 | 匯入完成後接著切換，沒有停在「已匯入」的狀態；切換後的畫面由同一個測試的 `switched` 驗證 |
| 同一個測試的 `shadowing`、`aligned`、`photosMissing`、`writeBackStopped`、`writeBackUnavailable` | 行為不再存在 | 影子期統計、對齊、照片補回與寫回移除，狀態頁不再顯示這些內容 |

## 使用者回覆之後改寫的測試

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `OrderEditViewStateTests.problem_三種原因_各有自己的說明` | 改名 | `problem_四種原因_各有自己的說明`，多了選項沒有新增的說明 |
| `OrderEditOptionDraftTests` 的 `submissionIntents_名稱主檔_寫入並選起`、`submissionIntents_無卡付款方式_選起並連到訂單來源`、`submissionIntents_匯款付款方式_寫入分類` | 接手 | `OrderEditAddOptionTests` 的 `addOption_名稱主檔_寫入並選起後回到表單`、`addOption_無卡付款方式_選起並連到訂單來源`、`addOption_匯款付款方式_寫入分類`。輸入內容改由共用 Store 保存，畫面不再有草稿型別 |
| `OrderEditOptionDraftTests.submissionIntents_寫入失敗_說明原因並可以放棄` | 接手 | `OrderEditAddOptionTests` 的 `addOption_寫入失敗_保留輸入並說明原因`、`addOption_失敗後再送_寫入並選起` |
| `OrderEditRouteTests.routeAfterSubmission_每一種主檔_只有付款方式留在清單` | 行為改變 | 四種主檔成功後都回到表單：`OrderEditAddOptionTests.addOption_名稱主檔_寫入並選起後回到表單` 與 `addOption_無卡付款方式_選起並連到訂單來源` |
| `OrderEditRouteTests` 的 `visibleRoute_不能編輯_沒有目的地`、`visibleRoute_選擇器與照片檢視器_選擇器優先` | 改名 | `visiblePath_不能編輯_沒有目的地`、`visiblePath_選擇器與照片檢視器_選擇器優先`；新增頁開著時路徑有兩層，不再是單一目的地，由新的 `visiblePath_新增選項中_選擇器上面是新增選項頁` 驗證 |
| `DashboardRecentOrderTests.rowContent_沒有商品_顯示和訂單頁相同的替代文字`、`OrderListViewStateTests.init_沒有商品與不能合併的訂單_顯示替代文字並停用合併` | 改名 | `rowContent_沒有商品_和訂單頁一樣沒有摘要`、`init_沒有商品與不能合併的訂單_沒有摘要並停用合併`；資料只回報沒有商品，文字由畫面依語言決定 |
| `CampaignDetailViewStateTests.displayItemSummary_沒有商品_使用訂單清單的文字` | 行為不再存在 | 開團詳情不再自己組替代文字，和訂單列使用同一個字串。兩種語言的文字由 `LocalizationCatalogAppLanguageTests` 驗證，訂單列的畫面由快照驗證 |
| `PrivacyManifestTests.propertyList_應用程式初始設定_啟用分析收集` | 行為改變 | `propertyList_應用程式初始設定_預設不收集`，三個收集開關都要是關閉 |
| `AppLaunchConfiguratorFirebaseTests.configure_一般啟動_提供者早於初始化` | 改名 | `configure_一般啟動_初始化之前設定`，另外確認保存的選擇在初始化之前與之後套用 |
| `BLUITestConfigurationTests.initialSettings_沒有帶設定旗標_使用預設值` | 改名 | `initialSettings_沒有帶設定旗標_使用預設值而且不同意收集` |
| `LaunchBlockReasonTests.confirmationButtonTitle_每一種動作_說明後果` (這個 change 新增，沒有發佈過) | 行為不再存在 | 沒有會清除資料的動作之後，確認的按鈕都是「繼續」。要不要以警示樣式呈現由 `isDestructive_每一種動作_之後看不到現在的資料才警示` 驗證 |
| UI 測試 `OrderEditAddOptionUITests` 的 `testAddOrderSourceTapped_從訂單來源選擇器輸入名稱新增_關閉選擇器並選取新來源`、`testAddPaymentMethodTapped_從付款方式選擇器新增_回到選擇器且表單保留` | 行為改變 | `testAddOptionSubmitted_從訂單來源選擇器輸入名稱新增_回到表單並選取新來源`、`testAddOptionSubmitted_從付款方式選擇器新增_回到表單並選取新項目` |
| `EmptyLegacyStoreTests` 的 `perform_選擇維持空白_兩邊都沒有訂單`、`perform_維持空白而空間不夠_說明需要的空間並保留訂單` | 行為改變 | `perform_選擇不還原並繼續_移開保留後從空白開始`、`perform_不還原並繼續而空間不夠_說明需要的空間並保留訂單` |

## 缺口

| 項次 | 行為 | 來源 | 目前的狀況 |
| --- | --- | --- | --- |
| 1 | 一次更新數百筆訂單的狀態 | 被刪的 `OrderServiceBatchWritesTests.updateStatus_大型批次只指定三筆_完整保留其餘狀態並抽樣照片` (500 筆) 與 `updateStatus_三百筆既有訂單_全部改為已確認` | 只改指定的訂單、只寫入一次與失敗時全部不變都有測試，最多四筆。共用模組依編號逐筆讀取與更新，沒有隨筆數改變的路徑，所以沒有補測試 |
| 2 | 確認「不還原並繼續」之後，移開共用資料庫的途中終止 | 這個 change 新增的動作 | 沒有從這個確認開始的測試。移開的前後終止由 `SharedPrimaryRecoveryTests.perform_移開途中終止_下次啟動移開後顯示復原畫面` 驗證，走的是同一個移開流程；移開後從空白開始與原本的訂單仍保留，由 `EmptyLegacyStoreTests.perform_選擇不還原並繼續_移開保留後從空白開始` 驗證 |
