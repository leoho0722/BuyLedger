# 被刪測試的對照

每個被刪的測試檔一張表，「處理」一欄的意思：

- 接手：其他測試驗證同一個行為，寫出測試名稱。共用模組的測試前面標 Kotlin。
- 平台測試：行為留在 iOS，由 iOS 的測試驗證。
- 改名：同一個測試換了名稱或檔案。
- 行為不再存在：這個行為隨架構移除，寫出理由。
- 沒有接手：核對當時還沒有測試驗證，處理方式在同一組最後的「缺口的處理」。

測試方法的名稱不變、只搬到另一個測試類別的 14 個不列在表內，行為仍由同名的測試驗證。

由一個子代理逐一對照、另一個子代理核對，缺口由主對話處理。

## 第 1 組：總覽、分析、匯率與根層級

對照檔的案例由 Kotlin `DashboardStatsParityTest.compute_所有案例_和對照檔相同`、`InsightsStatsParityTest.compute_所有案例_和對照檔相同` 與 `RevenueAttributionParityTest.compute_所有案例_和對照檔相同` 逐一比對，這三個類別在建置時由對照檔產生。下表引用案例時寫「對照案例」加案例名稱。

總覽與分析的輸出改由根層級的 `dashboardOutput`、`insightsOutput` 接住，改名的測試都從這兩個事件開始。頁面的輸出轉成這兩個事件由 `RootFeatureTabStoresTests.dashboard_前往全部訂單_兩條路徑得到同一個根層事件`、`RootFeatureTabStoresTests.dashboard_重新整理_兩條路徑得到同一個根層事件`、`RootFeatureTabStoresTests.insights_前往全部訂單_兩條路徑得到同一個根層事件` 與 `RootFeatureTabStoresTests.insights_重新整理_兩條路徑得到同一個根層事件` 驗證。

### `FxRateSnapshotTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `twdRate_查詢新台幣_回傳一` | 接手 | Kotlin `ExchangeConversionTest.twdAmount_以來源幣別為基準與新台幣_相乘或原樣回傳`、Kotlin `FxStoreTest.send_還沒讀到匯率時選新台幣_換算金額等於輸入金額` (匯率是 1) |
| `twdRate_新台幣為基準_回傳指定幣別匯率的倒數` | 接手 | Kotlin `FxStoreTest.results_讀到匯率_顯示換算金額與匯率清單` (0.125 顯示 8，0.2 顯示 5) |
| `twdRate_指定幣別為基準_回傳快照中的新台幣匯率`、`twdAmount_指定幣別為基準_乘上新台幣匯率`、`twdAmount_新台幣金額_原樣回傳` | 接手 | Kotlin `ExchangeConversionTest.twdAmount_以來源幣別為基準與新台幣_相乘或原樣回傳`；共用模組的匯率就是金額 1 的換算結果 |
| `twdRate_無可用換算路徑_回傳空值`、`twdAmount_沒有可用匯率_回傳空值` | 接手 | Kotlin `ExchangeConversionTest.twdAmount_沒有可用的匯率_沒有結果` |
| `twdAmount_新台幣為基準且除得盡_剛好是整數` | 接手 | Kotlin `ExchangeConversionTest.twdAmount_除得盡的匯率_得到精確的整數` |

### `MigrationFormulaCheckTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `perform_月份的合計不同_記下月份且不重複記錄` | 接手 | 月份合計的對照已隨 Swift 的月份公式移除；同一項不同只累計次數、不重複記錄由 `MigrationFormulaCheckTests.run_同一筆訂單再次不同_只累計次數且不重建` 驗證 |
| `perform_對照進行中_不擋存檔且以西曆與裝置時區劃分月份` | 接手 | 劃分月份的部分已移除；不擋存檔由 `MigrationFormulaCheckTests.perform_對照進行中_不擋存檔且已計入一次` 驗證 |

### `MonthlyFormulaProbeTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `mismatches_台北時區的手算結果_兩個月都相同`、`mismatches_洛杉磯時區的手算結果_合計在同一個月` | 行為不再存在 | 總覽只剩共用模組的公式，沒有另一份月份合計可以對照；依時區劃分月份由 Kotlin `DashboardStatsTest.calculate_月底的同一個時間_依時區算進本月或上月` 與兩個時區的對照案例驗證 |
| `mismatches_一項結果錯誤_只記錄月份與項目名稱`、`mismatches_少算一個月_列出那個月的每一項`、`mismatches_有無法計算的訂單_只記錄一次原因`、`mismatches_沒有訂單_不計算並回傳空的結果` | 行為不再存在 | 月份合計的對照已移除；逐筆訂單的對照仍在，由 `FormulaComparisonTests.formulaMismatch_數值不同與缺少項目_逐項列出名稱`、`FormulaComparisonTests.mismatches_獲利的捨入不同_只指出訂單編號與獲利`、`FormulaComparisonTests.mismatches_有無法計算的訂單_指出各自的原因` 與 `FormulaComparisonTests.mismatches_沒有訂單_回傳空的結果` 驗證 |

### `AISummaryFeatureTests`

各種結束方式顯示的文字都由 `AISummaryViewStateTests.init_各種失敗類別_對映成對應的文字` 驗證，下表只列流程的接手測試。

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `task_收到多段摘要_依序累積並標記完成` | 接手 | Kotlin `AiSummaryStoreTest.send_開始後收到多段文字_依序累加並標記完成` |
| `task_State帶供應商與模型_以該供應商讀取金鑰並送出請求` | 接手 | Kotlin `AiSummaryStoreTest.send_開始_以供應商的金鑰送出一次請求`、`AISummaryStoreFactoryTests.make_串流送出兩段文字_請求內容正確且文字到達畫面` |
| `task_缺少API金鑰_顯示設定未完成訊息` | 接手 | Kotlin `AiSummaryStoreTest.send_沒有設定金鑰_顯示未設定而且不送出請求` |
| `task_服務回報金鑰無效_顯示驗證失敗訊息`、`task_串流以各種錯誤結束_顯示對應的失敗訊息` | 接手 | Kotlin `AiSummaryStoreTest.send_產生器回報各種失敗_顯示對應的原因`、`SharedAiSummaryGeneratorTests.generate_串流失敗_交回對應的類別` |
| `task_收到部分內容後傳輸失敗_保留內容並顯示連線錯誤` | 接手 | Kotlin `AiSummaryStoreTest.send_收到部分文字後連線失敗_保留文字並顯示失敗` |
| `closeTapped_串流進行中_取消串流並關閉摘要` | 接手 | Kotlin `AiSummaryStoreTest.send_產生中點選關閉_取消產生並要求關閉`、`SharedAiSummaryGeneratorTests.generate_呼叫端取消_停止串流`、`AISummaryStoreFactoryTests.send_點關閉_交出關閉要求`、`RootFeatureAISummaryProjectionTests.orders_點摘要的關閉_收起sheet並關閉Store一次` |
| `task_串流超過總時限_保留部分內容並標記截斷` | 接手 | Kotlin `AiSummaryStoreTest.send_超過30秒仍在產生_保留文字並標記截斷`、`AISummaryViewStateTests.init_到達時間上限_保留文字並附上截斷說明` |
| `task_串流沒有任何片段就結束_顯示失敗訊息` | 接手 | Kotlin `AiSummaryStoreTest.send_沒有任何文字就結束_顯示失敗` |
| `task_串流逾時且沒有任何片段_顯示失敗而非截斷` | 接手 | Kotlin `AiSummaryStoreTest.send_超過30秒沒有內容_顯示失敗而不是截斷` |
| `task_串流只有空白內容就結束_顯示失敗訊息並保留空白內容` | 接手 | Kotlin `AiSummaryStoreTest.send_只有空白就結束_顯示失敗並保留空白` |
| `failureMessage_有錯誤原因_沿用該原因` | 接手 | `AISummaryViewStateTests.init_各種失敗類別_對映成對應的文字` |
| `failureMessage_無錯誤原因_退回通用提示` | 行為不再存在 | 共用模組的失敗狀態一定帶原因，沒有缺少原因的情況 |

### `AISummaryServiceTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `apiKey_設定來源含Anthropic金鑰_回傳金鑰並記錄查詢鍵` | 接手 | 供應商對應的金鑰名稱與只讀一次：Kotlin `AiCredentialResolverTest.resolve_有內建金鑰_回傳金鑰`；從設定來源讀出：`SharedBuiltInCredentialReaderTests.read_有金鑰_交回金鑰`、`PlatformBindingsAssemblyTests.makeAiCapabilities_覆寫依賴_呼叫覆寫的服務` |

### `RootFeatureAISummaryProjectionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `more_偏好改動時已開啟的摘要_保留原模型` | 接手 | `RootFeatureAISummaryProjectionTests.more_偏好改動時已開啟的摘要_保留原本的Store` (沿用同一個 Store，不建立也不關閉) |

### `RootFeatureAppShellTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `more_設定改語言_殼層偏好與更多頁投影同步` | 接手 | 殼層：`RootFeatureAppShellTests.more_設定改語言_殼層偏好同步`；保存與通知父層：Kotlin `SettingsStoreTest.send_選擇語言_保存整份設定並通知父層`。更多頁不再持有偏好的投影 |
| `more_設定改月目標_總覽目標同步` | 接手 | Kotlin `SettingsStoreTest.send_修改月目標_保存正規化的目標並通知父層`、Kotlin `DashboardStoreTest.preferences_外部修改月目標_進度重新計算`；從設定頁改到總覽顯示的整條路徑：`DashboardMonthlyGoalUITests.testLaunch_改過月目標後以重設的參數啟動_總覽顯示預設月目標` |

### `RootFeatureCampaignsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `campaigns_載入開團清單_同步訂單總覽與分析投影` | 接手 | 訂單：`RootFeatureCampaignsTests.campaigns_載入開團清單_同步訂單投影`；總覽與分析改為直接訂閱共用資料庫：Kotlin `DashboardStoreTest.results_混合狀態的開團_依清單順序彙總進行中的開團`、Kotlin `InsightsStoreTest.results_開團改變_毛利排行依最新的開團排列` |
| `campaigns_切換開團收款狀態_更新所有頁面的訂單` | 接手 | 訂單與開團：`RootFeatureCampaignsTests.campaigns_切換開團收款狀態_更新訂單與開團頁的訂單`；總覽與分析：Kotlin `DashboardStoreTest.results_顯示中新增本月訂單_直接換成新的統計`、Kotlin `InsightsStoreTest.results_顯示中訂單改變_直接換成新的統計` |

### `RootFeatureCascadeTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `orders_寫入子層處理三種調整_同次更新開團與總覽分析投影` | 接手 | 開團：`RootFeatureCascadeTests.orders_寫入子層處理三種調整_同次更新開團投影`；總覽與分析同一次換成兩份新內容：Kotlin `DashboardStoreTest.results_訂單先讀到新的序號_開團追上後以新的兩份內容計算一次`、Kotlin `InsightsStoreTest.results_訂單先讀到新的序號_開團追上後以新的兩份內容計算一次` |

### `RootFeatureDeepLinksTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `dashboard_點選總覽開團_切至開團頁並推入該團詳情` | 改名 | `RootFeatureDeepLinksTests.dashboardOutput_點選總覽開團_切至開團頁並推入該團詳情` |
| `dashboard_點選新增訂單_切至訂單頁並開啟表單` | 改名 | `RootFeatureDeepLinksTests.dashboardOutput_點選新增訂單_切至訂單頁並開啟表單` |
| `dashboard_點選檢視全部訂單_切至訂單頁` | 改名 | `RootFeatureDeepLinksTests.dashboardOutput_點選檢視全部訂單_切至訂單頁` |
| `insights_點選洞察開團_切至開團頁並推入該團詳情` | 改名 | `RootFeatureDeepLinksTests.insightsOutput_點選洞察開團_切至開團頁並推入該團詳情` |
| `insights_點選洞察分類_切至訂單頁並篩選分類` | 改名 | `RootFeatureDeepLinksTests.insightsOutput_點選洞察分類_切至訂單頁並篩選分類` |
| `dashboard_總覽出現時重新整理_經主檔目錄後請求訂單且不重讀設定` | 接手 | 根層級：`RootFeatureDeepLinksTests.dashboardOutput_總覽要求重新整理_經主檔目錄後請求訂單且不重讀設定`；畫面出現時送出要求：Kotlin `DashboardStoreTest.send_第一次讀取中畫面出現_只通知父層` |
| `orders_更多頁已開啟設定時前往人工智慧設定_保留既有設定頁與欄位` | 接手 | `RootFeatureDeepLinksTests.orders_更多頁已開啟設定時前往人工智慧設定_保留既有設定頁`；欄位在設定頁的共用 Store 裡，同一個 Store 沒有關閉就會保留 |

### `RootFeatureDefaultCurrencyTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `dashboard_預設日圓開新訂單_草稿為日圓且未修改` | 改名 | `RootFeatureDefaultCurrencyTests.dashboardOutput_預設日圓開新訂單_草稿為日圓且未修改` |

### `RootFeatureDetailNavigationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `insights_詳情已有訂單時開類別深連結_清空路徑而不改開其他訂單` | 改名 | `RootFeatureDetailNavigationTests.insightsOutput_詳情已有訂單時開類別深連結_清空路徑而不改開其他訂單` |
| `insights_類別導覽命中目前詳情_保留路徑識別值` | 改名 | `RootFeatureDetailNavigationTests.insightsOutput_類別導覽命中目前詳情_保留路徑識別值` |
| `insights_類別導覽排除仍存在詳情_清空路徑` | 改名 | `RootFeatureDetailNavigationTests.insightsOutput_類別導覽排除仍存在詳情_清空路徑` |

### `RootFeatureForegroundTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `appLock_回到前景_更多頁辨識類型同步` | 沒有接手 (部分) | App 鎖定的辨識類型、開團與訂單的日期：`RootFeatureForegroundTests.appLock_回到前景_辨識類型同步而且設定頁不重建`；設定頁開啟時讀取裝置的辨識類型：`SettingsStoreFactoryTests.make_沒有保存過設定_顯示預設偏好`；總覽與分析收到前景事件後重算：Kotlin `DashboardStoreTest.events_跨月後回到前景_改為新月份的統計`、Kotlin `InsightsStoreTest.events_回到前景_重新計算`；前景訊號轉成事件：`PlatformBindingsAssemblyTests.makeEnvironmentEvents_覆寫依賴_回報兩種事件`。送出前景訊號的一行沒有測試，見「缺口的處理」 |

### `RootFeatureLoadCancellationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `insights_發起讀取的工作被取消_載入旗標卡住且之後請求不再讀取` | 接手 | `RootFeatureLoadCancellationTests.orders_發起讀取的工作被取消_載入旗標卡住且之後請求不再讀取`；分析頁的讀取改由共用 Store 自己持有，不再由畫面的工作發起 |

### `RootFeatureLoadRequestsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `dashboard_首次載入失敗後重試_轉送一次載入並同步所有頁面` | 接手 | `RootFeatureLoadRequestsTests.dashboardOutput_首次載入失敗後重試_轉送一次載入並同步訂單`、Kotlin `DashboardStoreTest.send_讀取失敗後隔天重試_重新讀取並以當時的日期計算` |
| `insights_首次載入失敗後重試_轉送一次載入並同步所有頁面` | 接手 | `RootFeatureLoadRequestsTests.insightsOutput_首次載入失敗後重試_轉送一次載入並同步訂單`、Kotlin `InsightsStoreTest.send_讀取失敗後隔天重試_重新讀取並以當時的日期計算` |

### `RootFeatureLookupCatalogFailuresTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `insights_上次付款方式讀取失敗後重新整理_重新單次讀取並保留空付款方式` | 改名 | `RootFeatureLookupCatalogFailuresTests.insightsOutput_上次付款方式讀取失敗後重新整理_重新單次讀取並保留空付款方式` |
| `dashboard_重新整理時部分主檔失敗_只更新成功來源並獨立處理訂單` | 改名 | `RootFeatureLookupCatalogFailuresTests.dashboardOutput_重新整理時部分主檔失敗_只更新成功來源並獨立處理訂單` |

### `RootFeatureLookupCatalogRequestsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `dashboard_重新整理時主檔已載入_略過主檔讀取並保留原目錄` | 改名 | `RootFeatureLookupCatalogRequestsTests.dashboardOutput_重新整理時主檔已載入_略過主檔讀取並保留原目錄` |

### `RootFeatureLookupCatalogTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `dashboard_主檔與訂單載入後首次新增_表單含兩個主檔類別` | 改名 | `RootFeatureLookupCatalogTests.dashboardOutput_主檔與訂單載入後首次新增_表單含兩個主檔類別` |

### `RootFeatureNewOrderOptionsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `dashboard_總覽新增訂單_帶入相同主檔與進行中開團` | 改名 | `RootFeatureNewOrderOptionsTests.dashboardOutput_總覽新增訂單_帶入相同主檔與進行中開團` |
| `dashboard_總覽新增訂單且結單日已過_排除過期開團` | 改名 | `RootFeatureNewOrderOptionsTests.dashboardOutput_總覽新增訂單且結單日已過_排除過期開團` |

### `RootFeatureOrderFiltersTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `insights_點選分類且有殘留其他篩選_重設篩選並保留符合路徑` | 改名 | `RootFeatureOrderFiltersTests.insightsOutput_點選分類且有殘留其他篩選_重設篩選並保留符合路徑` |
| `insights_點選分類_只篩分類且不自動開啟詳情` | 改名 | `RootFeatureOrderFiltersTests.insightsOutput_點選分類_只篩分類且不自動開啟詳情` |

### `RootFeatureSharedOrdersTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `orders_收到載入回應_同次更新開團與總覽分析投影` | 接手 | 開團：`RootFeatureSharedOrdersTests.orders_收到載入回應_同次更新開團投影`；總覽與分析：Kotlin `DashboardStoreTest.results_本月與上月各一筆訂單_只計本月並和上月比較`、Kotlin `InsightsStoreTest.results_三筆訂單_顯示過去12個月的統計` |
| `orders_收到載入失敗_同次更新首頁與分析載入投影` | 接手 | 訂單：`RootFeatureSharedOrdersTests.orders_收到載入失敗_同次更新載入狀態`；總覽與分析：Kotlin `DashboardStoreTest.results_第一次讀取失敗_顯示讀取失敗`、Kotlin `InsightsStoreTest.results_第一次讀取失敗_顯示讀取失敗` |
| `orders_收到儲存成功回應_同次更新開團與總覽分析投影` | 接手 | 開團：`RootFeatureSharedOrdersTests.orders_收到儲存成功回應_同次更新開團投影`；總覽與分析：Kotlin `DashboardStoreTest.results_顯示中新增本月訂單_直接換成新的統計`、Kotlin `InsightsStoreTest.results_顯示中訂單改變_直接換成新的統計` |

### `RootFeatureTabSelectionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `tabSelected_設定頁非空時切到訂單_保留更多路徑與設定狀態` | 接手 | `RootFeatureTabSelectionTests.tabSelected_設定頁非空時切到訂單_保留更多路徑與設定頁Store` |

### `RootFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_注入已保存設定_殼層與更多頁持有偏好與版本` | 接手 | `RootFeatureTests.init_注入已保存設定_殼層持有偏好而且更多頁持有版本`；設定頁第一個狀態就是保存的內容：Kotlin `SettingsStoreTest.makeSettingsStore_已有保存的設定_第一個狀態就是保存的內容` |
| `init_已保存月目標_總覽首幀使用該目標` | 接手 | Kotlin `DashboardStoreTest.makeDashboardStore_已有保存的月目標_第一次顯示就採用` |

### `RootFeatureToolLoadCancellationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `orders_匯率頁讀取中要求人工智慧設定_取消已移除工具的讀取` | 接手 | 仍由 Swift 管理的頁面：`RootFeatureToolLoadCancellationTests.orders_訂單來源頁讀取中要求人工智慧設定_取消已移除工具的讀取`；匯率頁被換成設定頁時關閉 Store：`RootFeatureDeepLinksTests.orders_更多頁已有頁面時前往開啟人工智慧設定_只留設定頁`；關閉時取消讀取：Kotlin `FxStoreTest.close_讀取匯率中_取消讀取` |

### `CampaignIntegrationNavigationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `dashboard_載入後點選開團卡_切換分頁並推入指定詳情` | 接手 | 導覽：`CampaignIntegrationNavigationTests.dashboardOutput_載入後點選開團卡_切換分頁並推入指定詳情`；總覽的開團卡內容：Kotlin `DashboardStoreTest.results_混合狀態的開團_依清單順序彙總進行中的開團` |
| `dashboard_詳情A顯示中點選開團卡B_堆疊只剩B` | 改名 | `CampaignIntegrationNavigationTests.dashboardOutput_詳情A顯示中點選開團卡B_堆疊只剩B` |

### `DashboardFeatureDateContextTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `task_舊日期脈絡存在時畫面出現_覆寫為注入的日期與行事曆` | 接手 | Kotlin `DashboardStoreTest.send_顯示統計時畫面再次出現_以當時的時間重新計算`、Kotlin `DashboardStoreTest.events_改時區後收到重大時間變更_以新時區計算` |
| `retryTapped_載入失敗且有舊日期脈絡時點擊重試_覆寫為注入的日期與行事曆`、`retryTapped_載入失敗隔天早上重試_記錄日期先更新且月份數字取五月` | 接手 | Kotlin `DashboardStoreTest.send_讀取失敗後隔天重試_重新讀取並以當時的日期計算`；只計本月：Kotlin `DashboardStoreTest.results_本月與上月各一筆訂單_只計本月並和上月比較` |

### `DashboardFeatureScreenStateTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `screenState_失敗且無日期_顯示失敗畫面` | 接手 | Kotlin `DashboardStoreTest.results_第一次讀取失敗_顯示讀取失敗`、`DashboardViewStateTests.init_各種讀取結果_對映成對應畫面` |
| `screenState_載入中且有日期_顯示載入骨架` | 接手 | Kotlin `DashboardStoreTest.send_開始讀取後還沒有結果_維持載入中`、Kotlin `DashboardStoreTest.results_只讀到開團_維持載入中`、`DashboardViewStateTests.init_各種讀取結果_對映成對應畫面` |
| `screenState_已載入三筆訂單但無日期_顯示載入骨架` | 接手 | 還沒有日期的狀態改成還沒算完：Kotlin `DashboardStoreTest.results_本月與上月各一筆訂單_只計本月並和上月比較` (讀到訂單、還沒算完時仍是載入中)、`DashboardViewStateTests.init_各種讀取結果_對映成對應畫面` |
| `screenState_已載入零筆訂單但無日期_顯示載入骨架` | 行為不再存在 | 沒有訂單時不需要日期也不必計算，讀到後直接顯示首次使用的內容 |
| `screenState_已載入零筆訂單且有日期_顯示首次使用畫面` | 接手 | Kotlin `DashboardStoreTest.results_沒有訂單_顯示首次使用的內容`、`DashboardViewStateTests.init_各種讀取結果_對映成對應畫面` |
| `screenState_已載入三筆訂單且有日期_顯示總覽數字`、`stats_每個月各一筆訂單_只計入本月並以上月為比較` | 接手 | Kotlin `DashboardStoreTest.results_本月與上月各一筆訂單_只計本月並和上月比較`、`DashboardViewStateTests.init_總覽統計_欄位逐一對映` |
| `stats_記錄日期之後新增本月訂單_本月營業額立即重算` | 接手 | Kotlin `DashboardStoreTest.results_顯示中新增本月訂單_直接換成新的統計` |
| `stats_跨月回到前景後_記錄日期改為新月份且前月訂單計入上月` | 接手 | Kotlin `DashboardStoreTest.events_跨月後回到前景_改為新月份的統計` |
| `stats_月目標改變_目標進度立即重算` | 接手 | Kotlin `DashboardStoreTest.preferences_外部修改月目標_進度重新計算` |

### `DashboardFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `task_畫面出現_轉成刷新委派` | 接手 | Kotlin `DashboardStoreTest.send_第一次讀取中畫面出現_只通知父層` |
| `retryTapped_點擊重試_轉成刷新委派` | 接手 | Kotlin `DashboardStoreTest.send_讀取失敗後隔天重試_重新讀取並以當時的日期計算`、`DashboardStoreBridgeTests.send_重試與點選開團_依序交出輸出` |
| `campaignTapped_點擊進行中開團卡_轉成帶開團名稱的委派` | 接手 | Kotlin `DashboardStoreTest.send_點選開團_輸出前往該開團`、`DashboardStoreBridgeTests.send_重試與點選開團_依序交出輸出` |
| `newOrderTapped_點擊建立第一筆訂單_轉成新訂單委派` | 接手 | Kotlin `DashboardStoreTest.send_點選建立第一筆訂單_輸出前往新增訂單`、`AppDestinationTests.init_共用模組的目的地_對映成同一種` |
| `viewAllOrdersTapped_點擊查看全部_轉成查看全部委派` | 接手 | Kotlin `DashboardStoreTest.send_點選查看全部訂單_輸出前往訂單清單`、`DashboardStoreFactoryTests.send_查看全部訂單_交出對映後的輸出` |
| `ongoingCampaignRows_沒有進行中開團_回傳空陣列` | 接手 | Kotlin `DashboardStoreTest.results_只有已結單的開團_開團清單是空的` |
| `ongoingCampaignRows_混合開團狀態_只列進行中且依清單順序`、`ongoingCampaignRows_進行中開團有訂單_彙總訂單數應收已收與到貨`、`ongoingCampaignRows_進行中開團沒有訂單_彙總為零` | 接手 | Kotlin `DashboardStoreTest.results_混合狀態的開團_依清單順序彙總進行中的開團` (含沒有訂單的開團) |

### `DashboardFormulaProbeTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `evaluateMonths_任何月目標_等於手算的四項結果` | 接手 | 對照月份合計的入口已移除，但月份合計的公式仍在共用模組。只計合併結果與分月：對照案例 `merged result counts in its own month`；虧損月份的毛利率：對照案例 `loss against a goal`；毛利率捨入：Kotlin `DashboardStatsTest.calculate_兩個月的毛利率除不盡_差是已捨入毛利率相減`。本月成本含運費與費用：`DashboardLayoutUITests.testPrepareLayoutSnapshot_標準字級_四項KPI兩欄且內容順序固定` (商品成本 11,000、運費 680、費用 165，總覽的成本是 11,845)；Kotlin `DashboardStatsTest.calculate_訂單有運費與費用_成本獲利毛利率都計入` |
| `mismatches_跨月與月份邊界的訂單_兩邊相同` | 行為不再存在 | Swift 的月份公式已移除，沒有另一份可以對照；月份邊界的數字由對照案例 `one millisecond before the month starts in Taipei` 等六個案例驗證，逐筆訂單的對照由 `FormulaComparisonTests.mismatches_各種訂單_兩邊每一項相同` 與 `FormulaComparisonTests.mismatches_手算的訂單_兩邊都等於手算的數值` 驗證 |

### `DashboardStatsComparisonTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `revenueDelta_上月有資料_計算營業額與獲利成長率` | 接手 | Kotlin `DashboardStoreTest.results_本月與上月各一筆訂單_只計本月並和上月比較` |
| `revenueDelta_上月無資料_成長率皆為空值` | 接手 | 對照案例 `at the start of the month in Taipei` 與 `previous month with zero revenue` |
| `profitDelta_上月獲利為負_方向以本月減上月的差額為準` | 接手 | 對照案例 `previous month at a loss` |
| `profitDelta_成長率除不盡_捨入到小數十位` | 接手 | Kotlin `DashboardStatsTest.calculate_成長率除不盡_捨入到小數10位` |
| `marginDelta_毛利率除不盡_為已捨入毛利率的差` | 接手 | Kotlin `DashboardStatsTest.calculate_兩個月的毛利率除不盡_差是已捨入毛利率相減` |

### `DashboardStatsProgressTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `goalProgress_獲利超過目標_進度夾限為一` | 接手 | 對照案例 `goal exceeded` |
| `goalProgress_未設定目標_進度為零` | 接手 | 月目標是 0 而且有獲利的對照案例 `every order status`、Kotlin `DashboardStoreTest.preferences_月目標改成0_沒有目標進度` |
| `goalPercent_各種獲利與目標_捨去小數並夾在範圍內` | 接手 | Kotlin `DashboardStatsTest.calculate_各種獲利與目標_百分比捨去小數並夾在範圍內` |
| `activeCount_只計入進行中狀態_排除報價與已交付` | 接手 | 對照案例 `every order status` |
| `recentOrders_超過四筆_取日期由新到舊的前四筆` | 接手 | Kotlin `DashboardStoreTest.results_五筆訂單_最近的訂單列出四筆` |
| `recentOrders_日期相同_依編號排列` | 接手 | 對照案例 `recent orders on the same date follow the id` |
| `sparkline_沒有訂單_十二個月皆為零` | 接手 | 對照案例 `no orders` |
| `sparkline_本月有獲利_最後一個月等於本月獲利` | 接手 | 對照案例 `at the start of the month in Taipei` |

### `DashboardStatsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_本月兩筆已實現訂單_彙總營業額成本獲利與筆數`、`init_報價取消與已合併訂單_排除於本月彙總` | 接手 | 對照案例 `every order status` |
| `init_合併來源還原為確認狀態_來源仍不計入營業額`、`init_合併結果存在_來源不計入營收` | 接手 | 對照案例 `source still confirmed is not counted twice`、Kotlin `DashboardStatsTest.calculate_連續合併_只計入最後的合併結果` (來源都是已確認狀態) |
| `init_連續合併_只計入最終的合併結果` | 接手 | Kotlin `DashboardStatsTest.calculate_連續合併_只計入最後的合併結果` |
| `init_刪除合併結果_來源恢復計入營收歸屬` | 接手 | 對照案例 `every order status`；合併結果不在清單時，來源就是一般的已確認訂單 |
| `init_取消合併結果_來源維持排除不計營收` | 接手 | Kotlin `DashboardStatsTest.calculate_合併後的訂單已取消_來源維持不計入` (來源都是已確認狀態) |

### `FxFeatureCurrencyCodesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `availableCurrencyCodes_依清單順序_回傳ISO代碼` | 接手 | Kotlin `FxStoreTest.results_讀到幣別清單_補上來源幣別並排序`、`FxViewStateTests.init_已讀到匯率_欄位逐一對映` |

### `FxFeatureDisplayTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `rateSourceSubtitle_無快照_顯示尚未連線` | 平台測試 | 文字與時間的格式化留在 Swift：`FxViewStateTests.rateSourceSubtitle_沒有匯率_顯示尚未連線` |
| `rateSourceSubtitle_有快照_顯示來源與非空時間` | 平台測試 | 文字與時間的格式化留在 Swift：`FxViewStateTests.rateSourceSubtitle_有匯率_顯示來源與非空時間` |

### `FxFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_預設兌換狀態_以韓元與十五萬元開始`、`init_預設兌換狀態_沒有快照與匯率` | 接手 | Kotlin `FxStoreTest.initialState_還沒讀取_來源是韓元而且沒有匯率` |
| `binding_切換來源幣別_依快照重算匯率` | 接手 | Kotlin `FxStoreTest.send_切換來源幣別_以同一份匯率重算` |
| `quickAmountTapped_選取快捷金額_取代目前金額` | 接手 | Kotlin `FxStoreTest.send_改變金額_更新換算金額`；按鈕與欄位文字：`FxInputFocusUITests.testQuickAmountTapped_未聚焦時點按鈕_金額欄顯示該金額` |
| `binding_金額改變_更新新台幣換算金額` | 接手 | Kotlin `FxStoreTest.send_改變金額_更新換算金額`、`FxStoreFactoryTests.send_輸入金額_立即更新且焦點不動` |
| `convertedTWD_匯率倒數除不盡_等於金額除以匯率` | 接手 | Kotlin `FxStoreTest.send_輸入三十三日圓_剛好換算為七點五元` |
| `convertedTWD_來源是新台幣且沒有快照_等於輸入金額`、`displayRate_查詢新台幣且沒有快照_回傳一` | 接手 | Kotlin `FxStoreTest.send_還沒讀到匯率時選新台幣_換算金額等於輸入金額` |
| `ratesListCurrencies_可用幣別包含新台幣_排除新台幣` | 接手 | Kotlin `FxStoreTest.results_讀到幣別清單_補上來源幣別並排序` |
| `currencyPickerTapped_點選幣別按鈕_呈現幣別選擇畫面`、`currencySelected_選取可用幣別_更新幣別並關閉選擇畫面` | 接手 | Kotlin `FxStoreTest.send_開啟選擇器後選定幣別_更新幣別並關閉選擇器` |
| `currencyCodesResponse_載入幣別失敗_保留目前幣別清單` | 接手 | Kotlin `FxStoreTest.results_讀取幣別清單失敗_保留原本的清單` |
| `task_匯率請求傳輸層失敗_結束載入並顯示網路連線異常訊息` | 接手 | Kotlin `FxStoreTest.results_匯率連線失敗_結束載入並帶出失敗類別`、`FxViewStateTests.init_讀取匯率失敗_顯示對應說明` |
| `retryTapped_重新載入_再次取得匯率與幣別` | 接手 | Kotlin `FxStoreTest.send_失敗後重試_重新讀取並恢復內容` |

### `InsightsAttributionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_合併訂單與報價單_只計被合併的原始訂單` | 接手 | 對照案例 `merged sources keep their categories` (分析) 與 `every order status` (營收歸屬，報價單不計入類別) |
| `init_連續合併_各原始訂單只計一次` | 接手 | Kotlin `InsightsStatsTest.calculate_連續合併_類別只計最初的訂單` |
| `init_多類別與無類別訂單_各類別完整計入無類別排除` | 接手 | 對照案例 `category names are trimmed and blank names are skipped` |

### `InsightsFeatureDateContextTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `task_舊日期脈絡存在時畫面出現_覆寫為注入的日期與行事曆` | 接手 | Kotlin `InsightsStoreTest.send_顯示統計時隔天畫面再次出現_以當時的日期重新計算`、Kotlin `InsightsStoreTest.events_改時區後收到重大時間變更_以新時區計算` |
| `retryTapped_載入失敗且有舊日期脈絡時點擊重試_覆寫為注入的日期與行事曆` | 接手 | Kotlin `InsightsStoreTest.send_讀取失敗後隔天重試_重新讀取並以當時的日期計算` |

### `InsightsFeatureDisplayTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `weekdayLabels_尚未記錄日期脈絡_回傳空陣列` | 行為不再存在 | 星期標籤屬於熱度圖，有分析內容時才存在；標籤本身由 `InsightsHeatmapTests.weekdayLabels_各語言_由週一排到週日` 驗證 |
| `costDonutSlices_成本區塊_保留順序並換算金額與色調` | 平台測試 | 標題、色調與金額文字在 Swift 對映：`InsightsAnalyticsTests.costSlices_成本區塊_保留順序並換算金額與色調` |
| `costDonutSlices_費用與固定區塊同名_識別值與標題各自區分` | 平台測試 | 識別值與標題在 Swift 對映：`InsightsAnalyticsTests.costSlices_費用與固定區塊同名_識別值與標題各自區分` |

### `InsightsFeatureScreenStateTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `screenState_載入失敗且未記錄日期_顯示失敗畫面` | 接手 | Kotlin `InsightsStoreTest.results_第一次讀取失敗_顯示讀取失敗`、`InsightsViewStateTests.init_各種讀取結果_對映成對應畫面` |
| `screenState_載入中且已記錄日期_顯示骨架` | 接手 | Kotlin `InsightsStoreTest.send_開始讀取後還沒有結果_維持載入中`、`InsightsViewStateTests.init_各種讀取結果_對映成對應畫面` |
| `screenState_已載入有訂單但未記錄日期_顯示骨架` | 接手 | 還沒有日期的狀態改成還沒算完：Kotlin `InsightsStoreTest.results_三筆訂單_顯示過去12個月的統計` (讀到訂單、還沒算完時仍是載入中)、`InsightsViewStateTests.init_各種讀取結果_對映成對應畫面` |
| `screenState_已載入無訂單且未記錄日期_顯示骨架` | 行為不再存在 | 沒有訂單時不需要日期也不必計算，讀到後直接顯示空狀態 |
| `screenState_已載入無訂單且已記錄日期_顯示空狀態` | 接手 | Kotlin `InsightsStoreTest.results_沒有訂單_顯示空狀態`、`InsightsViewStateTests.init_各種讀取結果_對映成對應畫面` |
| `screenState_已載入有訂單且已記錄日期_顯示分析內容` | 接手 | Kotlin `InsightsStoreTest.results_三筆訂單_顯示過去12個月的統計`、`InsightsViewStateTests.init_分析統計_欄位逐一對映` |
| `refreshDateContext_跨過午夜_三十天走勢最後一段改為隔日` | 接手 | Kotlin `InsightsStoreTest.events_跨過午夜的重大時間變更_走勢最後一段改為隔日` |
| `stats_切換分析期間_走勢與期間總獲利依新期間重算` | 接手 | Kotlin `InsightsStoreTest.send_選擇過去30天_走勢與期間獲利依新期間計算` |
| `stats_訂單改變_總獲利立即重算` | 接手 | Kotlin `InsightsStoreTest.results_顯示中訂單改變_直接換成新的統計` |
| `campaignRanks_開團改變_每團毛利排行依最新開團重算` | 接手 | Kotlin `InsightsStoreTest.results_開團改變_毛利排行依最新的開團排列` |

### `InsightsFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `binding_切換分析區間_保留所選期間` | 接手 | Kotlin `InsightsStoreTest.send_選擇過去30天_走勢與期間獲利依新期間計算`、`InsightsStoreFactoryTests.send_選擇期間_畫面值立即更新` |
| `task_畫面出現_轉成刷新委派` | 接手 | Kotlin `InsightsStoreTest.send_顯示統計時隔天畫面再次出現_以當時的日期重新計算`、`InsightsStoreBridgeTests.send_畫面出現_取得一次重新載入的輸出` |
| `retryTapped_點擊重試_轉成刷新委派` | 接手 | Kotlin `InsightsStoreTest.send_讀取失敗後隔天重試_重新讀取並以當時的日期計算`、`InsightsStoreBridgeTests.send_重試與點選_依序交出輸出` |
| `campaignTapped_點擊毛利排行開團_轉成帶開團名稱的委派` | 接手 | Kotlin `InsightsStoreTest.send_點選開團_輸出前往該開團`、`InsightsStoreFactoryTests.send_出現與點選_交出對映後的輸出` |
| `categoryTapped_點擊類別排行_轉成帶類別名稱的委派` | 接手 | Kotlin `InsightsStoreTest.send_點選類別_輸出前往該類別的訂單`、`InsightsStoreFactoryTests.send_出現與點選_交出對映後的輸出` |

### 缺口的處理

| 項次 | 行為 | 處理 | 測試或理由 |
| --- | --- | --- | --- |
| 1 | App 回到前景時通知共用模組 | 接受 | 只剩 App 進入點的一行呼叫，單元測試執行時不建立 App 的內容。以模擬器操作確認回到前景與改時區後會重算，`12` 移進 `AppSession` 之後由 `AppSessionTests` 保護 |

## 第 2 組：分析、報價、設定與對照檔

下列「對照檔」是 `shared/fixtures/parity/` 的案例檔，由建置時產生的 Kotlin 測試 (`compute_所有案例_和對照檔相同`) 逐案例比對計算結果；括號內是案例名稱。

### `InsightsHeatmapTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `make_今天的訂單_落在最後一週與對應星期` | 接手 | Kotlin 對照檔 `insights-stats` (`campaigns with the same name follow the identifier`)：今天的訂單在最後一週與對應的星期，最高筆數為 1 |
| `make_同一天多筆訂單_最高筆數為該日筆數`、`make_超出顯示週數的訂單_不計入` | 接手 | Kotlin 對照檔 `insights-stats` (`heatmap when the calendar week starts on Sunday`、`heatmap when the calendar week starts on Monday`)：同一天兩筆的最高筆數為 2，九週前的訂單不計入；沒有訂單時最高筆數為 1 由 `no orders` 案例確認 |

三個案例另由 `InsightsStoreParityTests.makeInsightsStore_對照檔的案例_統計和對照檔相同` 經橋接再比對一次。

### `InsightsStatsBreakdownTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `costSegments_零值區塊與未實現訂單_不列入且不累加` | 接手 | Kotlin 對照檔 `insights-stats` (`cost segments skip zero amounts and list fees by name`)：零值的國內運費與已取消的訂單都不列入。原測試用報價中的訂單，這個狀態不計入由對照檔 `revenue-attribution` (`every order status`) 確認 |
| `costSegments_四區塊皆有金額_依序帶對應語意色調`、`costSegments_四固定區塊與三費用_帶入對應語意色調` | 接手 | 順序與金額：Kotlin `InsightsStoreTest.results_五種成本_依種類列出成本結構`；標題與色調：`InsightsAnalyticsTests.init_四固定區塊與三費用_帶入對應標題與語意色調` |
| `costSegments_費用依名稱排序_輪流使用橘粉黃且第四個回到橘`、`costSegments_零值費用_不列入且不佔用輪流色調` | 接手 | 排序與略過零值費用：Kotlin 對照檔 `insights-stats` (`cost segments skip zero amounts and list fees by name`)；輪流的色調：`InsightsAnalyticsTests.init_四項費用_第四項回到橘色` |
| `costSegments_費用與固定區塊同名_各自成區塊` | 接手 | `InsightsAnalyticsTests.costSlices_費用與固定區塊同名_識別值與標題各自區分` |
| `init_第一名為分母_負獲利類別比例為零` | 接手 | Kotlin 對照檔 `insights-stats` (`category at a loss has no ratio`) |
| `init_第一名獲利為零或負_各類別比例全為零` | 接手 | 為零：Kotlin `InsightsStatsTest.calculate_第一名類別獲利為零_比例都是零`；為負：Kotlin 對照檔 `insights-stats` (`every category at a loss`) |
| `campaignProfitRanking_依毛利遞減且排除無訂單開團_名次由一起算` | 接手 | `InsightsStoreFiguresTests.campaignRanks_依毛利遞減且排除無訂單開團_名次由一起算` |
| `campaignProfitRanking_毛利相同_依名稱排列` | 接手 | `InsightsStoreFiguresTests.campaignRanks_毛利相同_依名稱排列` |
| `campaignProfitRanking_毛利與名稱都相同_依編號排列` | 接手 | `InsightsStoreFiguresTests.campaignRanks_毛利與名稱都相同_依編號排列` |
| `campaignProfitRanking_名稱只差Unicode形式_依純量值排列` | 接手 | `InsightsStoreFiguresTests.campaignRanks_名稱只差Unicode形式_依純量值排列` |
| `campaignProfitRanking_全部開團都虧損_比例為零` | 接手 | Kotlin 對照檔 `insights-stats` (`every campaign at a loss`) |

### `InsightsStatsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `trendBuckets_三十天區間_產生三十段逐日且合計為總獲利` | 接手 | Kotlin 對照檔 `insights-stats` (`thirty days across the start of daylight saving time`、`thirty days across the end of daylight saving time`)：30 段的標籤、金額與合計 |
| `trendBuckets_六與十二個月區間_最後一段為基準月標籤`、`trendRatio_上期有訂單_為本期減上期除以上期絕對值` | 接手 | Kotlin 對照檔 `insights-stats` (`six months stepping back from the last day of March`、`twelve months stepping back from the last day of March`) |
| `trendRatio_上期無訂單_無比較值` | 接手 | Kotlin `InsightsStoreTest.results_三筆訂單_顯示過去12個月的統計`；Kotlin 對照檔 `insights-stats` 中上期沒有訂單的案例 |
| `trendRatio_上期合計為零_無比較值` | 接手 | Kotlin 對照檔 `insights-stats` (`previous period whose profits cancel out`) |
| `trendRatio_上期為負_依差額與上期絕對值計算` | 接手 | Kotlin `InsightsStatsTest.calculate_上期虧損_成長率以上期絕對值為分母` |
| `trendRatio_比值除不盡_捨入到小數十位` | 接手 | `InsightsStoreFiguresTests.profitChange_比值除不盡_捨入到小數十位` |
| `totalProfit_十二個月區間_等於各段小數精確加總` | 接手 | Kotlin `InsightsStatsTest.totalProfit_各段有十八位小數_精確加總` |

### `MoreFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `entrySelected_返回後再進入匯率頁_重設輸入與載入狀態` | 接手 | 再進入時建立新的 Store：`MoreFeatureTests.entrySelected_返回後再進入匯率頁_建立新的Store`；新 Store 的輸入是預設值：Kotlin `FxStoreTest.initialState_還沒讀取_來源是韓元而且沒有匯率` |
| `entrySelected_返回後再進入報價頁_重設試算輸入與匯率來源` | 接手 | `MoreFeatureTests.entrySelected_返回後再進入報價頁_建立新的Store`；Kotlin `QuoteStoreTest.initialState_還沒讀取_來源是韓元而且數值都是零` |
| `entrySelected_推入設定頁_帶入偏好版本與辨識類型` | 接手 | 清空原本的路徑並傳入版本：`MoreFeatureTests.entrySelected_推入設定頁_以App版本建立Store一次`；偏好：`SettingsStoreFactoryTests.make_設定服務保存過的設定_讀出相同內容`；辨識類型與版本顯示在畫面值：`SettingsStoreFactoryTests.make_沒有保存過設定_顯示預設偏好` |

### `MoreFeatureToolLoadCancellationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `entrySelected_匯率頁讀取中返回入口_取消讀取且不接收匯率回應`、`entrySelected_匯率頁讀取中改選報價_取消舊讀取且不接收匯率回應` | 接手 | 離開或改選時關閉 Store：`MoreFeatureTests.toolSelected_匯率改選報價再返回_兩個Store各關閉一次` (替身的 Store)；關閉時取消讀取且不回報：Kotlin `FxStoreTest.close_讀取匯率中_取消讀取`。正式工廠把兩段接起來的部分沒有測試，見「缺口的處理」 |
| `entrySelected_報價頁讀取中返回入口_取消讀取且不接收匯率回應` | 接手 | `MoreFeatureTests.toolSelected_匯率改選報價再返回_兩個Store各關閉一次`；Kotlin `QuoteStoreTest.makeQuoteStore_建立後_立刻開始讀取而且關閉後停止`。正式工廠的部分同上一列 |

### `OrdersFeaturePerformanceTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `testDashboardStats_千筆訂單_耗時未超過退化門檻` | 沒有接手 | 見「缺口的處理」 |

### `QuoteFeatureBreakdownTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `breakdownItems_有國內運費與費用_逐項列出且相加等於總成本`、`breakdownItems_四筆費用_依明細順序輪流使用橘粉紅黃再橘` | 接手 | 順序、金額與合計：Kotlin `QuoteEstimateTest.estimate_含運費與費用_明細依固定順序排列`；標題與色調：`QuoteViewStateTests.init_算出售價_明細標題與色調依種類決定` |
| `breakdownItems_含來源國當地運費_列出折算後的新台幣金額` | 接手 | Kotlin `QuoteEstimateTest.estimate_含來源國當地運費_換算並計入國外刷卡基準`；標題與色調同上 |
| `breakdownItems_可用比例用盡_沒有明細` | 接手 | Kotlin `QuoteEstimateTest.estimate_目標毛利用盡可分配的比例_回報算不出售價`：結果只有原因，沒有明細 |

### `QuoteFeatureCurrencyCodesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `availableCurrencyCodes_依清單順序_回傳ISO代碼` | 接手 | Kotlin `QuoteStoreTest.send_已有匯率時再次出現_只重讀幣別清單`；`QuoteViewStateTests.init_已選來源與費用_欄位逐一對映` |

### `QuoteFeatureDisplayTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `costShare_總成本大於一_回傳項目占比` | 接手 | Kotlin `QuotePricingTest.costShare_總成本超過一元_占總成本的比例` |
| `costShare_總成本不足一_以一作為分母` | 接手 | Kotlin `QuotePricingTest.costShare_總成本不足一元_以一當分母`；Kotlin `QuoteEstimateTest.estimate_總成本不足一元_長條比例以一元為分母` |
| `costShare_有收款基準費用_分母為含費用的總成本` | 接手 | Kotlin `QuoteEstimateTest.estimate_總成本不足一元_長條比例以一元為分母`：分母是含收款基準費用的 720 |
| `costShare_項目與總成本皆為零_回傳零` | 接手 | Kotlin `QuotePricingTest.costShare_總成本不足一元_以一當分母`；Kotlin `QuoteEstimateTest.estimate_商品金額為零_售價是零而且沒有獲利` |

### `QuoteFeatureFeeEntriesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `paymentMethodSelected_已選訂單來源_帶入來源與付款方式的費用` | 接手 | Kotlin `QuoteStoreFeesTest.send_選定訂單來源與付款方式_各帶入設定的費用` |
| `paymentMethodSelected_尚未選訂單來源_狀態不變` | 接手 | Kotlin `QuoteStoreFeesTest.send_還沒選訂單來源時選定付款方式_狀態不變` |
| `orderSourceSelected_付款方式仍被新來源接受_保留付款方式並換上新組合費用` | 接手 | Kotlin `QuoteStoreFeesTest.send_改選也接受付款方式的來源_保留付款方式並換成新的費用` |
| `orderSourceSelected_付款方式不被新來源接受_清空付款方式並移除其費用` | 接手 | Kotlin `QuoteStoreFeesTest.send_改選不接受付款方式的來源_清空付款方式與帶入的費用` |
| `orderSourceSelected_選到目前已選的訂單來源_保留改過的費用與付款方式並關閉選擇器` | 接手 | Kotlin `QuoteStoreFeesTest.send_選定相同的訂單來源_保留改過的費用` |
| `paymentMethodSelected_選到目前已選的付款方式_保留改過的費用並關閉選擇器` | 接手 | Kotlin `QuoteStoreFeesTest.send_選定相同的付款方式_保留改過的費用` |
| `init_主檔有自動帶入項目_依名稱排序帶入初始費用` | 接手 | Kotlin `QuoteStoreTest.results_第一次讀到主檔_帶入新訂單的費用` |
| `init_傳入費用清單_原樣使用而不帶入主檔項目` | 行為不再存在 | 建立報價頁的 Store 時不能傳入費用清單，費用一律由第一次讀到的主檔帶入 |
| `feeValueChanged_比例費用輸入百分比_捨入到兩位小數並夾在零到一` | 接手 | Kotlin `QuoteStoreFeesTest.send_修改比例費用_捨入到兩位小數並限制範圍` |
| `feeValueChanged_固定金額輸入金額_夾到不小於零` | 接手 | Kotlin `QuoteStoreFeesTest.send_修改固定金額的費用_保留小數而且不小於零` |
| `feeValueChanged_名稱不在費用清單_狀態不變` | 接手 | Kotlin `QuoteStoreFeesTest.send_讀不懂的數值或沒有的費用_狀態不變` |
| `feeInputValue_比例與固定金額費用_回傳百分比與金額` | 接手 | 百分比：Kotlin `QuoteStoreFeesTest.send_選定訂單來源與付款方式_各帶入設定的費用`；固定金額：Kotlin `QuoteStoreFeesTest.send_加入費用項目_以預設值接在最後`；轉成畫面值：`QuoteViewStateTests.init_已選來源與費用_欄位逐一對映`。名稱不存在時改為沒有值，不再回傳 0 |
| `feeDeleteTapped_指定名稱_只移除該筆費用` | 接手 | Kotlin `QuoteStoreFeesTest.send_刪除費用_只移除指定的一筆` |
| `feeItemSelected_費用項目尚未加入_以預設值與其他來源加入` | 接手 | Kotlin `QuoteStoreFeesTest.send_加入費用項目_以預設值接在最後` |
| `feeItemSelected_費用項目已在清單_不重複加入`、`feeItemSelected_名稱不在主檔_狀態不變` | 接手 | Kotlin `QuoteStoreFeesTest.send_加入已有或主檔沒有的項目_費用不變` |

### `QuoteFeaturePickersTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `isPaymentMethodSelectable_尚未選訂單來源_不可選擇`、`paymentMethodOptions_尚未選訂單來源_沒有選項`、`paymentMethodPickerTapped_尚未選訂單來源_不開啟選擇器` | 接手 | Kotlin `QuoteStorePickersTest.send_還沒選訂單來源時點選付款方式_不開啟選擇器`；`QuoteViewStateTests.init_還沒選訂單來源_付款方式不可選擇`；焦點留在原欄位：`QuoteViewStateTests.resolvedFocus_內容改變_焦點不動` |
| `isPaymentMethodSelectable_已選訂單來源_可選擇`、`paymentMethodOptions_訂單來源接受三種付款方式_只列接受的並依名稱排序`、`orderSourceSelected_選擇器開啟中_寫入來源並關閉選擇器` | 接手 | Kotlin `QuoteStorePickersTest.send_選定訂單來源_關閉選擇器並列出接受的付款方式` |
| `orderSourceOptions_主檔有三個訂單來源_列出全部來源名稱`、`addableFeeItemNames_部分費用已在清單_只列尚未加入的並依名稱排序` | 接手 | Kotlin `QuoteStorePickersTest.content_已有一筆費用_選項依各自的順序列出` |
| `paymentMethodOptions_訂單來源沒有接受付款方式_沒有選項` | 接手 | Kotlin `QuoteStorePickersTest.send_選定不接受付款方式的來源_沒有付款方式的選項` |
| `orderSourcePickerTapped_持有鍵盤焦點_開啟選擇器並收起鍵盤`、`paymentMethodPickerTapped_已選訂單來源_開啟選擇器並收起鍵盤`、`feeItemPickerTapped_持有鍵盤焦點_開啟選擇器並收起鍵盤` | 接手 | 開啟：Kotlin `QuoteStorePickersTest.send_點選欄位_開啟對應的選擇器`；收起鍵盤：`QuoteViewStateTests.resolvedFocus_開啟選擇器_清除焦點` (四種選擇器) |
| `orderSourcePickerTapped_幣別選擇器呈現中_不開啟訂單來源選擇器`、`orderSourcePickerTapped_付款方式選擇器呈現中_不開啟訂單來源選擇器`、`paymentMethodPickerTapped_幣別選擇器呈現中_不開啟付款方式選擇器`、`feeItemPickerTapped_幣別選擇器呈現中_不開啟費用項目選擇器`、`currencyPickerTapped_訂單來源選擇器呈現中_不開啟幣別選擇器`、`currencyPickerTapped_付款方式選擇器呈現中_不開啟幣別選擇器`、`currencyPickerTapped_費用項目選擇器呈現中_不開啟幣別選擇器` | 接手 | Kotlin `QuoteStorePickersTest.send_已有選擇器時點選其他欄位_保留原本的選擇器`：四種選擇器的所有組合。原測試另外斷言焦點留在原欄位，現在選擇器呈現期間一律沒有焦點 (`QuoteViewStateTests.resolvedFocus_開啟選擇器_清除焦點`)，這個組合不再出現 |
| `paymentMethodSelected_選擇器開啟中_寫入付款方式並關閉選擇器` | 接手 | Kotlin `QuoteStorePickersTest.send_選定付款方式_更新付款方式並關閉選擇器` |
| `feeItemSelected_選擇器開啟中_加入費用並關閉選擇器` | 接手 | Kotlin `QuoteStorePickersTest.send_選定費用項目_加入費用並關閉選擇器` |
| `destination_使用者下滑關閉選擇器_清除呈現狀態並保留選取`、`destination_使用者下滑關閉幣別選擇器_清除呈現狀態並保留來源幣別` | 接手 | 收到關閉的意圖後清除呈現狀態並保留選取：Kotlin `QuoteStorePickersTest.send_沒有選擇就關閉選擇器_保留選取的內容`。下滑時由畫面送出這個意圖：`QuoteUITests.testDismissSheetBySwipe_幣別選擇器不選就關閉_還能開啟其他選擇器`，匯率頁相同的寫法由 `FxUITests.testDismissSheetBySwipe_幣別選擇器不選就關閉_還能再開啟` 確認 |

### `QuoteFeaturePricingTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `suggestedTWD_毛利範例表_售價與預估毛利符合範例`、`estimatedMarginPercent_以建議售價當收款_等於訂單摘要的毛利` | 接手 | Kotlin `QuoteEstimateTest.estimate_各種目標毛利_售價與毛利率符合目標`；毛利率由訂單摘要的同一個計算得出 |
| `suggestedTWD_固定金額與國外刷卡基準費用_併入小計` | 接手 | Kotlin `QuoteEstimateTest.estimate_固定金額與國外刷卡費用_先加進小計`；Kotlin 對照檔 `quote-pricing` (`KRW with every shipping cost and fee base`) |
| `suggestedTWD_目標毛利用盡可用比例_不提供售價與預估` | 接手 | Kotlin `QuoteEstimateTest.estimate_目標毛利用盡可分配的比例_回報算不出售價`；`QuoteViewStateTests.suggestedTWD_三種算不出的結果_沒有數字` |
| `suggestedTWD_目標毛利略低於用盡可用比例_仍算出建議售價` | 接手 | Kotlin `QuoteEstimateTest.estimate_目標毛利略低於上限_仍算出售價` |
| `binding_目標毛利由上限降到上限以下_恢復建議售價與預估` | 接手 | Kotlin `QuoteStoreTest.send_目標毛利由上限降到上限以下_恢復報價`；`QuoteFeesUITests.testTypeTargetMargin_達到上限後降回_先顯示說明再恢復數字` |
| `estimatedSummary_國外刷卡金額換算後為整數_捨去的費用不少一元` | 接手 | Kotlin `QuoteEstimateTest.estimate_換算後剛好是整數_捨去的費用不少一元` |
| `estimatedSummary_換算除不盡而費用剛好是整數_捨去的費用不少一元` | 接手 | Kotlin `QuoteEstimateTest.estimate_換算除不盡而費用是整數_捨去的費用不少一元` |
| `subtotalTWD_十進位金額相加_沒有二進位浮點誤差` | 接手 | Kotlin `QuoteEstimateTest.estimate_小數金額相加_總成本沒有誤差` |

### `QuoteFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_未帶參數_來源幣別為韓元且輸入皆為零` | 接手 | Kotlin `QuoteStoreTest.initialState_還沒讀取_來源是韓元而且數值都是零` |
| `binding_逐欄取得焦點_只更新焦點並保留金額` | 平台測試 | 焦點改由畫面的宿主持有，不在共用狀態裡：`QuoteStoreFactoryTests.send_輸入金額_立即更新且焦點不動`、`QuoteViewStateTests.resolvedFocus_內容改變_焦點不動` |
| `binding_本金直接切到當地運費_更新焦點且保留兩欄金額`、`binding_修改其他數值欄位_保留原有焦點` | 平台測試 | 焦點由宿主持有：`QuoteStoreFactoryTests.send_換欄後才寫入前一欄_焦點留在下一欄`、`QuoteInputFocusUITests.testFocusFieldFromLeft_本金直接換到運費_運費清空後輸入且本金不變` |
| `binding_完成鍵解除逐欄焦點_焦點為缺值且金額保留` | 平台測試 | 焦點由宿主持有：`QuoteStoreFactoryTests.focusedField_按下完成鍵_金額保留且沒有焦點`、`QuoteUITests.testRotateToLandscape_收鍵盤後轉向_鍵盤保持收起` |
| `feeDeleteTapped_刪除持有焦點的費用_清除焦點`、`feeDeleteTapped_刪除其他費用_保留原有焦點` | 平台測試 | 焦點由宿主持有：`QuoteViewStateTests.resolvedFocus_刪除費用_只清除消失的欄位` |
| `itemTWD_含韓圓匯率_折算商品金額`、`foreignDomesticTWD_含韓圓匯率_折算來源國當地運費`、`subtotalTWD_含來源幣別匯率與國外刷卡基準費用_加總小計`、`subtotalTWD_含來源國當地運費_併入國外刷卡支付金額` | 接手 | Kotlin `QuoteEstimateTest.estimate_含來源國當地運費_換算並計入國外刷卡基準` |
| `subtotalTWD_沒有匯率快照_只保留新台幣輸入的運費`、`itemTWD_沒有匯率快照_折算為零`、`foreignDomesticTWD_沒有匯率快照_折算為零` | 接手 | 計算：Kotlin 對照檔 `quote-pricing` (`no rate snapshot`、`currency missing from the snapshot`、`rate of zero`)；畫面不顯示這些數字：Kotlin `QuoteEstimateTest.estimate_沒有來源幣別的匯率_回報匯率不可用` |
| `suggestedTWD_成本除以目標毛利_無條件進位到十元`、`estimatedProfitTWD_目標毛利為四分之一_回傳建議售價減成本` | 接手 | Kotlin `QuoteStoreTest.send_目標毛利由上限降到上限以下_恢復報價`：售價進位到 140，獲利 40 |
| `currencySelected_切換來源幣別_重算商品新台幣金額` | 接手 | Kotlin `QuoteStoreTest.send_切換來源幣別_以同一份匯率重算`；新台幣以 1 比 1 換算：`QuoteStoreBridgeTests.makeQuoteStore_寫入自動帶入的費用_算出售價與明細` |
| `binding_目標毛利改變_更新建議售價` | 接手 | Kotlin `QuoteStoreTest.send_目標毛利由上限降到上限以下_恢復報價`；Kotlin `QuoteEstimateTest.estimate_各種目標毛利_售價與毛利率符合目標` |
| `binding_輸入負數金額_夾限為零`、`binding_國內運費輸入負數_夾限為零` | 接手 | Kotlin `QuoteStoreTest.send_五個數值欄輸入負數_都當作零` |
| `currencyPickerTapped_沒有選擇器呈現_開啟幣別選擇器並收起鍵盤` | 接手 | Kotlin `QuoteStorePickersTest.send_點選欄位_開啟對應的選擇器`；`QuoteStoreFactoryTests.send_開啟幣別選擇器_收起鍵盤且金額保留` |
| `currencySelected_選擇器開啟中_關閉選擇器並更新幣別` | 接手 | Kotlin `QuoteStorePickersTest.send_選定來源幣別_更新幣別並關閉選擇器` |
| `binding_目標毛利在百分之百前後_依門檻決定是否提供建議售價` | 接手 | Kotlin `QuoteEstimateTest.estimate_目標毛利用盡可分配的比例_回報算不出售價`；Kotlin `QuoteEstimateTest.estimate_目標毛利略低於上限_仍算出售價` |
| `retryTapped_匯率載入失敗_恢復可用匯率` | 接手 | Kotlin `QuoteStoreTest.send_匯率失敗後重試_只重讀匯率並恢復報價`；以新台幣為基準：Kotlin `QuoteStoreTest.send_開始讀取_匯率載入中並讀取三種資料` |
| `retryTapped_匯率載入中_不重複送出請求` | 接手 | Kotlin `QuoteStoreTest.send_匯率載入中重試或再次出現_不重複讀取` |
| `retryTapped_匯率連線失敗_顯示網路異常訊息` | 接手 | Kotlin `QuoteStoreTest.results_匯率連線失敗_帶出失敗類別而且沒有報價`；`QuoteViewStateTests.rateUnavailableReason_匯率不可用_顯示對應說明` |
| `rateUnavailableReason_匯率載入中_不顯示不可用原因`、`rateUnavailableReason_已有可用匯率_不顯示不可用原因` | 接手 | `QuoteViewStateTests.rateUnavailableReason_載入中或可用_沒有原因` |
| `rateUnavailableReason_沒有匯率與錯誤訊息_顯示通用說明` | 接手 | Kotlin `QuoteStoreTest.results_匯率沒有來源幣別_不可用而且沒有失敗類別`；`QuoteViewStateTests.rateUnavailableReason_匯率不可用_顯示對應說明` |
| `displayedSuggestedTWD_匯率可用且毛利可達_顯示建議售價`、`heroMessage_匯率可用且毛利可達_顯示預估獲利` | 接手 | Kotlin `QuoteEstimateTest.estimate_各種目標毛利_售價與毛利率符合目標`；`QuoteViewStateTests.estimatedProfitMessage_各語言_顯示獲利金額與毛利率` |
| `displayedSuggestedTWD_沒有可用匯率_隱藏建議售價`、`heroMessage_沒有可用匯率_提示匯率不可用` | 接手 | Kotlin `QuoteEstimateTest.estimate_沒有來源幣別的匯率_回報匯率不可用`；`QuoteViewStateTests.suggestedTWD_三種算不出的結果_沒有數字` |
| `displayedSuggestedTWD_目標毛利達百分之百_隱藏建議售價`、`heroMessage_目標毛利達百分之百_提示毛利過高` | 接手 | Kotlin `QuoteEstimateTest.estimate_目標毛利用盡可分配的比例_回報算不出售價`；`QuoteViewStateTests.suggestedTWD_三種算不出的結果_沒有數字` |
| `displayedSuggestedTWD_商品價格為零_顯示零元售價`、`heroMessage_商品價格為零_不顯示估算` | 接手 | Kotlin `QuoteEstimateTest.estimate_商品金額為零_售價是零而且沒有獲利`；`QuoteViewStateTests.init_售價是零_沒有獲利` |
| `task_已有匯率快照_只載入幣別清單` | 接手 | Kotlin `QuoteStoreTest.send_已有匯率時再次出現_只重讀幣別清單` |

### `SettingsFeatureAppLockTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `appLockToggled_驗證成功_依系統語言傳入理由` | 接手 | 理由文字與系統語言：`SettingsStoreFactoryTests.send_開啟App鎖定且驗證成功_依系統語言要求驗證並開啟`；保存整份設定並通知父層：Kotlin `SettingsStoreTest.send_開啟App鎖定而且驗證成功_啟用並保存整份設定` |
| `appLockToggled_驗證失敗或取消_維持關閉並顯示提示` | 接手 | Kotlin `SettingsStoreTest.send_開啟App鎖定但驗證失敗或取消_維持關閉並顯示說明`；`SettingsStoreFactoryTests.send_開啟App鎖定但無法啟用_維持關閉並顯示說明`；內文：`SettingsViewStateTests.init_各種說明_對映成對應內文`。標題、關閉鍵與關閉後通知 Store 的部分見「缺口的處理」 |
| `appLockToggled_裝置不支援_維持關閉並顯示提示` | 接手 | Kotlin `SettingsStoreTest.send_開啟App鎖定但裝置不支援_顯示說明而且不要求驗證`；其餘同上一列 |
| `appLockToggled_關閉_立即儲存並回報偏好` | 接手 | Kotlin `SettingsStoreTest.send_關閉App鎖定_不經驗證立刻保存` |
| `protectionDescription_各辨識類型_回傳對應的本地化鍵` | 接手 | `SettingsViewStateTests.init_各辨識類型_顯示對應說明` |

### `SettingsFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_產品預設設定_提供預設值` | 接手 | Kotlin `SettingsStoreTest.makeSettingsStore_沒有保存過設定_第一個狀態是預設值`。版本號改為建立 Store 時必須傳入，不再有預設的占位字元 |
| `binding_持久化欄位改變_同步儲存設定快照` | 接手 | Kotlin `SettingsStoreTest.send_選擇語言_保存整份設定並通知父層`、Kotlin `SettingsStoreTest.send_開啟AI摘要_保存整份設定並通知父層`、Kotlin `SettingsStoreTest.send_修改月目標_保存正規化的目標並通知父層`。畫面送出意圖的部分：語言由 `SettingsLanguageUITests.testOpenLanguagePicker_切換語言後返回再進設定_標籤為目前語言的更多` 確認，月目標由 `SettingsInputFocusUITests.testFocusMonthlyGoalFromLeft_輸入1_取代原值` (收鍵盤後保留新值) 確認，AI 摘要的開關沒有測試，見「缺口的處理」 |
| `binding_連續修改月度目標_依輸入順序儲存` | 接手 | Kotlin `SettingsStoreTest.send_連續修改月目標_依輸入的順序寫入` |
| `binding_鍵盤焦點改變_不儲存設定快照` | 平台測試 | 焦點由畫面的宿主持有，取得焦點不送出意圖，因此不會寫入：`SettingsViewStateTests.resolvedFocus_其他設定改變_維持聚焦`、`SettingsInputFocusUITests.testFocusMonthlyGoalFromLeft_只聚焦不輸入_收鍵盤後還原80000` |
| `defaultCurrencySelected_選擇日圓_儲存所選幣別` | 接手 | Kotlin `SettingsStoreTest.send_選擇預設幣別_保存的鍵與格式不變`；`SettingsStoreFactoryTests.send_變更預設幣別_寫入內容和設定服務相同` |
| `aiSummaryModelSelected_選擇摘要模型_儲存選取值` | 接手 | Kotlin `SettingsStoreTest.send_選擇摘要模型_保存選取的模型並通知父層` |
| `task_載入可用幣別_保留預設幣別` | 接手 | Kotlin `SettingsStoreTest.send_讀到幣別清單_排序並補上預設幣別` |
| `task_載入幣別失敗_保留目前清單` | 接手 | Kotlin `SettingsStoreTest.send_讀取幣別清單失敗_保留原本的清單` |
| `task_載入空幣別清單_保留目前清單` | 接手 | Kotlin `SettingsStoreTest.send_讀到空的幣別清單_保留原本的清單` |

### `ParityFixtureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `check_dashboardStats_和對照檔相同`、`check_insightsStats_和對照檔相同`、`check_quotePricing_和對照檔相同` | 接手 | Kotlin 對照檔 `dashboard-stats`、`insights-stats`、`quote-pricing`，三個檔案的案例都沒有減少；筆數由 Kotlin `ParityFixturesTest.caseCountViolations_少一個案例_指出主題與兩個筆數` 把關。Swift 不再有這三份公式，只剩共用模組一份實作 |

### `ContrastComplianceTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `text_客戶頁文字疊在卡片與頁面背景_對比達文字下限` | 改名 | `ContrastComplianceTests.text_LeoKit文字疊在底色_對比達文字下限`：包含原本三種文字與兩種底色的組合，並加入其他畫面的組合 |

### `OrdersQueryFaultTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `injectOrdersQueryFault_各種啟動參數_讀取與重試的結果符合預期` | 改名 | `LedgerQueryFaultTests.injectLedgerQueryFault_各種啟動參數_讀取與重試的結果符合預期` |
| `injectOrdersQueryFault_要求延遲_等完指定的秒數才失敗` | 改名 | `LedgerQueryFaultTests.injectLedgerQueryFault_要求延遲_等完指定的秒數才失敗` |
| `injectOrdersQueryFault_沒有有效的秒數_不等待直接失敗` | 改名 | `LedgerQueryFaultTests.injectLedgerQueryFault_沒有有效的秒數_不等待直接失敗` |
| `injectOrdersQueryFault_每次都失敗_切換比對與寫回仍然完成` | 改名 | `LedgerQueryFaultTests.injectLedgerQueryFault_每次都失敗_切換比對與寫回仍然完成` |

### `ParityFixturesTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `caseCountViolations_客戶列少一個案例_指出主題與兩個筆數` | 改名 | Kotlin `ParityFixturesTest.caseCountViolations_少一個案例_指出主題與兩個筆數`：由客戶列擴充到有登記筆數的主題 |

### `FormulaReconciliationTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `evaluateMonths_兩個月份的訂單_依基準時間的順序各自合計`、`evaluateMonths_時區不存在或一週起始日超出範圍_回傳失敗並指出參數` | 行為不再存在 | 逐月比對的入口已經移除：Swift 不再有總覽的月份公式，沒有第二份結果可以比對，只保留逐筆訂單的比對 |
| `evaluate_金額讀不懂_回傳失敗並指出訂單與欄位` | 接手 | Kotlin `FormulaReconciliationTest.evaluateOrder_金額讀不懂_回傳失敗並指出訂單與欄位`；逐月的部分隨入口移除 |

### 缺口的處理

| 項次 | 行為 | 處理 | 測試或理由 |
| --- | --- | --- | --- |
| 1 | 離開匯率頁與報價頁時關閉共用的 Store | 補測試 | `SharedStoreClosingScanTests.unclosedPaths_App原始碼的工廠_全部接上關閉` 掃描全部的工廠 |
| 2 | 設定頁的 AI 摘要開關通知 Store | 補測試 | `SettingsPreferenceUITests.testAiSummaryToggled_切換後離開再返回_保留新的值` |
| 3 | 總覽統計的耗時門檻 | 接受 | 計算移到背景，資料改變時取消上一次，變慢只會晚一點更新數字 |
| 4 | App 鎖定提示的標題、關閉鍵與關閉後的通知 | 接受 | 文字固定，只在驗證失敗或裝置不支援時出現；內文與收到通知後的處理有測試 |
