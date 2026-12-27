# 被刪測試的對照

每個被刪的測試檔一張表，「處理」一欄的意思：

- 接手：其他測試驗證同一個行為，寫出測試名稱。共用模組的測試前面標 Kotlin。
- 平台測試：行為留在 iOS，由 iOS 的測試驗證。
- 改名：同一個測試換了名稱或檔案。
- 行為不再存在：這個行為隨架構移除，寫出理由。
- 沒有接手：核對當時還沒有測試驗證，處理方式在同一組最後的「缺口的處理」。

由一個子代理逐一對照、另一個子代理核對，缺口由主對話處理。

## 第 1 組：開團彙總、詳情、表單與清單

### `CampaignSummaryDeliveryTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_含已取消訂單_到貨進度分母排除已取消`、`init_已到貨已交付已取貨與運送中_到貨進度分子計入前三者`、`init_含部分到貨訂單_計入分母但不計入分子`、`init_含已合併訂單_到貨進度分母排除已合併` | 接手 | Kotlin `CampaignSummaryParityTest.compute_所有案例_和對照檔相同` (對照檔涵蓋已取消、已合併、部分到貨與四種已到貨狀態) |

### `CampaignSummaryMembershipTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_含未歸團訂單_彙總排除未歸團訂單` | 接手 | Kotlin `CampaignSummaryParityTest.compute_所有案例_和對照檔相同` |
| `init_含合併結果訂單的五月團_只統計合併前的原始訂單`、`init_含合併結果訂單的六月團_只統計合併前的原始訂單`、`init_原始訂單帶多個開團_全額計入五月團`、`init_原始訂單帶多個開團_全額計入六月團` | 接手 | Kotlin `CampaignSummaryParityTest.compute_所有案例_和對照檔相同`、Kotlin `CampaignSummaryTest.batch_多個開團_和逐一彙總相同` |
| `batch_含空團重複團名與多團訂單_各團成員筆數與應收符合預期` | 接手 | Kotlin `CampaignSummaryTest.batch_多個開團_和逐一彙總相同` (名稱清單含沒有訂單的開團與重複的名稱) |

### `CampaignSummaryTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_兩位客戶且其一部分已收款_分貨依客戶加總並標記是否收齊`、`init_已收款與未收款訂單_彙總應收已收未收與已收比例`、`init_應收總額為零_已收比例與利潤率皆為零`、`init_兩筆有商品成本的訂單_總收款總成本與毛利加總各筆訂單`、`init_有收款的開團_利潤率捨入到小數十位`、`init_同客戶同日期的訂單_分貨列內依編號排列`、`init_沒有任何訂單_彙總全為零且無分貨` | 接手 | Kotlin `CampaignSummaryParityTest.compute_所有案例_和對照檔相同` |
| `receiptAccessibilityLabel_全部已收款_朗讀已收款`、`receiptAccessibilityLabel_仍有未收款_朗讀待收款` | 平台測試 | 朗讀文字屬於平台的文字轉換：`CampaignDetailViewStateTests.receiptAccessibilityLabel_是否全部收款_朗讀對應文字` |

### `RootFeatureCampaignLoadingTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `orders_啟動與訂單分頁同時載入_過期開團只結單一次` | 接手 | 開團只讀一次且讀取時不寫入由 `RootFeatureCampaignLoadingTests.orders_啟動與訂單分頁同時載入_開團只讀一次且不寫入` 接手；只結單一次由 Kotlin `CampaignListStoreTest.results_第一次讀取_只停止結單日已過的開團`、Kotlin `CampaignListStoreTest.results_同一天另一個清單讀到_不重複評估`、`CampaignListStoreBridgeTests.makeCampaignListStore_三個結單日已過的開團_都改為停止收單` 接手 |

### `RootFeatureCampaignsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `campaigns_開團改名_同步更新多開團訂單` | 接手 | `RootFeatureCampaignsTests.campaigns_表單儲存改名_同步更新多開團訂單`、Kotlin `CampaignEditFormStoreTest.send_改名_改用改名寫入並通知改名` |
| `campaigns_載入開團清單_同步訂單投影` | 接手 | `CampaignLoadFeatureTests.loadRequested_重複要求且有過期開團_只讀一次且不寫入`、`RootFeatureCampaignsTests.campaigns_根功能更新開團_既有清單引用讀到新值` |
| `campaigns_切換開團收款狀態_更新訂單與開團頁的訂單` | 接手 | 寫入與訂單來源由 `RootFeatureCampaignsTests.campaigns_詳情切換收款_寫入目標訂單並更新訂單來源` 接手；開團頁的結算由 `CampaignDetailStoreBridgeTests.state_訂單改為已收款_直接換成新的結算` 接手 |

### `RootFeatureCascadeTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `more_收到類別改名委派_轉送請求後由寫入子層同步` | 行為不再存在 | 更多頁不再送出改名委派，改名由共用交易一併改寫訂單；畫面更新由 `RootFeatureLookupSyncTests.launch_類別改名後變更通知到達_訂單與選項都只剩新名稱` 保護 |
| `orders_寫入子層處理三種調整_同次更新開團投影` | 行為不再存在 | 開團不再持有訂單投影，詳情直接訂閱帳本；刪除與改名的調整由 `RootFeatureCascadeTests.campaigns_收到開團刪除或改名委派_轉送請求後由寫入子層同步` 保護 |

### `RootFeatureFeeItemManagementTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `more_費用項目管理改寫訂單_經更多頁轉送後替換記憶體訂單` | 行為不再存在 | 主檔頁不再交出改寫後的訂單，改由變更通知重讀整份訂單 (`RootFeatureLookupSyncTests.launch_類別改名後變更通知到達_訂單與選項都只剩新名稱`、`RootLaunchFeatureTests.gateChanged_經共用模組寫入_訂單清單與詳情更新`)；改寫內容由 Kotlin `LookupLedgerTest.費用項目_新增改名與刪除_回傳目錄與跟著改名的訂單`、Kotlin `LookupRepositoryTest.updateFeeItem_一筆訂單有兩筆只差寫法的費用_只回傳這筆訂單一次` 保護 |

### `RootFeatureFeeItemOrdersTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `more_費用項目改名回傳訂單_原樣替換對應訂單且不重做合成`、`more_費用項目改名回傳已刪除的訂單_不加回記憶體清單` | 行為不再存在 | 主檔頁不再交出改寫後的訂單，改由變更通知重讀整份訂單 (`RootFeatureLookupSyncTests.launch_類別改名後變更通知到達_訂單與選項都只剩新名稱`、`RootLaunchFeatureTests.gateChanged_經共用模組寫入_訂單清單與詳情更新`)；改寫內容由 Kotlin `LookupLedgerTest.費用項目_新增改名與刪除_回傳目錄與跟著改名的訂單`、Kotlin `LookupRepositoryTest.updateFeeItem_一筆訂單有兩筆只差寫法的費用_只回傳這筆訂單一次` 保護 |

### `RootFeatureForegroundTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `appLock_跨午夜後回到前景_開團日期脈絡改為新的一天` | 沒有接手 | 收到前景事件後重算由 Kotlin `CampaignListStoreTest.environment_回到前景或時間改變_以目前時間重新計算`、`PlatformBindingsAssemblyTests.makeEnvironmentEvents_覆寫依賴_回報兩種事件`、`CampaignSectionTitleFormatStyleTests.campaignSectionTitle_日標題相對現在不同_依相對日或日期格式化` 接手；App 在回到前景時送出訊號沒有接手 (見「缺口的處理」第 2 項) |
| `task_停在前景跨日_開團日期脈絡改為新的一天` | 接手 | Kotlin `CampaignListStoreTest.environment_回到前景或時間改變_以目前時間重新計算`、`SharedAppEnvironmentEventsTests.observe_兩種來源_送出對應的事件`、`PlatformBindingsAssemblyTests.makeEnvironmentEvents_覆寫依賴_回報兩種事件`、`CampaignSectionTitleFormatStyleTests.campaignSectionTitle_日標題相對現在不同_依相對日或日期格式化`、`CampaignListViewStateTests.init_有開團_區段與欄位逐一對映` |

### `RootFeatureLookupRenameTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `more_訂單來源改名_透過編輯寫入改寫訂單` | 接手 | Kotlin `OrderSourceEditStoreTest.send_改名不撞名_設定不變直接寫入`、Kotlin `OrderSourceEditStoreTest.send_配置自身費用與付款方式_寫入整筆設定`、Kotlin `LookupLedgerTest.updateOrderSource_改名與撞名_依處理方式寫入並改寫訂單` |
| `more_分類改名_透過委派改寫訂單` | 接手 | Kotlin `LookupManagementStoreTest.send_改名成功_寫入改名並關閉表單`、Kotlin `LookupKindTest.renamingReference_名稱的兩種寫法_只改該種主檔的欄位`、Kotlin `LookupRepositoryTest.renameItem_主檔與訂單各是一種寫法_合成一筆並更新訂單`、Kotlin `RepositoryScenariosParityTest.compute_所有案例_和對照檔相同`、`RootFeatureLookupSyncTests.launch_類別改名後變更通知到達_訂單與選項都只剩新名稱` |
| `more_對帳狀態改名_透過委派改寫訂單` | 接手 | `LookupManagementStoreBridgeTests.send_對帳狀態改名_訂單一起改寫`、Kotlin `LookupManagementStoreTest.send_對帳狀態的寫入_使用對帳狀態的種類`、Kotlin `RepositoryScenariosParityTest.compute_所有案例_和對照檔相同` |

### `RootFeatureLookupSyncTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `more_分類改名_同步更新多分類訂單` | 接手 | Kotlin `LookupManagementStoreTest.send_改名成功_寫入改名並關閉表單`、Kotlin `LookupKindTest.renamingReference_名稱的兩種寫法_只改該種主檔的欄位`、Kotlin `LookupRepositoryTest.renameItem_主檔與訂單各是一種寫法_合成一筆並更新訂單`、Kotlin `RepositoryScenariosParityTest.compute_所有案例_和對照檔相同`、`RootFeatureLookupSyncTests.launch_類別改名後變更通知到達_訂單與選項都只剩新名稱` |
| `orders_訂單編輯中新增分類_成功寫入儲存後同步至查詢管理` | 接手 | 目錄與表單由 `RootFeatureLookupSyncTests.orders_訂單編輯中新增分類_寫入成功後同步到目錄與表單` 接手；管理頁讀到新項目由 `LookupManagementStoreBridgeTests.state_其他畫面新增類別_清單出現新名稱` 接手 |
| `more_刪除分類_從訂單編輯選項移除` | 接手 | Kotlin `LookupManagementStoreTest.send_確認刪除項目_寫入一次`、`LookupManagementStoreBridgeTests.send_確認刪除_清單移除項目`、`RootFeatureLookupSyncTests.launch_帳本變更通知到達_重新讀取目錄並更新訂單編輯選項` |
| `more_分類改名寫入失敗_保留訂單` | 接手 | Kotlin `LookupManagementStoreTest.send_改名寫入失敗_表單保持開啟並保留輸入`、Kotlin `LookupRepositoryTest.renameItem_改寫訂單失敗_主檔與訂單都不變` |

### `RootFeaturePaymentMethodCorrectionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `more_確認付款方式更正_轉送相同正規化訂單` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_分類改變且有訂單_確認後才寫入`、`PaymentMethodManagementStoreBridgeTests.send_改變使用中的分類_確認後寫入付款方式與訂單`、Kotlin `LookupLedgerTest.countOrders與applyPaymentMethodEdit_訂單使用這個付款方式_回傳依編號排序的改寫訂單`、Kotlin `RepositoryScenariosParityTest.compute_所有案例_和對照檔相同` |
| `more_取消付款方式更正_保留訂單與主檔` | 接手 | `PaymentMethodManagementStoreBridgeTests.send_取消更正_保留輸入且資料不變`、Kotlin `PaymentMethodManagementStoreTest.send_取消回溯更正_保留表單與輸入並可以再次送出` |
| `more_付款方式更正寫入失敗_保留訂單與主檔` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_確認後寫入失敗_保留輸入並可以再次送出`、Kotlin `LedgerWriterTest.write_交易丟出例外_回報失敗而且下一筆照常寫入` (整個更正在同一個交易內) |

### `RootFeatureSharedOrdersTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `orders_收到載入回應_同次更新開團投影` | 接手 | `RootFeatureSharedOrdersTests.orders_收到載入回應_同次更新訂單與載入狀態` (開團投影已移除，訂單與載入狀態照舊斷言) |
| `orders_收到儲存成功回應_同次更新開團投影` | 接手 | `RootFeatureSharedOrdersTests.orders_收到儲存成功回應_同次更新訂單` (開團投影已移除) |

### `RootFeatureTabSelectionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `tabSelected_主檔頁非空時切到訂單_保留更多路徑與載入狀態` | 接手 | `RootFeatureTabSelectionTests.tabSelected_主檔頁非空時切到訂單_保留更多路徑與共用Store` (載入狀態改由共用 Store 保留) |

### `RootFeatureTabStoresTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `gateChanged_重複就緒_兩個Store各建立一次` | 改名 | `RootFeatureTabStoresTests.gateChanged_重複就緒_三個Store各建立一次` (多了開團 Store) |
| `task_一開始就是就緒_兩個Store各建立一次` | 改名 | `RootFeatureTabStoresTests.task_一開始就是就緒_三個Store各建立一次` (多了開團 Store) |

### `RootFeatureToolLoadCancellationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `orders_訂單來源頁讀取中要求人工智慧設定_取消已移除工具的讀取` | 接手 | 路徑只留設定頁由 `RootFeatureDeepLinksTests.orders_更多頁已有頁面時前往開啟人工智慧設定_只留設定頁` 接手；讀取取消由 Kotlin `StoreTest.close_副作用讀取中_取消而且沒有新的值` 接手 |

### `CampaignDetailContentTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `make_切換只看未收款_保留對應客戶分貨列` | 沒有接手 | 客戶名稱、是否收齊與篩選由 Kotlin `CampaignDetailStoreTest.results_讀到開團_顯示結算與分貨`、Kotlin `CampaignDetailStoreTest.send_只看未收款_只留未收款客戶` 接手，只取自己開團的訂單由 Kotlin `CampaignDetailStoreTest.send_其他開團排在前面_顯示與寫入自己的開團` 接手，加總規則由 Kotlin `CampaignSummaryParityTest.compute_所有案例_和對照檔相同` 接手；開團的日期與分貨列的件數、金額、訂單內容沒有接手 (見「缺口的處理」第 1 項) |
| `make_指定開團不存在_回傳空內容` | 接手 | Kotlin `CampaignDetailStoreTest.results_開團不存在_要求關閉一次`、Kotlin `CampaignDetailStoreTest.results_清單只剩其他開團_要求關閉` |
| `make_提醒連結含指定識別值_只取得指定開團的連結`、`make_提醒連結不含指定識別值_不取得任何連結` | 接手 | Kotlin `CampaignDetailStoreTest.results_讀到提醒_顯示提醒時間` (另一個開團也有提醒)、Kotlin `CampaignDetailStoreTest.results_只有其他開團有提醒_不顯示提醒時間` |
| `settleActionTitle_已結團_顯示已結團`、`settleActionTitle_進行中_顯示結團結算` | 平台測試 | 按鈕文字屬於平台的文字轉換：`CampaignDetailViewStateTests.settleActionTitle_是否已結團_顯示對應文字` |

### `CampaignDetailFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `receiptToggleTapped_依目前狀態_請求切成相反狀態`、`receiptToggleTapped_找不到訂單_不送出請求` | 接手 | Kotlin `CampaignDetailStoreTest.send_切換收款_送出相反狀態` |
| `unpaidOnlyToggled_切換篩選_寫入共用值` | 接手 | Kotlin `CampaignDetailStoreTest.send_只看未收款_只留未收款客戶`、`CampaignDetailStoreFactoryTests.make_只看未收款_切換後列出全部客戶`、`CampaignRouterTests.unpaidOnlyChanged_之後開啟詳情_沿用設定` |
| `editTapped_點擊編輯_送出編輯請求` | 接手 | Kotlin `CampaignDetailStoreTest.send_編輯_送出表單目的地` |
| `settleTapped_點擊結團_送出結團請求` | 接手 | Kotlin `CampaignDetailStoreTest.send_確認結團_記錄結團日期` |
| `statusChanged_選擇新狀態_送出變更狀態請求` | 接手 | Kotlin `CampaignDetailStoreTest.send_變更狀態_以目前開團為基底寫入` |
| `deleteTapped_點擊刪除_送出刪除請求` | 接手 | Kotlin `CampaignDetailStoreTest.send_確認刪除_完成後通知並要求關閉`、Kotlin `CampaignDetailStoreTest.send_取消確認_不寫入` |
| `content_開團存在_帶入共用的訂單與提醒連結` | 接手 | Kotlin `CampaignDetailStoreTest.results_讀到開團_顯示結算與分貨`、Kotlin `CampaignDetailStoreTest.results_讀到提醒_顯示提醒時間`、`CampaignDetailStoreBridgeTests.makeCampaignDetailStore_有提醒與訂單_顯示提醒與結算` |
| `content_共用開團被移除_變成空內容` | 接手 | Kotlin `CampaignDetailStoreTest.results_開團不存在_要求關閉一次`、`CampaignDetailStoreFactoryTests.make_開團在別處刪除_交出關閉的要求` |
| `content_開啟只看未收款_只留未收款客戶` | 接手 | Kotlin `CampaignDetailStoreTest.send_只看未收款_只留未收款客戶` |
| `distributionEmptyMessage_只看未收款_顯示全部已收款`、`distributionEmptyMessage_未只看未收款_顯示尚無歸屬訂單` | 平台測試 | 空狀態的文字屬於平台的文字轉換：`CampaignDetailViewStateTests.distributionEmptyMessage_只看未收款_說明都已收款` (兩種都斷言) |

### `CampaignEditFeatureBindingTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `binding_修改名稱_更新草稿並清除重名訊息`、`binding_切換提醒_保留重名訊息` | 接手 | Kotlin `CampaignEditFormStoreTest.send_名稱重複_不寫入且改名才清除提示` |
| `binding_修改日期_保留重名訊息` | 接手 | Kotlin `CampaignEditFormStoreTest.send_名稱重複_不寫入且改名才清除提示` (開團日與結單日都送出並斷言提示保留) |

### `CampaignEditFeatureInitTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_新增表單_帶預設草稿與今天上午九點提醒時間` | 接手 | Kotlin `CampaignEditFormStoreTest.initialState_新增表單_帶預設內容` |
| `init_既有開團有提醒連結_帶入連結時間並開啟提醒` | 接手 | Kotlin `CampaignEditFormStoreTest.results_編輯有提醒的開團_帶入開團與提醒時間` |
| `init_既有開團無連結有結單日_不開啟提醒並取結單日上午九點` | 接手 | Kotlin `CampaignEditFormStoreTest.results_編輯沒有提醒的開團_取結單日上午九點` |
| `init_既有開團無連結無結單日_不開啟提醒並取今天上午九點` | 接手 | Kotlin `CampaignEditFormStoreTest.results_編輯沒有結單日的開團_結單日取現在` |

### `CampaignEditFeatureNavigationTitleTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `navigationTitleKey_新增表單_回傳新增開團的鍵`、`navigationTitleKey_編輯表單_回傳編輯開團的鍵` | 平台測試 | 標題文字屬於平台的文字轉換：`CampaignEditFormViewStateTests.title_新增與編輯_顯示各自的標題` |

### `CampaignEditFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `isDirty_名稱修改後還原_恢復初始草稿`、`isDirty_單一草稿欄位變更_標記未儲存變更` | 接手 | Kotlin `CampaignEditFormStoreTest.send_關閉表單_只有修改過才詢問`、Kotlin `CampaignEditFormStoreTest.send_調整提醒後捨棄_不送出提醒要求`、`CampaignEditFormStoreFactoryTests.send_輸入名稱後捨棄_先詢問再要求關閉` (整份草稿一起比對，不逐欄列舉) |
| `cancelButtonTapped_草稿有變更_呈現捨棄確認`、`destination_確認捨棄_關閉表單並清除確認`、`cancelButtonTapped_草稿未變更_直接關閉表單` | 接手 | Kotlin `CampaignEditFormStoreTest.send_關閉表單_只有修改過才詢問`、`CampaignEditFormStoreFactoryTests.send_輸入名稱後捨棄_先詢問再要求關閉`、`CampaignEditFormStoreFactoryTests.send_沒有修改就關閉_直接要求關閉` |
| `binding_修改名稱_清除過期重名訊息` | 接手 | Kotlin `CampaignEditFormStoreTest.send_名稱重複_不寫入且改名才清除提示` |
| `binding_切換提醒意圖_更新草稿提醒開關` | 接手 | Kotlin `CampaignEditFormStoreTest.send_新增儲存_寫入一次並送出提醒與已儲存`、Kotlin `CampaignEditFormStoreTest.send_關閉提醒後儲存_送出移除要求` |
| `binding_修改提醒時間_更新草稿提醒時間` | 接手 | Kotlin `CampaignEditFormStoreTest.send_修改提醒時間_送出新的提醒要求` |
| `saveButtonTapped_名稱只有空白_不送出儲存請求`、`canSave_名稱只有空白_不可送出` | 接手 | Kotlin `CampaignEditFormStoreTest.send_名稱只有空白_不寫入`、`CampaignEditFormStoreFactoryTests.send_輸入名稱後捨棄_先詢問再要求關閉` |
| `canSave_名稱去空白後仍有文字_可送出` | 接手 | Kotlin `CampaignEditFormStoreTest.send_改名_改用改名寫入並通知改名` (名稱前後有空白仍可送出) |
| `saveButtonTapped_名稱有效_送出完整請求且不關閉` | 接手 | Kotlin `CampaignEditFormStoreTest.send_新增儲存_寫入一次並送出提醒與已儲存`、Kotlin `CampaignEditFormStoreTest.send_改名_改用改名寫入並通知改名`、Kotlin `CampaignEditFormStoreTest.send_編輯已結團的開團_保留結團日期` (備註去頭尾空白)、`CampaignEditFormStoreBridgeTests.send_逐欄輸入後儲存_寫入同樣內容` (開團日、結單日、狀態與備註都和輸入的固定值比較) |

### `CampaignFeatureDeletionReminderTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_刪除含提醒開團_轉送移除提醒並清除共用連結`、`presentation_連結尚未載入_仍以刪除結果的事件識別碼移除事件`、`presentation_移除行事曆事件失敗_不還原已刪開團` | 接手 | Kotlin `CampaignListStoreTest.send_確認刪除_刪除並移除事件`、Kotlin `CampaignListStoreTest.send_刪除後事件移除失敗_顯示通知`、Kotlin `CampaignReminderReconcilerTest.deleteCampaign_有提醒_刪除後移除事件` (移除的是刪除結果回傳的事件)、`CampaignStoreFactoryTests.send_確認刪除_移除開團並交出名稱`、`CampaignNoticeTests.title_每個通知_說明原因並決定能否前往設定` |

### `CampaignFeatureEditingTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `list_點選新增開團_呈現空白表單` | 接手 | Kotlin `CampaignListStoreTest.send_開啟開團_送出目的地`、Kotlin `CampaignEditFormStoreTest.initialState_新增表單_帶預設內容`、`CampaignRouterTests.navigationRequested_前往表單_只開啟一個表單` |
| `list_點選編輯開團_表單帶入原資料與提醒設定` | 接手 | Kotlin `CampaignListStoreTest.send_開啟開團_送出目的地`、Kotlin `CampaignEditFormStoreTest.results_編輯有提醒的開團_帶入開團與提醒時間`、Kotlin `CampaignEditFormStoreTest.results_編輯沒有提醒的開團_取結單日上午九點`、`CampaignEditFormStoreBridgeTests.makeCampaignEditFormStore_編輯有提醒的開團_帶入內容與提醒` |
| `list_要求編輯不存在的開團_不呈現表單` | 接手 | Kotlin `CampaignListStoreTest.send_開啟開團_送出目的地`、Kotlin `CampaignEditFormStoreTest.results_開團已不存在_要求關閉` |

### `CampaignFeatureFailureTimingFollowUpTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_改名存檔失敗_表單先關閉並暫存存檔失敗提示`、`formSheetDismissed_存檔失敗在表單關閉中到達_關好後呈現存檔失敗提示` | 行為不再存在 | 寫入失敗時表單保持開啟並在表單內顯示原因，不再先關閉再提示；新行為由 Kotlin `CampaignEditFormStoreTest.send_寫入失敗_保留輸入`、`CampaignEditUITests.testSaveButtonTapped_開團寫入失敗_表單保留輸入並顯示原因` 保護 |
| `path_表單開啟中詳情狀態變更失敗_暫存通知且表單維持開啟` | 平台測試 | 表單佔用畫面時不呈現屬於平台的呈現時機：`CampaignAlertPlanTests.init_表單佔用畫面_不呈現任何內容`；通知由 Kotlin `CampaignDetailStoreTest.send_狀態寫入失敗或衝突_顯示通知` 保護 |
| `formSheetDismissed_關閉中已暫存詳情狀態失敗提示_表單關好後呈現` | 平台測試 | 表單動畫結束後才呈現屬於平台的呈現時機：`CampaignPresentationFeatureTests.finishFormClosing_關閉動畫結束_不再佔用畫面`、`CampaignAlertPlanTests.init_清單與詳情都有通知_先呈現詳情的通知` |

### `CampaignFeatureFailureTimingTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_儲存新開團失敗_表單先關閉並暫存失敗提示`、`formSheetDismissed_儲存失敗後表單關好_呈現失敗提示` | 行為不再存在 | 寫入失敗時表單保持開啟並在表單內顯示原因，不再先關閉再提示；新行為由 Kotlin `CampaignEditFormStoreTest.send_寫入失敗_保留輸入`、`CampaignEditUITests.testSaveButtonTapped_開團寫入失敗_表單保留輸入並顯示原因` 保護 |
| `load_表單開啟中自動轉狀態失敗_暫存通知且表單維持開啟` | 平台測試 | 表單佔用畫面時不呈現屬於平台的呈現時機：`CampaignAlertPlanTests.init_表單佔用畫面_不呈現任何內容`；通知由 Kotlin `CampaignListStoreTest.results_自動停止收單寫入失敗_顯示通知` 保護 |
| `formSheetDismissed_關閉中已有自動轉狀態失敗提示_表單關好才呈現通知`、`formSheetDismissed_關閉中已有結算失敗提示_呈現提示並清除暫存` | 平台測試 | 表單動畫結束後才呈現屬於平台的呈現時機：`CampaignPresentationFeatureTests.finishFormClosing_關閉動畫結束_不再佔用畫面`、`CampaignAlertPlanTests.init_清單與詳情都有通知_先呈現詳情的通知` |
| `writes_表單關閉中再次失敗_暫存通知改為後一則` | 接手 | Kotlin `CampaignListStoreTest.send_已有通知又失敗_換成最新的一則`；表單關閉前不呈現由 `CampaignAlertPlanTests` 驗證 |

### `CampaignFeatureLoadingTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `list_首次讀取失敗後再請求_重讀並顯示開團` | 接手 | Kotlin `CampaignListStoreTest.results_開團從未讀到_顯示失敗且可重試` (重試與畫面再次出現都重讀)、Kotlin `CampaignListStoreTest.results_第一次讀到開團_計算清單` |

### `CampaignFeatureNameConflictTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_新增名稱與既有開團重複_拒絕寫入` | 沒有接手 | 拒絕寫入由 Kotlin `CampaignEditFormStoreTest.send_名稱重複_不寫入且改名才清除提示`、`CampaignEditFormStoreFactoryTests.send_名稱重複_不寫入並說明`、Kotlin `CampaignRulesTest.hasNameConflict_新增同名_前後空白與正規等價都是重名` 接手；說明文字沒有接手 (見「缺口的處理」第 3 項) |
| `load_表單開啟中收到同名開團_維持表單且不提前顯示重名` | 行為不再存在 | 表單不再訂閱開團清單，儲存時才重讀並判定重名，開著的表單不會收到別處的開團 |
| `presentation_表單開啟後載入同名開團_維持表單並拒絕寫入` | 接手 | Kotlin `CampaignEditFormStoreTest.send_名稱重複_不寫入且改名才清除提示`、`CampaignEditFormStoreFactoryTests.send_名稱重複_不寫入並說明` |

### `CampaignFeatureNavigationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `showDetail_開團存在_推入指向該團的詳情`、`showDetail_重開相同開團_保留原元素識別碼`、`detailSelectionChanged_選取新開團_開啟對應詳情` | 平台測試 | 導覽路徑：`CampaignRouterTests.navigationRequested_同一個開團_只推入一個詳情` |
| `showDetail_堆疊已有詳情_換成新的唯一詳情` | 平台測試 | 導覽路徑：`CampaignRouterTests.navigationRequested_另一個開團_取代目前的詳情` |
| `clearDetail_清空詳情路徑_堆疊為空`、`detailSelectionChanged_傳入nil_清空目前詳情` | 平台測試 | 導覽路徑：`CampaignRouterTests.navigationRequested_另一個開團_取代目前的詳情`、`RootFeatureCampaignStoreTests.campaigns_換詳情與返回清單_只關閉離開的詳情` |
| `showDetail_開團不存在_堆疊維持不動` | 接手 | Kotlin `CampaignListStoreTest.send_開啟開團_送出目的地` |
| `writes_刪除成功_移除對應詳情` | 接手 | Kotlin `CampaignDetailStoreTest.send_確認刪除_完成後通知並要求關閉`、`CampaignRouterTests.path_開團在別處刪除_關閉詳情` |
| `writes_刪除其他開團_保留目前詳情` | 接手 | `RootFeatureCampaignsTests.campaigns_刪除開團_清除目標訂單的歸屬`、`CampaignRouterTests.detailCloseRequested_前一個詳情的識別值_目前的詳情留著` |
| `popUnavailable_已選開團仍在清單_保留該詳情` | 接手 | Kotlin `CampaignDetailStoreTest.send_其他開團排在前面_顯示與寫入自己的開團` (沒有送出關閉的要求) |
| `applyLoadedCampaigns_初次載入完成_不自動選取首筆` | 接手 | Kotlin `CampaignListStoreTest.results_第一次讀到開團_計算清單` (沒有送出任何目的地) |
| `popUnavailable_已選開團不在清單_移除該詳情`、`applyLoadedCampaigns_已選開團不再存在_移除該開團詳情` | 接手 | Kotlin `CampaignDetailStoreTest.results_清單只剩其他開團_要求關閉`、`CampaignRouterTests.path_開團在別處刪除_關閉詳情` |

### `CampaignFeaturePresentationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_取消無變更的表單_進入關閉中且暫存通知不提前呈現`、`presentation_確認捨棄變更_進入關閉中且暫存通知不提前呈現` | 平台測試 | 關閉動畫屬於平台的呈現時機：`CampaignRouterTests.formOutputReceived_要求關閉_動畫結束後不再佔用畫面`、`CampaignAlertPlanTests.init_表單佔用畫面_不呈現任何內容`；關閉與捨棄由 Kotlin `CampaignEditFormStoreTest.send_關閉表單_只有修改過才詢問`、`CampaignEditFormStoreFactoryTests.send_沒有修改就關閉_直接要求關閉` 保護 |
| `presentation_選繼續編輯_表單維持開啟且暫存通知保留` | 平台測試 | 呈現時機由 `CampaignAlertPlanTests.init_表單佔用畫面_不呈現任何內容` 保留；繼續編輯由 Kotlin `CampaignEditFormStoreTest.send_關閉表單_只有修改過才詢問` 保護 |
| `reminder_表單開啟中子層回報失敗_暫存通知且表單維持開啟` | 平台測試 | 呈現時機由 `CampaignAlertPlanTests.init_表單佔用畫面_不呈現任何內容` 保留 |
| `reminder_子層回報失敗_直接呈現對應文案的通知` | 平台測試 | 通知文字屬於平台的文字轉換：`CampaignNoticeTests.init_共用模組的每個通知_逐一對映`、`CampaignNoticeTests.title_每個通知_說明原因並決定能否前往設定` |
| `presentation_提示關閉後_通知狀態為空` | 接手 | Kotlin `CampaignListStoreTest.send_刪除寫入失敗_顯示通知` |
| `list_提示關閉後再次要求刪除_呈現刪除確認` | 接手 | Kotlin `CampaignListStoreTest.send_確認刪除_刪除並移除事件`、`CampaignDetailUITests.testDeleteTapped_刪除失敗提示關閉後再刪除_確認框仍可開啟` |
| `presentation_點選開啟設定_開啟系統設定` | 接手 | Kotlin `CampaignListStoreTest.reminder_權限被拒_顯示通知並可開啟設定`、`SharedSystemSettingsOpenerTests.open_服務開啟較慢_立刻返回` |

### `CampaignFeatureReloadDeleteTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `list_開團列表刪除失敗後重新載入_呈現清單一致` | 接手 | Kotlin `CampaignListStoreTest.send_刪除寫入失敗_顯示通知`、Kotlin `CampaignRepositoryTest.removeCampaign_刪除提醒失敗_開團與訂單都不變` |
| `list_明細刪除失敗後重新載入_呈現清單一致` | 接手 | Kotlin `CampaignDetailStoreTest.send_刪除寫入失敗_顯示通知`、Kotlin `CampaignRepositoryTest.removeCampaign_刪除提醒失敗_開團與訂單都不變` |

### `CampaignFeatureReloadTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `list_開團儲存失敗後重新載入_呈現清單一致` | 接手 | Kotlin `CampaignEditFormStoreTest.send_寫入失敗_保留輸入`、Kotlin `CampaignRepositoryTest.renameCampaign_改寫訂單失敗_開團與訂單都是舊名稱` |
| `list_開團狀態寫入失敗後重新載入_呈現清單一致` | 接手 | Kotlin `CampaignDetailStoreTest.send_狀態寫入失敗或衝突_顯示通知` |
| `list_開團結算失敗後重新載入_呈現清單一致` | 接手 | Kotlin `CampaignDetailStoreTest.send_結團寫入失敗_顯示通知` |

### `CampaignFeatureReminderCancellationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_修改提醒時間後取消並捨棄_不觸碰行事曆且保留連結` | 接手 | Kotlin `CampaignEditFormStoreTest.send_調整提醒後捨棄_不送出提醒要求` |

### `CampaignFeatureReminderIntegrationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `task_容器出現_轉送提醒連結載入並保存共用連結` | 接手 | Kotlin `CampaignListStoreTest.results_提醒讀取失敗_沿用提醒且不顯示通知` (先讀到提醒再斷言沿用) |
| `presentation_儲存成功_轉送內容正確的提醒請求` | 接手 | Kotlin `CampaignEditFormStoreTest.send_新增儲存_寫入一次並送出提醒與已儲存`、Kotlin `CampaignEditFormStoreTest.send_修改提醒時間_送出新的提醒要求`、Kotlin `CampaignReminderReconcilerTest.create_建立成功_以當地日期與分鐘數建立並保存識別碼`、`CalendarReminderTests.reminderTitle_開團名稱_引號包住名稱後接訂購提醒`、`SharedCalendarReminderSchedulerTests.addReminder_共用的提醒內容_寫入當天的全天事件` |
| `presentation_儲存且清除提醒意圖_轉送移除請求並清除連結` | 接手 | Kotlin `CampaignEditFormStoreTest.send_關閉提醒後儲存_送出移除要求`、Kotlin `CampaignListStoreTest.reminder_移除提醒_不詢問權限`、Kotlin `CampaignReminderReconcilerTest.remove_事件移除失敗_仍清除識別碼且不回報` (移除的是保存的事件) |

### `CampaignFeatureReminderRenameTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_改名儲存成功_轉送內容正確的重建提醒請求` | 接手 | `CampaignEditFormStoreFactoryTests.send_別處修改後重新載入_再儲存時交出改名與提醒`、Kotlin `CampaignListStoreTest.reminder_改名_重建提醒`、Kotlin `CampaignListStoreTest.reminder_等待中的改名要求被取代_仍依改名重建` |

### `CampaignFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `list_要求變更開團狀態_寫入後更新清單狀態` | 接手 | Kotlin `CampaignDetailStoreTest.send_變更狀態_以目前開團為基底寫入` |
| `list_要求結團_呈現結團確認` | 接手 | Kotlin `CampaignDetailStoreTest.send_確認結團_記錄結團日期`、`CampaignConfirmationTests.init_結團確認_帶入開團名稱` |
| `list_清單中的開團要求刪除_呈現刪除確認` | 接手 | Kotlin `CampaignListStoreTest.send_確認刪除_刪除並移除事件`、`CampaignConfirmationTests.init_刪除確認_詳情與清單文字相同` |
| `list_要求切換收款狀態_送出委派且不改本地狀態` | 接手 | Kotlin `CampaignDetailStoreTest.send_切換收款_送出相反狀態`、`CampaignRouterTests.delegate_刪除與改名與收款切換_委派給根功能`、`CampaignDetailStoreFactoryTests.send_切換收款與編輯_交出輸出而且不寫入訂單` |

### `CampaignFeatureUnchangedNameTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_編輯時保留原開團名稱_成功儲存`、`presentation_既有資料已有同名開團_未改名仍可儲存`、`presentation_兩個同名開團之一只改備註_儲存成功並保留另一團` | 接手 | Kotlin `CampaignEditFormStoreTest.send_保留原名且另有同名開團_仍可儲存`、Kotlin `CampaignEditFormStoreTest.results_編輯沒有結單日的開團_結單日取現在`、Kotlin `CampaignRulesTest.hasNameConflict_名稱沒變而舊資料已經同名_不是重名` |

### `CampaignFeatureWriteFailuresTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_儲存開團失敗_不加入清單` | 接手 | Kotlin `CampaignEditFormStoreTest.send_寫入失敗_保留輸入`、`CampaignEditUITests.testDiscardChanges_開團寫入失敗後捨棄_回到空列表且不含失敗開團` |
| `list_要求變更開團狀態但寫入失敗_保留原狀態` | 接手 | Kotlin `CampaignDetailStoreTest.send_狀態寫入失敗或衝突_顯示通知` |
| `presentation_確認結團且寫入失敗_維持未結算狀態` | 接手 | Kotlin `CampaignDetailStoreTest.send_結團寫入失敗_顯示通知` |
| `presentation_刪除寫入失敗_保留清單項目` | 接手 | Kotlin `CampaignListStoreTest.send_刪除寫入失敗_顯示通知` |

### `CampaignFeatureWritesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_確認結算開團_記錄結算日期且不改狀態` | 接手 | Kotlin `CampaignDetailStoreTest.send_確認結團_記錄結團日期`、`CampaignDetailStoreFactoryTests.send_確認結團_詳情改為已結團` |
| `presentation_確認刪除開團_從清單移除` | 接手 | Kotlin `CampaignListStoreTest.send_確認刪除_刪除並移除事件`、Kotlin `CampaignListStoreTest.close_送出後同一輪關閉_仍刪除一次`、`CampaignStoreFactoryTests.send_確認刪除_移除開團並交出名稱` |

### `CampaignIntegrationDeleteTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `campaigns_列表刪除開團並確認_清除目標歸屬且同步全部投影` | 接手 | `RootFeatureCampaignsTests.campaigns_刪除開團_清除目標訂單的歸屬` |

### `CampaignIntegrationNavigationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `dashboardOutput_載入後點選開團卡_切換分頁並推入指定詳情` | 平台測試 | 分頁與導覽路徑：`RootFeatureDeepLinksTests.dashboardOutput_點選總覽開團_切至開團頁並推入該團詳情` |
| `dashboardOutput_詳情A顯示中點選開團卡B_堆疊只剩B` | 平台測試 | 分頁與導覽路徑：`RootFeatureDeepLinksTests.dashboardOutput_點選總覽開團_切至開團頁並推入該團詳情`、`CampaignRouterTests.navigationRequested_另一個開團_取代目前的詳情` |
| `campaigns_深連結後從詳情返回列表_堆疊清空` | 平台測試 | 導覽路徑：`RootFeatureCampaignStoreTests.campaigns_換詳情與返回清單_只關閉離開的詳情` |
| `campaigns_深連結後在詳情切換收款_轉送委派並同步訂單` | 接手 | `RootFeatureCampaignsTests.campaigns_詳情切換收款_寫入目標訂單並更新訂單來源` |

### `CampaignIntegrationReceiptTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `campaigns_未收款改為已收款_同步全部投影且只寫目標訂單`、`campaigns_已收款改回未收款_同步全部投影且只寫目標訂單` | 接手 | Kotlin `CampaignDetailStoreTest.send_切換收款_送出相反狀態`、`RootFeatureCampaignsTests.campaigns_詳情切換收款_寫入目標訂單並更新訂單來源` (兩個方向都有案例) |

### `CampaignIntegrationRenameTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `campaigns_列表編輯開團改名_同步目標訂單並保留其他歸屬` | 接手 | `RootFeatureCampaignsTests.campaigns_表單儲存改名_同步更新多開團訂單` |

### `CampaignIntegrationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `campaigns_列表出現並載入開團_同步各頁開團副本` | 接手 | `CampaignLoadFeatureTests.loadRequested_重複要求且有過期開團_只讀一次且不寫入`、`RootFeatureCampaignsTests.campaigns_根功能更新開團_既有清單引用讀到新值` |
| `orders_訂單投影更新_同步開團摘要` | 接手 | `CampaignDetailStoreBridgeTests.state_訂單改為已收款_直接換成新的結算`、Kotlin `CampaignListCalculationTest.calculate_列彙總_只計入該開團的訂單` |
| `campaigns_已選取開團不在載入結果_載入完成後清除詳情` | 接手 | Kotlin `CampaignDetailStoreTest.results_清單只剩其他開團_要求關閉`、`CampaignRouterTests.path_開團在別處刪除_關閉詳情` |
| `campaigns_已選取開團仍在載入結果_載入完成後保留詳情` | 接手 | Kotlin `CampaignDetailStoreTest.send_其他開團排在前面_顯示與寫入自己的開團` (沒有送出關閉的要求) |

### `CampaignListFeatureAutoCloseTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `task_共用開團已結單_保持共用資料並委派載入` | 接手 | Kotlin `CampaignListStoreTest.results_第一次讀取_只停止結單日已過的開團` |

### `CampaignListFeatureDateContextTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `task_已載入時再次執行外觀任務_更新日期脈絡並送出載入請求`、`task_跨午夜後重新執行外觀任務_今天區段改為昨天` | 接手 | Kotlin `CampaignListStoreTest.send_跨午夜後畫面再次出現_改用目前時間`、`CampaignSectionTitleFormatStyleTests.campaignSectionTitle_日標題相對現在不同_依相對日或日期格式化` |
| `groupingSelected_列表停留期間注入時間跨午夜_標題維持原日期` | 接手 | Kotlin `CampaignListStoreTest.send_跨午夜後切換分組_沿用記錄的時間` |
| `rowSummaries_只顯示進行中開團_只投影可見開團的訂單` | 接手 | Kotlin `CampaignListCalculationTest.calculate_狀態篩選_只保留該狀態的開團`、Kotlin `CampaignListCalculationTest.calculate_列彙總_只計入該開團的訂單` |
| `dateSections_日期脈絡尚未建立_回傳空區段`、`rowSummaries_日期脈絡尚未建立_回傳空彙總` | 行為不再存在 | 日期脈絡不再是可以還沒建立的欄位；讀到開團之前以載入中狀態表示，由 Kotlin `CampaignListStoreTest.results_第一次讀到開團_計算清單` 保護 |

### `CampaignListFeatureDateSectionOrderingTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `dateSections_指定狀態_只保留該狀態開團`、`dateSections_未指定狀態_保留所有狀態的開團` | 接手 | Kotlin `CampaignListCalculationTest.calculate_狀態篩選_只保留該狀態的開團` |
| `dateSections_開團時間完全相同_依名稱遞增排序` | 接手 | Kotlin `CampaignListCalculationTest.calculate_同一天的開團_依時間再依名稱排序`、Kotlin `LocalizedStandardNameCollatorTest.compare_含數字與大小寫的名稱_數值小與小寫在前` |
| `dateSections_同一天不同時間_依時間由新到舊排序` | 接手 | Kotlin `CampaignListCalculationTest.calculate_同一天的開團_依時間再依名稱排序` |
| `dateSections_同一時刻不同時區_日分桶依時區切換`、`dateSections_同一時刻不同時區_月分桶依時區切換` | 接手 | Kotlin `CampaignListCalculationTest.calculate_同一時刻不同時區_分桶依時區切換` |

### `CampaignListFeatureDateSectionsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `dateSections_日分組_同日併入單一區段且依日期由新到舊` | 接手 | Kotlin `CampaignListCalculationTest.calculate_日分組_同日併入單一區段且依日期由新到舊` |
| `dateSections_月分組_頂層為年月且子群組依日由新到舊` | 接手 | Kotlin `CampaignListCalculationTest.calculate_月分組_頂層為年月且子群組依日由新到舊` |
| `dateSections_年分組_頂層為年且同月併入單一月子群組` | 接手 | Kotlin `CampaignListCalculationTest.calculate_年分組_頂層為年且同月併入單一月子群組` |
| `dateSections_沒有開團_回傳空陣列` | 接手 | Kotlin `CampaignListCalculationTest.calculate_狀態篩選_只保留該狀態的開團` (篩選後沒有開團時沒有區段) |
| `dateSections_規格範例的三筆日分組開團_標題依序為今天昨天與月日星期` | 平台測試 | 標題文字屬於平台的格式化：`CampaignSectionTitleFormatStyleTests.campaignSectionTitle_日標題相對現在不同_依相對日或日期格式化`；分組與順序由 Kotlin `CampaignListCalculationTest.calculate_日分組_同日併入單一區段且依日期由新到舊` 保護 |

### 缺口的處理

| 項次 | 行為 | 處理 | 測試或理由 |
| --- | --- | --- | --- |
| 1 | 詳情的日期、結算數字與分貨內容 | 補測試 | Kotlin `CampaignDetailCalculationTest.calculateCampaignDetail_有收款與未收款的訂單_每個欄位都正確`；清單列的兩個比例加進 Kotlin `CampaignListCalculationTest.calculate_列彙總_只計入該開團的訂單` |
| 2 | App 回到前景時通知共用模組 | 接受 | 與 `10` 相同，`12` 移進 `AppSession` 之後由 `AppSessionTests` 保護 |
| 3 | 名稱重複時表單的說明文字 | 接受 | 只影響文字，寫入已經擋下，重名的判斷有測試 |

## 第 2 組：開團提醒、寫入、費用項目與主檔表單

### `CampaignListFeatureInteractionsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `newCampaignTapped_列表新增操作_委派對應請求`、`editCampaignTapped_列表編輯操作_委派對應請求` | 接手 | Kotlin `CampaignListStoreTest.send_開啟開團_送出目的地`、`CampaignStoreFactoryTests.send_新增與點選與編輯_依序交出目的地` |
| `deleteCampaignTapped_列表刪除操作_委派對應請求` | 接手 | Kotlin `CampaignListStoreTest.send_確認刪除_刪除並移除事件`、`CampaignStoreFactoryTests.send_確認刪除_移除開團並交出名稱` |
| `statusFilterSelected_選取狀態篩選_日期區段只包含符合的開團` | 接手 | Kotlin `CampaignListCalculationTest.calculate_狀態篩選_只保留該狀態的開團`、Kotlin `CampaignListStoreTest.send_篩選與分組_重新計算` |
| `groupingSelected_選取日期分組_更新分組與區段標題` | 接手 | Kotlin `CampaignListCalculationTest.calculate_日分組_同日併入單一區段且依日期由新到舊`、Kotlin `CampaignListCalculationTest.calculate_月分組_頂層為年月且子群組依日由新到舊`、Kotlin `CampaignListCalculationTest.calculate_年分組_頂層為年且同月併入單一月子群組`、Kotlin `CampaignListStoreTest.send_篩選與分組_重新計算`；標題換成畫面值由 `CampaignListViewStateTests.init_月與年分組_標題對映成各自的種類` 驗證 |

### `CampaignListFeatureLoadingTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `task_載入中再次出現_委派載入而不改唯讀旗標`、`retryTapped_載入中重試_委派載入而不改唯讀旗標` | 行為不再存在 | 清單不再委派別的功能載入，也沒有唯讀的載入旗標；共用 Store 自己訂閱開團與訂單，載入中、失敗與重試由 Kotlin `CampaignListStoreTest.results_開團從未讀到_顯示失敗且可重試` 驗證 |

### `CampaignListFeatureRowSummariesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `summary_已投影的開團名稱_回傳該開團彙總` | 接手 | Kotlin `CampaignListCalculationTest.calculate_列彙總_只計入該開團的訂單` |
| `summary_未投影的開團名稱_回傳沒有訂單的空彙總` | 行為不再存在 | 不再以名稱查另一份彙總，彙總隨每一列一起算出。沒有訂單的開團彙總是零、讀不到訂單時沒有彙總，由 Kotlin `CampaignListCalculationTest.calculate_列彙總_只計入該開團的訂單`、Kotlin `CampaignListStoreTest.results_讀到過之後訂單讀取失敗_更新開團並保留彙總` 驗證 |

### `CampaignListFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `task_列表出現_更新日期脈絡並委派載入` | 接手 | Kotlin `CampaignListStoreTest.results_第一次讀到開團_計算清單`、Kotlin `CampaignListStoreTest.send_跨午夜後畫面再次出現_改用目前時間` |
| `retryTapped_載入失敗_委派載入並保留唯讀錯誤` | 接手 | Kotlin `CampaignListStoreTest.results_開團從未讀到_顯示失敗且可重試` |

### `CampaignListFeatureVisibleSectionsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `visibleSections_日期脈絡尚未建立_回傳空值` | 行為不再存在 | 區段與依據的時間在同一次計算產生，不會有區段而沒有時間。只剩時區讀不懂的情況，由 `CampaignListViewStateTests.init_不認得的時區_沒有依據的時間並記下欄位名稱` 驗證 |
| `visibleSections_沒有開團_回傳空值`、`visibleSections_篩選後沒有符合的開團_回傳空值` | 接手 | Kotlin `CampaignListCalculationTest.calculate_狀態篩選_只保留該狀態的開團`、`CampaignListViewStateTests.init_沒有開團可以顯示_分辨四種內容` |
| `visibleSections_有符合的開團且已記錄日期脈絡_回傳區段與脈絡` | 接手 | Kotlin `CampaignListStoreTest.send_跨午夜後切換分組_沿用記錄的時間`、`CampaignListViewStateTests.init_有開團_區段與欄位逐一對映` |

### `CampaignLoadFeatureAutoCloseTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `loadRequested_目前日期晚於結束日期_自動轉為已結束` | 接手 | Kotlin `CampaignListStoreTest.results_第一次讀取_只停止結單日已過的開團`、`CampaignListStoreBridgeTests.makeCampaignListStore_三個結單日已過的開團_都改為停止收單` |
| `campaignsResponse_隔日已超過結束日期_自動轉為已結束` | 接手 | Kotlin `CampaignListStoreTest.environment_隔天回到前景_停止收單一次`、Kotlin `CampaignAutoCloseTest.evaluatingAutoClose_結單日當天與隔天零點_隔天才停止收單` |
| `campaignsResponse_注入時區後已過結束日期_自動轉為已結束` | 接手 | Kotlin `CampaignListStoreTest.results_第一次讀取_只停止結單日已過的開團` 以臺北時區判斷；其他時區與日光節約日由 `campaign-auto-close` 對照檔驗證，Kotlin 端的測試在建置時產生 |
| `campaignsResponse_自動結束寫入失敗_委派失敗並重讀保存內容` | 接手 | Kotlin `CampaignListStoreTest.results_自動停止收單寫入失敗_顯示通知`；清單不再先改成已結束，所以不需要重讀來復原 |
| `loadRequested_三筆逾期開團_各寫一次且寫完後重讀一次` | 接手 | 各寫一次：Kotlin `CampaignListStoreTest.results_第一次讀取_只停止結單日已過的開團`、`CampaignListStoreBridgeTests.makeCampaignListStore_三個結單日已過的開團_都改為停止收單`；寫完後只重讀一次不再存在，清單由查詢訂閱更新 |
| `refreshRequested_逾期開團改回進行中_重新讀取後仍是進行中` | 接手 | Kotlin `CampaignListStoreTest.environment_同一天回到前景_不再停止手動改回的開團`、`CampaignListStoreBridgeTests.state_改回收單中後重新讀取_仍是收單中` |

### `CampaignLoadFeatureDatesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `loadRequested_開團沒有結束日期_維持進行中狀態` | 接手 | Kotlin `CampaignAutoCloseTest.evaluatingAutoClose_各種狀態與結單日_只停止結單日已過的開團`、Kotlin `CampaignListStoreTest.results_第一次讀取_只停止結單日已過的開團` |
| `loadRequested_今天為開團結束日期_仍維持進行中` | 接手 | Kotlin `CampaignAutoCloseTest.evaluatingAutoClose_結單日當天與隔天零點_隔天才停止收單`、Kotlin `CampaignListStoreTest.results_第一次讀取_只停止結單日已過的開團` |
| `loadRequested_注入時區後結束日為今天_維持進行中` | 接手 | Kotlin `CampaignListStoreTest.results_第一次讀取_只停止結單日已過的開團` 以臺北時區判斷；其他時區由 `campaign-auto-close` 對照檔驗證 |

### `CampaignLoadFeatureRequestsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `loadRequested_第一次讀取暫停時重複請求_只讀取與結單一次` | 接手 | 只讀取一次：`CampaignLoadFeatureTests.loadRequested_重複要求且有過期開團_只讀一次且不寫入`；只結單一次：Kotlin `CampaignListStoreTest.results_同一天另一個清單讀到_不重複評估`、Kotlin `CampaignListStoreTest.environment_隔天回到前景_停止收單一次` |
| `loadRequested_首次讀取失敗後再次請求_重新讀取成功` | 接手 | `CampaignLoadFeatureTests.loadRequested_讀取失敗後再次要求_保留內容並再讀一次`、Kotlin `CampaignListStoreTest.results_開團從未讀到_顯示失敗且可重試` |
| `refreshRequested_第一次讀取途中收到變更_讀完後再讀一次` | 改名 | 函式名稱不變，搬到 `CampaignLoadFeatureTests.refreshRequested_第一次讀取途中收到變更_讀完後再讀一次`，斷言相同；內容套用後不再另外委派 |
| `refreshRequested_從未載入_不讀取且首次載入包含變更` | 改名 | 函式名稱不變，搬到 `CampaignLoadFeatureTests.refreshRequested_從未載入_不讀取且首次載入包含變更`，斷言相同；內容套用後不再另外委派 |

### `CampaignLoadFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `loadRequested_讀取成功_共用清單與載入狀態更新` | 接手 | `CampaignLoadFeatureTests.loadRequested_重複要求且有過期開團_只讀一次且不寫入`、Kotlin `CampaignListStoreTest.results_第一次讀到開團_計算清單` |
| `loadRequested_讀取失敗_保留共用清單並委派錯誤` | 接手 | `CampaignLoadFeatureTests.loadRequested_讀取失敗後再次要求_保留內容並再讀一次`、Kotlin `CampaignListStoreTest.results_開團從未讀到_顯示失敗且可重試`；失敗文字由 `SnapshotCampaignsTests.campaignListView_載入失敗_符合基準圖` 驗證，中英文翻譯是否存在由 `LocalizationCatalogTests.findBlankLocalizations_每個需翻譯條目_中英文值皆非空白` 檢查 |
| `loadRequested_已載入_略過讀取` | 改名 | 改名為 `CampaignLoadFeatureTests.loadRequested_已載入_不讀取`，斷言相同；清單自己的 Store 由 Kotlin `CampaignListStoreTest.send_跨午夜後畫面再次出現_改用目前時間` 驗證三個來源都不重讀 |

### `CampaignPresentationFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `present_沒有呈現中的目的地_直接設進表單` | 接手 | `CampaignRouterTests.navigationRequested_前往表單_只開啟一個表單` |
| `finishFormClosing_關閉中有暫存通知_通知移進通知狀態` | 接手 | `CampaignPresentationFeatureTests.finishFormClosing_關閉動畫結束_不再佔用畫面`、`CampaignAlertPlanTests.init_表單佔用畫面_不呈現任何內容`、`CampaignAlertPlanTests.init_清單與詳情都有通知_先呈現詳情的通知`；通知一直留在 Store，不再有暫存。畫面把兩者接起來由 `CampaignEditUITests.testSaveButtonTapped_開啟提醒但行事曆權限被拒_表單關閉後顯示通知` 驗證 |
| `closeFormForSave_表單開啟中_清空目的地並標記關閉中` | 接手 | `CampaignPresentationFeatureTests.form_儲存後_委派改名與提醒並移除表單` |
| `showNameConflict_表單開啟中_寫入重名原因且表單維持開啟` | 接手 | Kotlin `CampaignEditFormStoreTest.send_名稱重複_不寫入且改名才清除提示`、`CampaignEditFormStoreFactoryTests.send_名稱重複_不寫入並說明` |
| `destination_關閉表單_清空目的地並標記關閉中` | 接手 | `CampaignPresentationFeatureTests.form_要求關閉_移除表單後可以再開啟`、`CampaignRouterTests.formOutputReceived_要求關閉_動畫結束後不再佔用畫面` |
| `notice_關閉提示_只清空通知狀態` | 接手 | Kotlin `CampaignListStoreTest.send_刪除寫入失敗_顯示通知`、Kotlin `CampaignDetailStoreTest.send_狀態寫入失敗或衝突_顯示通知`、`CampaignStoreFactoryTests.send_事件沒有移除的要求_顯示通知後可以關閉` |
| `destination_表單送出名稱_轉交儲存意圖` | 接手 | Kotlin `CampaignEditFormStoreTest.send_新增儲存_寫入一次並送出提醒與已儲存` |
| `destination_確認刪除_轉交刪除意圖` | 沒有接手 (部分) | 收到確認之後刪除：Kotlin `CampaignListStoreTest.send_確認刪除_刪除並移除事件`、Kotlin `CampaignDetailStoreTest.send_確認刪除_完成後通知並要求關閉`；詳情確認框的按鈕：`CampaignDetailUITests.testConfirmDelete_詳情確認刪除_返回列表並移除該列`。清單確認框的按鈕送出哪個意圖沒有測試，見「缺口的處理」 |
| `destination_確認結團_轉交結團意圖` | 接手 | Kotlin `CampaignDetailStoreTest.send_確認結團_記錄結團日期`、`CampaignDetailStoreFactoryTests.send_確認結團_詳情改為已結團`；確認框的按鈕與詳情的刪除共用同一個分支，由 `CampaignDetailUITests.testConfirmDelete_詳情確認刪除_返回列表並移除該列` 驗證 |
| `notice_前往設定_呼叫開啟設定服務` | 沒有接手 (部分) | Kotlin `CampaignListStoreTest.reminder_權限被拒_顯示通知並可開啟設定`、`SharedSystemSettingsOpenerTests.open_服務開啟較慢_立刻返回`；只有權限被拒時附上按鈕由 `CampaignNoticeTests.title_每個通知_說明原因並決定能否前往設定` 驗證。按鈕有沒有送出開啟設定的意圖沒有測試，見「缺口的處理」 |
| `noticeRequested_表單開啟中_暫存通知且保留表單` | 接手 | `CampaignAlertPlanTests.init_表單佔用畫面_不呈現任何內容`；畫面把兩者接起來由 `CampaignEditUITests.testSaveButtonTapped_開啟提醒但行事曆權限被拒_表單關閉後顯示通知` 驗證 |
| `noticeRequested_確認框開啟中_暫存通知且保留確認框` | 接手 | `CampaignAlertPlanTests.init_同時有確認與通知_只呈現確認` |
| `destination_確認框關閉_呈現暫存通知` | 接手 | Kotlin `CampaignListStoreTest.send_取消刪除_不寫入` 清掉確認，`CampaignAlertPlanTests.init_清單與詳情都有通知_先呈現詳情的通知` 在沒有確認時呈現通知 |
| `noticeRequested_表單關閉中_暫存通知且通知狀態維持空白` | 接手 | `CampaignPresentationFeatureTests.finishFormClosing_關閉動畫結束_不再佔用畫面` (關閉中仍佔用畫面)、`CampaignAlertPlanTests.init_表單佔用畫面_不呈現任何內容`；畫面把兩者接起來由 `CampaignEditUITests.testSaveButtonTapped_開啟提醒但行事曆權限被拒_表單關閉後顯示通知` 驗證 |
| `noticeRequested_沒有表單_直接呈現通知狀態` | 接手 | `CampaignAlertPlanTests.init_清單與詳情都有通知_先呈現詳情的通知` |

### `CampaignPresentationQueueTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `present_沒有目的地_直接呈現通知`、`presentPendingNotice_目的地已關閉_呈現通知並清空佇列` | 接手 | `CampaignAlertPlanTests.init_清單與詳情都有通知_先呈現詳情的通知`；關閉後清掉通知由 Kotlin `CampaignListStoreTest.send_刪除寫入失敗_顯示通知` 驗證 |
| `present_提示顯示中收到新通知_保留原提示` | 行為不再存在 | App 不再自己保留原本的提示：Store 換成最新的一則，已經呈現的 alert 由系統忽略之後的改變，使用者看到的仍是原本那一則 (D33) |
| `present_表單開啟中_暫存通知且表單維持開啟` | 接手 | `CampaignAlertPlanTests.init_表單佔用畫面_不呈現任何內容`；畫面把兩者接起來由 `CampaignEditUITests.testSaveButtonTapped_開啟提醒但行事曆權限被拒_表單關閉後顯示通知` 驗證 |
| `present_確認框開啟中_暫存通知且確認框保留`、`finishFormClosing_確認框仍開啟_暫存通知繼續等待` | 接手 | `CampaignAlertPlanTests.init_同時有確認與通知_只呈現確認` |
| `present_表單關閉中_暫存通知而不設進目的地`、`finishFormClosing_有暫存通知_移進通知並清空暫存` | 接手 | `CampaignPresentationFeatureTests.finishFormClosing_關閉動畫結束_不再佔用畫面`、`CampaignAlertPlanTests.init_表單佔用畫面_不呈現任何內容`、`CampaignAlertPlanTests.init_清單與詳情都有通知_先呈現詳情的通知`；畫面把兩者接起來由 `CampaignEditUITests.testSaveButtonTapped_開啟提醒但行事曆權限被拒_表單關閉後顯示通知` 驗證 |
| `present_關閉中連續兩則_只保留最新一則` | 接手 | 沒有另外暫存的通知，表單關閉中收到的通知直接留在 Store，連續兩則時換成最新的：Kotlin `CampaignListStoreTest.send_已有通知又失敗_換成最新的一則` |
| `beginFormClosing_父層接受儲存_標記關閉中` | 接手 | `CampaignPresentationFeatureTests.form_儲存後_委派改名與提醒並移除表單` |
| `markFormClosing_目的地仍是表單_標記關閉中` | 接手 | `CampaignPresentationFeatureTests.form_要求關閉_移除表單後可以再開啟`、`CampaignRouterTests.formOutputReceived_要求關閉_動畫結束後不再佔用畫面` |
| `markFormClosing_目的地為空_維持已關閉` | 接手 | `CampaignRouterTests.formOutputReceived_沒有表單_不處理` |
| `finishFormClosing_沒有暫存通知_只清除關閉旗標` | 接手 | `CampaignPresentationFeatureTests.finishFormClosing_關閉動畫結束_不再佔用畫面` |
| `finishFormClosing_通知已移出後再次呼叫_維持原通知` | 行為不再存在 | 通知不再從暫存移出，一直留在共用 Store；關閉表單只清掉佔用的旗標 |
| `finishFormClosing_目的地又開了新表單_暫存通知繼續等待` | 接手 | `CampaignPresentationFeatureTests.form_要求關閉_移除表單後可以再開啟` (再開啟後仍佔用畫面)、`CampaignAlertPlanTests.init_表單佔用畫面_不呈現任何內容` |

### `CampaignReminderFeatureFailuresTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `reconcileRequested_行事曆權限遭拒_回報權限被拒` | 接手 | Kotlin `CampaignListStoreTest.reminder_權限被拒_顯示通知並可開啟設定` |
| `reconcileRequested_行事曆權限受限制_回報權限受限`、`reconcileRequested_儲存行事曆事件失敗_回報建立失敗` | 接手 | Kotlin `CampaignListStoreTest.reminder_無法建立_顯示原因` |
| `reconcileRequested_沒有可寫入行事曆_回報行事曆無法使用`、`reconcileRequested_建立事件未提供識別碼_回報建立失敗` | 接手 | Kotlin `CampaignReminderReconcilerTest.create_事件沒有建立_回報原因且不保存`；系統錯誤換成失敗種類由 `SharedCalendarReminderSchedulerTests.addReminder_服務丟出錯誤_交回失敗種類` 驗證 |
| `reconcileRequested_保存提醒連結失敗_回報建立失敗` | 接手 | Kotlin `CampaignReminderReconcilerTest.create_識別碼保存失敗_移除剛建立的事件並回報建立失敗` |
| `reconcileRequested_重建新事件失敗_保留舊連結且不移除舊事件` | 接手 | Kotlin `CampaignReminderReconcilerTest.create_事件沒有建立_回報原因且不保存` |
| `reconcileRequested_重建時無可寫入行事曆_連結仍指向舊事件且不移除` | 接手 | Kotlin `CampaignListStoreTest.reminder_重建時沒有可寫入的行事曆_保留舊提醒` |

### `CampaignReminderFeatureRebuildTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `reconcileRequested_改名重建_以新標題建立新事件並移除舊事件` | 接手 | Kotlin `CampaignListStoreTest.reminder_改名_重建提醒`、Kotlin `CampaignListStoreTest.reminder_等待中的改名要求被取代_仍依改名重建` (新事件用新名稱)；標題由 `SharedCalendarReminderSchedulerTests.addReminder_共用的提醒內容_寫入當天的全天事件` 驗證 |
| `reconcileRequested_時間重建_以新日期與提示位移建立新事件並移除舊事件` | 接手 | Kotlin `CampaignReminderReconcilerTest.reminderAction_提醒意圖與既有內容組合_回傳預期動作`、Kotlin `CampaignReminderReconcilerTest.create_建立成功_以當地日期與分鐘數建立並保存識別碼`、Kotlin `CampaignListStoreTest.reminder_處理中收到新要求_完成後才重建` |
| `reconcileRequested_重建舊事件為新事件_連結先指向新事件再移除舊事件`、`reconcileRequested_建立新事件成功_之後才移除舊事件` | 接手 | Kotlin `CampaignReminderReconcilerTest.create_重建_新識別碼保存後才移除舊事件` |
| `reconcileRequested_重建後移除舊事件失敗_保留新連結並回報` | 接手 | Kotlin `CampaignReminderReconcilerTest.create_重建後移除舊事件失敗_保留新識別碼並回報`、Kotlin `CampaignListStoreTest.reminder_重建時舊事件移除失敗_指向新事件並顯示通知` |

### `CampaignReminderFeatureRemovalTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `reconcileRequested_移除提醒且事件移除失敗_仍清除連結且不回報` | 接手 | Kotlin `CampaignReminderReconcilerTest.remove_事件移除失敗_仍清除識別碼且不回報` |
| `reconcileRequested_移除提醒但連結移除失敗_保留連結並回報` | 接手 | Kotlin `CampaignReminderReconcilerTest.remove_識別碼清除失敗_保留提醒並回報` |
| `campaignRemoved_沒有事件識別碼_清除共用連結且未呼叫移除連結` | 沒有接手 (部分) | Kotlin `CampaignListStoreTest.close_送出後同一輪關閉_仍刪除一次` (只有一次刪除，沒有另外移除連結)、Kotlin `CampaignRepositoryTest.saveReminderLink與removeCampaign_同一個開團有兩筆提醒_更新最早的一筆並全部刪除` (同一筆交易刪除提醒)；畫面上的提醒由查詢訂閱更新。狀態裡的提醒同時移除沒有測試，見「缺口的處理」 |
| `campaignRemoved_有事件識別碼_清除共用連結並移除事件` | 沒有接手 (部分) | 刪除後移除事件：Kotlin `CampaignListStoreTest.send_確認刪除_刪除並移除事件`、Kotlin `CampaignReminderReconcilerTest.deleteCampaign_有提醒_刪除後移除事件` (事件識別碼也有斷言)。狀態裡的提醒同時移除沒有測試，見「缺口的處理」 |
| `campaignRemoved_事件移除失敗_連結維持清除並回報` | 沒有接手 (部分) | Kotlin `CampaignListStoreTest.send_刪除後事件移除失敗_顯示通知`、Kotlin `CampaignDetailStoreTest.send_刪除後事件移除失敗_要求清單提示`、Kotlin `CampaignListStoreTest.send_詳情回報事件移除失敗_顯示通知`。狀態裡的提醒同時移除沒有測試，見「缺口的處理」 |

### `CampaignReminderFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `linksRequested_尚未載入_載入並保存連結` | 接手 | Kotlin `CampaignListStoreTest.results_提醒讀取失敗_沿用提醒且不顯示通知` (前半段讀到提醒並保存)、Kotlin `CampaignDetailStoreTest.results_讀到提醒_顯示提醒時間` |
| `linksRequested_已載入過_不重複讀取` | 行為不再存在 | 提醒改由查詢訂閱取得，沒有「載入過就略過」的要求 |
| `linksRequested_載入失敗_連結維持空且不回報` | 接手 | Kotlin `CampaignListStoreTest.results_提醒讀取失敗_沿用提醒且不顯示通知` |
| `reconcileRequested_建立提醒_以指定日期與提示位移建立事件並保存連結` | 接手 | Kotlin `CampaignReminderReconcilerTest.create_建立成功_以當地日期與分鐘數建立並保存識別碼`、Kotlin `CampaignListStoreTest.reminder_新增提醒_詢問權限後建立一次`、`SharedCalendarReminderSchedulerTests.addReminder_共用的提醒內容_寫入當天的全天事件` |
| `reconcileRequested_移除提醒_移除事件與連結且不請求權限` | 接手 | Kotlin `CampaignListStoreTest.reminder_移除提醒_不詢問權限` (先移除原本的事件再清除連結)、Kotlin `CampaignReminderReconcilerTest.remove_事件移除失敗_仍清除識別碼且不回報` |

### `CampaignReminderReconcileTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `decide_提醒意圖與既有內容組合_回傳預期調解` | 沒有接手 (部分) | Kotlin `CampaignReminderReconcilerTest.reminderAction_提醒意圖與既有內容組合_回傳預期動作`；重建時移除既有的事件由 Kotlin `CampaignListStoreTest.reminder_改名_重建提醒` 驗證。沒有原名稱而已有提醒的兩種組合沒有接手，見「缺口的處理」 |
| `defaultTimestamp_結單日有無設定_取對應日期上午九點` | 接手 | Kotlin `CampaignEditFormStoreTest.results_編輯沒有提醒的開團_取結單日上午九點`、Kotlin `CampaignEditFormStoreTest.results_編輯沒有結單日的開團_結單日取現在`、Kotlin `CampaignEditFormStoreTest.initialState_新增表單_帶預設內容` |

### `CampaignReminderRequestTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `make_固定時間戳_組出當日起始與分鐘提示位移` | 接手 | Kotlin `CampaignReminderReconcilerTest.create_建立成功_以當地日期與分鐘數建立並保存識別碼`、`SharedCalendarReminderSchedulerTests.addReminder_共用的提醒內容_寫入當天的全天事件` |

### `CampaignSavePlanConflictsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `conflicts_名稱與編輯識別值組合_只拒絕其他開團的同名新名稱` | 接手 | Kotlin `CampaignRulesTest.hasNameConflict_新增同名_前後空白與正規等價都是重名`、Kotlin `CampaignRulesTest.hasNameConflict_改成同名與改成新名稱_只有同名是重名`、Kotlin `CampaignRulesTest.hasNameConflict_名稱沒變而舊資料已經同名_不是重名`、Kotlin `CampaignRulesTest.hasNameConflict_同一個開團已改成輸入的名稱_不是重名` |

### `CampaignSavePlanTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `make_新增_組出新識別值與空結算日期` | 接手 | Kotlin `CampaignEditFormStoreTest.send_新增儲存_寫入一次並送出提醒與已儲存`、`CampaignEditFormStoreBridgeTests.send_逐欄輸入後儲存_寫入同樣內容` |
| `make_編輯_保留原識別值與結算日期` | 接手 | Kotlin `CampaignEditFormStoreTest.send_編輯已結團的開團_保留結團日期` (備註以頭尾帶空白與換行輸入) |
| `make_原名有無變更_僅原開團改名時產生連動` | 接手 | Kotlin `CampaignEditFormStoreTest.send_改名_改用改名寫入並通知改名`、Kotlin `CampaignEditFormStoreTest.send_編輯已結團的開團_保留結團日期`、Kotlin `CampaignEditFormStoreTest.send_新增儲存_寫入一次並送出提醒與已儲存` |
| `make_提醒意圖與既有連結_組出完整請求或略過` | 接手 | Kotlin `CampaignEditFormStoreTest.send_修改提醒時間_送出新的提醒要求`、Kotlin `CampaignEditFormStoreTest.send_關閉提醒後儲存_送出移除要求`、Kotlin `CampaignEditFormStoreTest.send_改名_改用改名寫入並通知改名`、`CampaignEditFormStoreFactoryTests.send_別處修改後重新載入_再儲存時交出改名與提醒` (新舊名稱都交出)、Kotlin `CampaignReminderReconcilerTest.reminderAction_提醒意圖與既有內容組合_回傳預期動作` |

### `CampaignWritesFeatureDeleteTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `deleteRequested_刪除成功_只移除目標並回報交易事件識別碼` | 接手 | Kotlin `CampaignListStoreTest.close_送出後同一輪關閉_仍刪除一次`、Kotlin `CampaignListStoreTest.send_確認刪除_刪除並移除事件`、`CampaignStoreFactoryTests.send_確認刪除_移除開團並交出名稱`；以交易回傳的事件識別碼移除事件由 Kotlin `CampaignReminderReconcilerTest.deleteCampaign_有提醒_刪除後移除事件` 驗證 |
| `deleteRequested_刪除失敗_清單不變且不送刪除完成` | 接手 | Kotlin `CampaignListStoreTest.send_刪除寫入失敗_顯示通知`、Kotlin `CampaignDetailStoreTest.send_刪除寫入失敗_顯示通知`、Kotlin `CampaignReminderReconcilerTest.deleteCampaign_寫入失敗_不移除事件` |

### `CampaignWritesFeatureRenameTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `saveRequested_改名成功_先改名再送儲存完成` | 接手 | Kotlin `CampaignEditFormStoreTest.send_改名_改用改名寫入並通知改名`、`CampaignEditFormStoreFactoryTests.send_別處修改後重新載入_再儲存時交出改名與提醒` |
| `saveRequested_改名失敗_回報儲存失敗且不送儲存完成` | 接手 | Kotlin `CampaignEditFormStoreTest.send_寫入失敗_保留輸入`、Kotlin `CampaignRepositoryTest.renameCampaign_改寫訂單失敗_開團與訂單都是舊名稱` |

### `CampaignWritesFeatureSaveTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `saveRequested_新增或編輯成功_更新共用清單並最後回報提醒` | 接手 | Kotlin `CampaignEditFormStoreTest.send_新增儲存_寫入一次並送出提醒與已儲存`、Kotlin `CampaignEditFormStoreTest.send_編輯已結團的開團_保留結團日期`、Kotlin `CampaignRulesTest.compare_日期不同與相同_由新到舊再依編號`；清單由查詢訂閱更新 |
| `saveRequested_開團日期相同_共用清單依編號排列` | 接手 | Kotlin `CampaignRulesTest.compare_日期不同與相同_由新到舊再依編號`；清單畫面改為同一時刻依名稱排序，由 Kotlin `CampaignListCalculationTest.calculate_同一天的開團_依時間再依名稱排序` 驗證 |
| `saveRequested_儲存失敗_清單不變且不送儲存完成` | 接手 | Kotlin `CampaignEditFormStoreTest.send_寫入失敗_保留輸入` |

### `CampaignWritesFeatureSettleTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `settleRequested_寫入成功_只更新結算日期` | 接手 | Kotlin `CampaignDetailStoreTest.send_確認結團_記錄結團日期` |
| `settleRequested_寫入失敗_保留開團並回報失敗` | 接手 | Kotlin `CampaignDetailStoreTest.send_結團寫入失敗_顯示通知` |
| `settleResponse_等待期間開團已變更_只套用結算日期` | 接手 | Kotlin `CampaignDetailStoreTest.send_變更狀態_以目前開團為基底寫入` (結團與變更狀態共用同一段讀取目前開團再寫入的程式)、Kotlin `CampaignBaseCheckTest.saveCampaign與renameCampaign_基底有一個欄位不同_回報衝突且不寫入` |

### `CampaignWritesFeatureStatusTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `statusChangeRequested_寫入成功_只更新狀態` | 接手 | Kotlin `CampaignDetailStoreTest.send_變更狀態_以目前開團為基底寫入` |
| `statusChangeRequested_寫入失敗_保留開團並回報失敗` | 接手 | Kotlin `CampaignDetailStoreTest.send_狀態寫入失敗或衝突_顯示通知` |
| `statusResponse_等待期間開團已變更_只套用狀態` | 接手 | Kotlin `CampaignDetailStoreTest.send_變更狀態_以目前開團為基底寫入`、Kotlin `CampaignBaseCheckTest.saveCampaign與renameCampaign_基底有一個欄位不同_回報衝突且不寫入` |

### `CampaignWritesFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `statusChangeRequested_找不到或狀態未變_不寫入且不發出回應` | 接手 | Kotlin `CampaignDetailStoreTest.send_狀態相同_不寫入`、Kotlin `CampaignDetailStoreTest.send_開團已在別處刪除_顯示通知且不寫入`；找不到開團時改為告知使用者 |
| `settleRequested_找不到或已結團_不寫入且不發出回應` | 接手 | Kotlin `CampaignDetailStoreTest.send_已結團_不詢問結團`、Kotlin `CampaignDetailStoreTest.send_確認結團時已在別處結團_不寫入`、Kotlin `CampaignDetailStoreTest.results_開團不存在_要求關閉一次` |
| `statusResponse_目標已不存在_不新增開團`、`settleResponse_目標已不存在_不新增開團` | 接手 | Kotlin `CampaignDetailStoreTest.send_開團已在別處刪除_顯示通知且不寫入`、Kotlin `CampaignBaseCheckTest.saveCampaign與renameCampaign_開團已刪除_回報衝突且不新增` |

### `FeeItemEditFormFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_新增表單_草稿為預設值` | 接手 | Kotlin `FeeItemFormTest.addingFeeItemForm_新開啟_草稿為預設值` |
| `init_編輯比例費用_預設值以百分比顯示` | 接手 | Kotlin `FeeItemFormTest.editingFeeItemForm_比例費用_預設值以百分比顯示` |
| `binding_算法切換為比例_顯示比例基準`、`binding_算法切換為固定金額_隱藏比例基準` | 接手 | Kotlin `FeeItemFormTest.send_修改欄位_比例顯示比例基準且數值不變`、Kotlin `FeeItemFormTest.addingFeeItemForm_新開啟_草稿為預設值`、Kotlin `FeeItemFormTest.editingFeeItemForm_比例費用_預設值以百分比顯示`、`FeeItemManagementStoreFactoryTests.send_切換計算方式_輸入保留並顯示比例基準` |
| `saveButtonTapped_名稱只有空白_留在表單並顯示名稱錯誤`、`saveButtonTapped_比例超過百分之百_留在表單並顯示比例錯誤`、`saveButtonTapped_固定金額為負數_留在表單並顯示金額錯誤` | 接手 | Kotlin `FeeItemFormTest.send_名稱或數值不合法_留在表單顯示原因且不寫入` |
| `saveButtonTapped_新增時名稱與既有費用項目相同_留在表單並顯示名稱已存在` | 接手 | Kotlin `FeeItemFormTest.send_新增時名稱已存在_留在表單顯示原因` |
| `saveButtonTapped_被訂單來源引用時改算法_留在表單並列出引用的訂單來源` | 接手 | Kotlin `FeeItemFormTest.send_被訂單來源引用時改算法_列出引用的訂單來源` |
| `saveButtonTapped_改名撞名且算法不同被引用_拒絕合併且不出確認框` | 接手 | Kotlin `FeeItemRulesTest.mergeBlockers_被改名那筆被引用且兩邊算法不同_列出引用被改名那筆的訂單來源`、Kotlin `FeeItemFormTest.send_撞名且算法不同被引用_拒絕且不詢問合併` |
| `saveButtonTapped_改名撞名且修改被引用的算法_拒絕合併且不出確認框` | 接手 | Kotlin `FeeItemRulesTest.mergeBlockers_被改名那筆被引用且送出算法不同於已存_列出引用的訂單來源`、Kotlin `FeeItemFormTest.send_撞名且算法不同被引用_拒絕且不詢問合併` |
| `saveButtonTapped_改名撞到被引用且算法不同的既有名稱_拒絕合併且不出確認框` | 接手 | Kotlin `FeeItemFormTest.send_撞名且算法不同被引用_拒絕且不詢問合併` |
| `saveButtonTapped_改名撞到被引用的既有名稱並改算法_拒絕合併且不出確認框` | 接手 | Kotlin `FeeItemFormTest.send_撞名並改算法而既有項目被引用_拒絕且不詢問合併` |
| `saveButtonTapped_改名撞名可合併_呈現單一確認框` | 接手 | Kotlin `FeeItemFormTest.send_撞名可合併後取消_回到表單不寫入`、`FeeItemEditUITests.testSaveButtonTapped_費用項目改名撞名_呈現單一確認框與三個動作`；兩個合併按鈕各自對應的合併方式由 `FeeItemEditUITests.testTapAlertButton_合併並保留既有設定_只剩一筆且預設值不變`、`FeeItemEditUITests.testTapAlertButton_合併並改用新設定_只剩一筆且採用輸入的預設值` 驗證 |
| `saveButtonTapped_新增有效的費用項目_送出費用項目` | 接手 | Kotlin `FeeItemFormTest.send_新增有效的費用項目_寫入後關閉表單` |
| `saveButtonTapped_比例以百分比輸入_送出小數預設值`、`saveButtonTapped_比例超過兩位小數_捨入到百分比兩位` | 接手 | Kotlin `FeeItemFormTest.send_比例超過兩位小數_捨入到百分比兩位`、`FeeItemManagementStoreBridgeTests.makeFeeItemManagementStore_新增比例費用_寫入後關閉表單` |
| `binding_輸入後才改為比例_捨入到百分比兩位` | 接手 | Kotlin `FeeItemFormTest.send_輸入後才改為比例_捨入到百分比兩位` |
| `binding_既有費率超過兩位小數_只改名稱時維持原值` | 接手 | Kotlin `FeeItemFormTest.send_既有費率超過兩位小數只改名稱_維持原值` |
| `candidate_既有費率改動後改回相同數值_維持原值`、`candidate_既有費率改成畫面顯示的兩位小數_算未儲存的變更` | 接手 | Kotlin `FeeItemFormTest.candidate_既有費率改動後改回_維持原值`；算法換過再換回時數值不變由 Kotlin `FeeItemFormTest.send_修改欄位_比例顯示比例基準且數值不變` 驗證 |
| `saveButtonTapped_比例捨入後剛好百分之百_送出費用項目` | 接手 | Kotlin `FeeItemFormTest.send_比例捨入後剛好百分之百_寫入` |
| `candidate_固定金額超過兩位小數_維持原值` | 接手 | Kotlin `FeeItemFormTest.send_固定金額超過兩位小數_維持原值` |
| `saveButtonTapped_編輯名稱不變_送出原名稱且不撞名` | 接手 | Kotlin `FeeItemFormTest.send_編輯時名稱不變_以原名稱更新` |
| `destination_選擇合併並保留既有設定_送出保留既有設定的撞名處理` | 接手 | Kotlin `FeeItemFormTest.send_確認合併並保留既有設定_送出保留既有的撞名處理` |
| `destination_選擇合併並改用新設定_送出改用新設定的撞名處理` | 接手 | Kotlin `FeeItemFormTest.send_確認合併並改用新設定_送出改用新設定的撞名處理` |
| `destination_選擇取消_留在表單且不送出` | 接手 | Kotlin `FeeItemFormTest.send_撞名可合併後取消_回到表單不寫入`、`FeeItemEditUITests.testTapAlertButton_合併確認選取消_兩筆費用項目都保留` |
| `cancelButtonTapped_有未儲存的變更_呈現捨棄確認`、`cancelButtonTapped_沒有未儲存的變更_關閉表單`、`destination_確認捨棄變更_關閉表單` | 接手 | Kotlin `FeeItemFormTest.send_取消表單_有變更時先確認`、`FeeItemManagementStoreFactoryTests.send_有輸入時取消_先詢問再關閉`、`FeeItemManagementStoreFactoryTests.send_沒有輸入時取消_關閉表單並收起鍵盤`；捨棄確認的按鈕由 `FeeItemEditUITests.testTapAlertButton_合併確認選取消_兩筆費用項目都保留` 驗證 |

### `FeeItemManagementFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `items_目錄的費用項目未排序_清單依名稱排序`、`task_畫面出現_讀取目錄並採用費用項目` | 接手 | Kotlin `FeeItemManagementStoreTest.send_開始讀取_清單依名稱排序` |
| `items_目錄沒有費用項目_清單為空` | 接手 | Kotlin `FeeItemManagementStoreTest.send_目錄沒有費用項目_清單為空且已讀到` |
| `task_費用項目讀取失敗_標記載入失敗且保留原目錄` | 沒有接手 (部分) | 標記失敗：Kotlin `FeeItemManagementStoreTest.results_費用項目讀取失敗後成功_失敗標示保留到成功`；整個查詢失敗時保留清單：Kotlin `FeeItemManagementStoreTest.results_其他種類失敗與整個查詢失敗_清單保留`。讀過之後只有費用項目讀取失敗時保留清單沒有接手，見「缺口的處理」 |
| `task_已完成首次載入_不再讀取目錄` | 沒有接手 | 清單改由查詢訂閱取得，但畫面再次出現時仍會在上次讀取失敗後要求重讀，讀過就略過的條件沒有測試，見「缺口的處理」 |
| `addButtonTapped_按下新增_開啟以目前目錄為依據的新增表單` | 接手 | Kotlin `FeeItemFormTest.addingFeeItemForm_新開啟_草稿為預設值`、Kotlin `FeeItemFormTest.send_新增時名稱已存在_留在表單顯示原因`、Kotlin `FeeItemFormSavingTest.send_新增表單開著時主檔改變_以最新主檔判斷撞名` |
| `editButtonTapped_開啟編輯表單_草稿為既有設定` | 接手 | Kotlin `FeeItemFormTest.editingFeeItemForm_比例費用_預設值以百分比顯示`、Kotlin `FeeItemFormSavingTest.send_讀取途中改點另一項_只開啟最後點的`、`FeeItemManagementStoreBridgeTests.send_編輯既有費用項目_表單逐欄帶入設定` |
| `deleteButtonTapped_按下刪除_呈現刪除確認框` | 沒有接手 (部分) | Kotlin `FeeItemManagementStoreTest.send_要求刪除後取消_不寫入`、`LookupManagementUITests.testConfirmDelete_確認刪除費用項目_清單移除該名稱` (確認框的「刪除」)。這一頁按「取消」送出哪個意圖，以及說明文字帶入的名稱沒有接手，見「缺口的處理」 |
| `destination_新增表單送出且寫入成功_整份採用目錄` | 接手 | Kotlin `FeeItemFormTest.send_新增有效的費用項目_寫入後關閉表單`、`FeeItemManagementStoreBridgeTests.makeFeeItemManagementStore_新增比例費用_寫入後關閉表單` (清單出現新項目) |
| `destination_刪除確認後_刪除費用項目並採用回傳目錄` | 接手 | Kotlin `FeeItemManagementStoreTest.send_確認刪除_寫入一次`、`LookupManagementUITests.testConfirmDelete_確認刪除費用項目_清單移除該名稱` |
| `destination_編輯表單送出且改名成功_採用目錄並送出受影響的訂單` | 接手 | Kotlin `FeeItemFormTest.send_既有費率超過兩位小數只改名稱_維持原值`；不再帶著受影響的訂單委派，改由資料庫的變更通知讓訂單重新讀取，由 `RootFeatureLookupSyncTests.launch_類別改名後變更通知到達_訂單與選項都只剩新名稱`、`SharedWriteThenTCAEditTests.saveRequested_重新載入之後存檔_保留改寫後的值` 驗證 |
| `destination_編輯表單送出且合併成功_送出受影響的訂單與撞名處理` | 接手 | Kotlin `FeeItemFormTest.send_確認合併並保留既有設定_送出保留既有的撞名處理`；訂單重新讀取同上一列 |
| `updateResponse_服務拒絕_走通知狀態並列出引用的訂單來源` | 接手 | Kotlin `FeeItemFormSavingTest.send_寫入時被拒絕_表單顯示原因`、`FeeItemManagementViewStateTests.init_擋下表單的每個原因_對映成既有原因`、`FeeItemRejectionMessageTests.localizedMessage_計算方式被引用_帶入訂單來源名稱`；原因改顯示在表單上 |
| `addResponse_寫入失敗_沿用一次性通知`、`updateResponse_寫入失敗且改名_通知改名失敗`、`updateResponse_寫入失敗且名稱未改變_通知修改失敗` | 接手 | Kotlin `FeeItemFormSavingTest.send_寫入失敗_保留輸入並可再送`、`FeeItemManagementViewStateTests.form_新增與編輯_使用各自的文字`；原因改顯示在表單上，編輯失敗不再區分有沒有改名 |
| `updateResponse_名稱未改變且寫入成功_採用目錄且不送出委派` | 接手 | Kotlin `FeeItemFormTest.send_編輯時名稱不變_以原名稱更新` |
| `updateResponse_表單關閉中收到寫入失敗_暫存通知而不立即呈現` | 行為不再存在 | 寫入成功才關閉表單，表單關閉中不會再收到這次寫入的失敗；離開畫面後才失敗由 Kotlin `FeeItemFormSavingTest.send_關閉後寫入失敗_告知次數加一` 驗證 |
| `destination_取消表單且有暫存通知_等表單關閉`、`formSheetDismissed_暫存了寫入失敗通知_關閉後呈現通知` | 平台測試 | 主檔管理的四個畫面共用同一個呈現元件，何時呈現由 SwiftUI 的表單關閉回呼決定：`LookupManagementUITests.testDiscardChangesButtonTapped_新增表單開著時刪除失敗_表單關閉後才顯示通知`；通知保留到表單關閉由 Kotlin `FeeItemManagementStoreTest.send_表單開著時刪除失敗_通知保留到表單關閉` 驗證 |
| `deleteResponse_寫入失敗_沿用一次性通知` | 接手 | Kotlin `FeeItemManagementStoreTest.send_刪除失敗_清單不變並通知`、`FeeItemManagementViewStateTests.init_三種通知_顯示對應文字` |

### `LookupAddFormFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_名稱型表單_草稿與旗標為預設值` | 接手 | Kotlin `LookupAddFormTest.canSubmit與hasUnsavedChanges_各種輸入_依主檔種類判斷`、`LookupManagementStoreFactoryTests.send_點擊新增_立即開啟表單`、`LookupManagementViewStateTests.resolvedFocus_表單開著與關閉_保留或收起鍵盤` |
| `binding_草稿名稱改為新值_寫入草稿` | 接手 | Kotlin `LookupManagementStoreTest.send_新增名稱含前後空白_寫入修剪後名稱並關閉表單`、`LookupManagementUITests.testSaveButtonTapped_新增商品類別_清單出現新名稱` |
| `binding_切換銀行匯款旗標_寫入旗標`、`binding_付款方式型草稿名稱改為新值_寫入草稿`、`saveButtonTapped_付款方式型_送出修剪名稱與旗標` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_新增付款方式_寫入修剪名稱與分類並關閉表單` |
| `isDirty_名稱型首尾空白_不算變更`、`isDirty_付款方式型只有空白名稱_算變更`、`isDirty_付款方式型只切換無卡旗標_算變更`、`isDirty_付款方式型只切換銀行匯款旗標_算變更` | 接手 | Kotlin `LookupAddFormTest.canSubmit與hasUnsavedChanges_各種輸入_依主檔種類判斷` |
| `canSubmit_名稱型名稱只有空白_不可提交` | 接手 | Kotlin `LookupAddFormTest.canSubmit與hasUnsavedChanges_各種輸入_依主檔種類判斷`、Kotlin `LookupManagementStoreTest.send_新增名稱為空白_不寫入且表單保持開啟` |
| `canSubmit_付款方式型名稱只有空白_不可提交` | 接手 | Kotlin `LookupAddFormTest.canSubmit與hasUnsavedChanges_各種輸入_依主檔種類判斷`、Kotlin `PaymentMethodManagementStoreTest.send_新增名稱為空白_不寫入且表單保持開啟` |
| `saveButtonTapped_名稱型帶旗標_送出無旗標` | 接手 | Kotlin `LookupAddFormTest.addition_名稱有頭尾空白_去掉空白且分類只給付款方式` |
| `cancelButtonTapped_名稱型有草稿_顯示捨棄確認且不關閉`、`discardChangesButtonTapped_確認捨棄_關閉表單` | 接手 | Kotlin `LookupManagementStoreTest.send_取消有輸入的表單_確認後才關閉` |
| `cancelButtonTapped_付款方式型只切換旗標_顯示捨棄確認且不關閉`、`binding_確認框開啟時設為關閉_草稿與旗標保留且表單不關閉` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_取消只切換分類的新增表單_確認後才關閉`、Kotlin `LookupManagementStoreTest.send_取消有輸入的表單_確認後才關閉` |
| `cancelButtonTapped_無未儲存變更_關閉表單` | 接手 | Kotlin `LookupManagementStoreTest.send_取消沒有輸入的表單_直接關閉` |

### `LookupManagementFeatureAlertTimingTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `formSheetDismissed_新增失敗先回覆_關閉後呈現通知`、`addResponse_表單已先關閉_立即呈現新增失敗通知`、`addResponse_通知顯示中收到新通知_保留原通知`、`addResponse_表單關閉中_暫存新增失敗通知`、`formSheetDismissed_新增寫入立即失敗_關閉完成後才呈現通知` | 行為不再存在 | 寫入成功才關閉表單，新增失敗顯示在還開著的表單上，不再是通知；這個畫面只剩刪除失敗一種通知，已有通知時保留原本那一則由 Kotlin `FeeItemManagementStoreTest.send_通知顯示中又失敗_保留原本那一則` 驗證。新的行為由 Kotlin `LookupManagementStoreTest.send_新增寫入失敗_保留輸入並可以再次送出`、Kotlin `LookupManagementStoreTest.close_寫入在關閉後失敗_告知使用者一次`、`LookupManagementUITests.testSaveButtonTapped_新增寫入失敗_表單保留輸入並顯示原因` 驗證 |
| `destination_取消表單且有暫存通知_等表單關閉`、`formSheetDismissed_已開另一個表單_保留暫存通知` | 平台測試 | 表單開著或還在關閉動畫時不呈現通知，由 SwiftUI 的表單關閉回呼決定：`LookupManagementUITests.testDiscardChangesButtonTapped_新增表單開著時刪除失敗_表單關閉後才顯示通知`；通知留在狀態由 Kotlin `LookupManagementStoreTest.send_新增表單開著時刪除失敗_表單不變且通知留到關閉後` 驗證 |
| `deleteResponse_確認框開啟中收到刪除失敗_暫存通知`、`destination_確認框關閉且有暫存_放進通知狀態` | 沒有接手 | 等刪除確認框關閉才呈現通知的條件還在，沒有測試驗證，見「缺口的處理」 |

### 缺口的處理

| 項次 | 行為 | 處理 | 測試或理由 |
| --- | --- | --- | --- |
| 1 | 從開團清單刪除的確認框 | 補測試 | `CampaignsUITests.testConfirmDelete_長按選單刪除先取消再確認_確認後才移除` |
| 2 | 通知的「前往設定」按鈕送出意圖 | 接受 | 按鈕只有一行送出意圖，意圖到開啟設定有測試；測試模式不離開 App，以模擬器操作確認一次 |
| 3 | 費用項目刪除確認框的取消、失敗通知的關閉與說明帶入的名稱 | 補測試 | `LookupPresentationIntentTests.intent_費用項目管理頁的操作_轉成對應的意圖`；說明帶入的名稱由 `LookupManagementUITests.testConfirmDelete_確認刪除費用項目_清單移除該名稱` 在按下刪除前比對 |
| 4 | 讀過之後費用項目讀取失敗時保留清單 | 補測試 | 加進 Kotlin `FeeItemManagementStoreTest.results_費用項目讀取失敗後成功_失敗標示保留到成功` |
| 5 | 已經讀到費用項目時不重讀 | 接受 | 少了條件時結果相同，只多讀一次主檔 |
| 6 | 刪除確認框開著時不呈現前一筆的失敗通知 | 接受 | 要連續刪除兩筆而且前一筆較慢失敗才會遇到 |
| 7 | 沒有原名稱而已有提醒時的判斷 | 補測試 | 加進 Kotlin `CampaignReminderReconcilerTest.reminderAction_提醒意圖與既有內容組合_回傳預期動作` |
| 8 | 刪除開團後狀態裡的提醒移除 | 接受 | 開團已經不在，留著的提醒不會顯示也不會再用到；資料庫的刪除有測試 |

## 第 3 組：主檔管理、付款方式更正與其他分頁

### `LookupManagementFeatureFailuresTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `formSheetDismissed_新增成功且沒有待呈現通知_不呈現通知` | 接手 | Kotlin `LookupManagementStoreTest.send_新增名稱含前後空白_寫入修剪後名稱並關閉表單`。逐步比對整份狀態，新增成功只關閉表單，通知維持沒有 |
| `formSheetDismissed_暫存新增失敗_呈現通知並清除暫存` | 平台測試 | 新增失敗不再是通知，改顯示在還開著的表單上；等表單關閉後才呈現一次通知的行為還在 (目前只有刪除失敗會遇到)。關閉中的判斷改由 SwiftUI 的呈現宿主依 sheet 的實際關閉時點決定，不進共用狀態，由 `LookupManagementUITests.testDiscardChangesButtonTapped_新增表單開著時刪除失敗_表單關閉後才顯示通知` 保護 |
| `destination_新增寫入失敗_保留項目並暫存通知` | 接手 | Kotlin `LookupManagementStoreTest.send_新增寫入失敗_保留輸入並可以再次送出`、`LookupFormProblemTests.saveFailedMessage_各種表單_說明失敗的操作`、`LookupManagementUITests.testSaveButtonTapped_新增寫入失敗_表單保留輸入並顯示原因`、`LookupManagementUITests.testDiscardChangesButtonTapped_新增寫入失敗後捨棄_清單不出現新名稱`。失敗改在表單上說明，不再暫存成通知 |
| `destination_重新命名寫入失敗_保留項目並暫存通知` | 接手 | Kotlin `LookupManagementStoreTest.send_改名寫入失敗_表單保持開啟並保留輸入`、`LookupFormProblemTests.saveFailedMessage_各種表單_說明失敗的操作`。失敗改在表單上說明，不再暫存成通知 |
| `notice_關閉失敗通知_清除通知且保留項目` | 接手 | Kotlin `LookupManagementStoreTest.send_刪除寫入失敗_顯示通知且保留項目`、`LookupManagementUITests.testTapAlertButton_刪除失敗提示按知道了_保留項目且筆數不變` |
| `destination_刪除寫入失敗_保留項目並呈現通知` | 接手 | Kotlin `LookupManagementStoreTest.send_刪除寫入失敗_顯示通知且保留項目`、`LookupManagementViewStateTests.init_刪除失敗_通知顯示對應文字`、`LookupManagementUITests.testConfirmDelete_刪除寫入失敗_顯示操作失敗提示` |
| `deleteButtonTapped_沒有開啟通知_呈現指定項目的確認框` | 接手 | Kotlin `LookupManagementStoreTest.send_確認刪除項目_寫入一次`、`LookupManagementUITests.testDeleteButtonTapped_刪除失敗提示關閉後再刪除_重新呈現確認框` |
| `task_指定查詢種類載入失敗_保留舊項目` | 接手 | Kotlin `LookupManagementStoreTest.results_讀過之後讀取失敗_保留項目並標示失敗`、Kotlin `LookupManagementStoreTest.results_第一次讀取失敗_顯示載入失敗直到之後讀到` |
| `task_其他種類讀取失敗_自己的種類照常載入` | 接手 | Kotlin `LookupManagementStoreTest.results_其他種類讀取失敗_自己的種類照常載入` |

### `LookupManagementFeatureFormsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `destination_新增名稱為空白_表單保持開啟` | 接手 | Kotlin `LookupManagementStoreTest.send_新增名稱為空白_不寫入且表單保持開啟` |
| `destination_改名為空白或原名稱_表單保持開啟` | 接手 | Kotlin `LookupManagementStoreTest.send_改名為空白或原名稱_不寫入且表單保持開啟` |
| `renameButtonTapped_點擊改名_呈現改名表單` | 接手 | Kotlin `LookupManagementStoreTest.send_點擊改名_開啟帶原名稱的表單` |
| `destination_重新命名項目_寫入改名並更新目錄與清單後通知上層` | 接手 | 寫入：Kotlin `LookupManagementStoreTest.send_改名成功_寫入改名並關閉表單`。清單與訂單：`LookupManagementStoreBridgeTests.send_對帳狀態改名_訂單一起改寫`、`LookupManagementUITests.testSaveButtonTapped_商品類別改名_管理清單只顯示新名稱`。通知上層的委派不再存在，訂單與選項改在帳本變更後重新讀取：`RootFeatureLookupSyncTests.launch_類別改名後變更通知到達_訂單與選項都只剩新名稱`、`OrderEditRenamedCategoryUITests.testCategoryPickerTapped_商品類別改名後_新訂單選擇器只顯示新名稱` |

### `LookupManagementFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `task_指定查詢種類_載入對應項目` | 接手 | Kotlin `LookupManagementStoreTest.results_讀到主檔_列出自己這一種的名稱`、Kotlin `LookupManagementStoreTest.results_第一次讀取失敗_顯示載入失敗直到之後讀到`、`LookupManagementStoreFactoryTests.make_兩種主檔_各自列出自己的項目`。管理頁不再寫共用目錄，「其他種類維持原樣」的對象不存在 |
| `addButtonTapped_點擊新增_呈現對應表單` | 接手 | Kotlin `LookupManagementStoreTest.send_點擊新增_開啟名稱型表單`、`LookupManagementViewStateTests.init_新增表單_欄位逐一對映` |
| `destination_新增名稱含前後空白_寫入修剪後名稱` | 接手 | Kotlin `LookupManagementStoreTest.send_新增名稱含前後空白_寫入修剪後名稱並關閉表單`、`LookupManagementStoreBridgeTests.send_新增類別_寫入後關閉表單` |
| `deleteButtonTapped_點擊刪除_呈現刪除確認` | 接手 | Kotlin `LookupManagementStoreTest.send_確認刪除項目_寫入一次`、Kotlin `LookupManagementStoreTest.send_取消刪除_不寫入`、`LookupManagementUITests.testTapAlertButton_刪除確認按取消_項目保留且筆數不變` |
| `destination_確認刪除項目_寫入並移除項目` | 接手 | Kotlin `LookupManagementStoreTest.send_確認刪除項目_寫入一次`、`LookupManagementStoreBridgeTests.send_確認刪除_清單移除項目`、`LookupManagementUITests.testConfirmDelete_確認刪除商品類別_清單移除該名稱` |

### `LookupRenameFormFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_建立改名表單_草稿等於原名稱` | 接手 | Kotlin `LookupManagementStoreTest.send_點擊改名_開啟帶原名稱的表單` |
| `binding_草稿名稱改為新值_寫入草稿`、`canSubmit_輸入新名稱_可提交`、`saveButtonTapped_新名稱前後有空白_送出修剪後的結果` | 接手 | Kotlin `LookupManagementStoreTest.send_改名成功_寫入改名並關閉表單` |
| `isDirty_首尾空白與原名稱相同_不算變更`、`canSubmit_名稱只有空白_不可提交`、`canSubmit_名稱與原名稱相同_不可提交`、`saveButtonTapped_名稱與原名稱相同_不送出`、`cancelButtonTapped_無未儲存變更_關閉表單` | 接手 | Kotlin `LookupManagementStoreTest.send_改名為空白或原名稱_不寫入且表單保持開啟`，最後一步在只差空白時取消，表單直接關閉 |
| `isDirty_輸入不同名稱_算變更`、`binding_顯示捨棄確認_寫入確認狀態`、`cancelButtonTapped_有未儲存變更_顯示捨棄確認且不關閉`、`discardChangesButtonTapped_確認捨棄_關閉表單`、`binding_確認框開啟時設為關閉_草稿保留且表單不關閉` | 接手 | Kotlin `LookupManagementStoreTest.send_取消有輸入的表單_確認後才關閉`、`LookupManagementUITests.testTapAlertButton_捨棄確認選繼續編輯_保留草稿且單層sheet`、`LookupManagementUITests.testDiscardChangesButtonTapped_確認捨棄_關閉表單不新增項目`。UI 測試走新增表單，兩種表單共用同一個名稱編輯元件 |
| `binding_名稱欄位取得焦點_寫入聚焦狀態` | 平台測試 | 焦點留在 Swift 宿主，不進共用狀態：`LookupManagementViewStateTests.resolvedFocus_表單開著與關閉_保留或收起鍵盤`、`LookupManagementInputFocusUITests.testTapLeftToFocus_既有主檔名稱接續輸入_新增文字接在尾端` |

### `OrderSourceEditFormFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_編輯訂單來源_草稿等於開啟時的值` | 接手 | Kotlin `OrderSourceEditFormTest.editingOrderSourceForm_開啟時_內容與選項符合設定`、`OrderSourceManagementStoreBridgeTests.send_編輯既有訂單來源_表單逐欄帶入設定` |
| `orderSourceFeeOptions_已有自身與組合費用_排除已使用的項目`、`addOrderSourceFeeButtonTapped_還有可選的費用項目_加入排序最前的項目` | 接手 | Kotlin `OrderSourceEditFormTest.fees_加入刪除與改選_帶入預設值`、Kotlin `OrderSourceEditFormTest.editingOrderSourceForm_開啟時_內容與選項符合設定`。自身已有 Alpha、付款方式已有 Beta，加入的是 Delta 並帶預設值 |
| `orderSourceFeeOptions_編輯中的那一列_仍包含它本身的費用項目`、`paymentFeeOptions_編輯中的那一列_仍包含它本身的費用項目` | 接手 | Kotlin `OrderSourceEditFormTest.editingOrderSourceForm_開啟時_內容與選項符合設定` |
| `orderSourceFeeOptions_沒有任何設定_列出目錄內全部費用項目並依名稱排序` | 接手 | Kotlin `OrderSourceEditFormTest.feeOptions_沒有任何設定_列出全部並排序` |
| `paymentFeeOptions_已有自身與同組合費用_排除已使用的項目`、`addPaymentFeeButtonTapped_還有可選的費用項目_在付款方式底下加入排序最前的項目` | 接手 | Kotlin `OrderSourceEditFormTest.paymentFees_加入刪除改選與輸入_只改指定的付款方式`、Kotlin `OrderSourceEditFormTest.editingOrderSourceForm_開啟時_內容與選項符合設定` |
| `paymentFeeOptions_其他付款方式已有的費用項目_仍可選` | 接手 | Kotlin `OrderSourceEditFormTest.paymentFeeOptions_其他付款方式已有_仍可選` |
| `paymentMethodOptions_已有接受的付款方式_排除已接受的項目`、`addAcceptedPaymentMethodButtonTapped_還有可選的付款方式_加入排序最前的付款方式`、`removeAcceptedPaymentMethodButtonTapped_指定付款方式_移除該方式與費用`、`acceptedPaymentMethodSelected_改選付款方式_保留原本底下的費用` | 接手 | Kotlin `OrderSourceEditFormTest.paymentMethods_加入移除與改選_保留費用`；剛加入的付款方式底下沒有費用由 Kotlin `OrderSourceEditStoreTest.send_配置自身費用與付款方式_寫入整筆設定` 一併驗證 |
| `removeOrderSourceFeeButtonTapped_指定自身費用_只保留其餘費用`、`orderSourceFeeItemSelected_改選費用項目_換成新項目的預設值` | 接手 | Kotlin `OrderSourceEditFormTest.fees_加入刪除與改選_帶入預設值` |
| `removePaymentFeeButtonTapped_指定付款方式底下的費用_移除費用並保留付款方式`、`paymentFeeItemSelected_改選付款方式底下的費用項目_換成新項目的預設值`、`paymentFeeValueChanged_輸入百分比_草稿保留百分比數值` | 接手 | Kotlin `OrderSourceEditFormTest.paymentFees_加入刪除改選與輸入_只改指定的付款方式` |
| `init_固定金額費用_草稿與送出的數值都是原值` | 接手 | Kotlin `OrderSourceEditFormTest.editingOrderSourceForm_固定金額費用_顯示與保存原值` |
| `saveButtonTapped_配置自身費用與接受的付款方式_送出整筆設定`、`saveButtonTapped_自身費用的百分比草稿_送出時存為小數` | 接手 | Kotlin `OrderSourceEditStoreTest.send_配置自身費用與付款方式_寫入整筆設定`、`OrderSourceManagementStoreBridgeTests.send_設定費用與付款方式_寫入後關閉表單` |
| `saveButtonTapped_同一費用項目在不同付款方式各自保存數值_送出各自的數值` | 接手 | Kotlin `OrderSourceEditFormTest.submission_同一費用項目在不同付款方式_各自保存數值`、`OrderSourceManagementStoreBridgeTests.send_編輯既有訂單來源_表單逐欄帶入設定` |
| `candidate_既有費率超過兩位小數_沒有改動時維持原值` | 接手 | Kotlin `OrderSourceEditFormTest.candidate_既有費率超過兩位小數_沒改動時維持原值`、Kotlin `OrderSourceEditFormTest.candidate_比例超過兩位小數_捨入到百分比兩位` |
| `acceptedPaymentMethodSelected_底下的費率超過兩位小數_維持原值` | 接手 | Kotlin `OrderSourceEditFormTest.candidate_改選付款方式_底下的費率維持原值` |
| `saveButtonTapped_名稱只有空白_留在表單並顯示名稱錯誤` | 接手 | Kotlin `OrderSourceEditFormTest.submission_名稱只有空白_顯示名稱錯誤` |
| `saveButtonTapped_自身費用與付款方式用到同一費用項目_留在表單顯示設定錯誤` | 接手 | Kotlin `OrderSourceEditFormTest.submission_自身與付款方式用到同一費用項目_顯示設定錯誤` |
| `binding_修改有送出錯誤的欄位_清除上次的錯誤`、`removeOrderSourceFeeButtonTapped_有上次的送出錯誤_移除費用並清除錯誤` | 接手 | Kotlin `OrderSourceEditStoreTest.send_預檢擋下後修改欄位_清掉原因`。每個修改欄位的意圖都走同一個改草稿的函式 |
| `saveButtonTapped_改名不撞名_直接送出不呈現合併確認` | 接手 | Kotlin `OrderSourceEditStoreTest.send_改名不撞名_設定不變直接寫入` |
| `destination_選擇合併_送出合併的撞名處理`、`destination_選擇取消_留在表單且不送出` | 接手 | Kotlin `OrderSourceEditStoreTest.send_改名撞名_取消不寫入確認後合併`、`OrderSourceManagementStoreBridgeTests.send_改成既有名稱_詢問後合併` |
| `saveButtonTapped_改名撞名_呈現單一合併確認框` | 接手 | 要不要詢問：Kotlin `OrderSourceEditFormTest.submission_改名_撞名時詢問合併`、Kotlin `OrderSourceEditStoreTest.send_改名撞名_取消不寫入確認後合併`。確認框的說明與兩個按鈕：`OrderSourceEditUITests.testSaveButtonTapped_訂單來源改名撞名_確認後才合併`，取消後表單與輸入都留著，再儲存仍會詢問，選合併後清單只剩合併後的名稱 |
| `cancelButtonTapped_有未儲存的變更_呈現捨棄確認` | 接手 | 要不要詢問：Kotlin `OrderSourceEditStoreTest.send_取消編輯表單_有變更時先確認`。確認框的兩個按鈕：`OrderSourceEditUITests.testCancelButtonTapped_訂單來源有未儲存變更_確認後才捨棄`，繼續編輯時輸入還在，捨棄後表單關閉而且名稱沒有改變 |
| `cancelButtonTapped_沒有未儲存的變更_關閉表單`、`destination_確認捨棄變更_關閉表單` | 接手 | Kotlin `OrderSourceEditStoreTest.send_取消編輯表單_有變更時先確認` |

### `OrderSourceManagementFeatureAlertTimingTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `formSheetDismissed_新增失敗先回覆_關閉後呈現通知` | 平台測試 | 新增失敗不再是通知，改顯示在還開著的表單上；等表單關閉後才呈現一次通知的行為還在 (目前只有刪除失敗會遇到)。關閉中的判斷改由 SwiftUI 的呈現宿主依 sheet 的實際關閉時點決定，不進共用狀態，由 `LookupManagementUITests.testDiscardChangesButtonTapped_新增表單開著時刪除失敗_表單關閉後才顯示通知` 保護 |
| `addResponse_表單關閉中_暫存新增失敗通知`、`addResponse_表單已先關閉_立即呈現新增失敗通知` | 行為不再存在 | 存檔途中不能關閉表單，新增失敗一定在表單還開著時收到並顯示在表單上 (Kotlin `OrderSourceManagementStoreTest.send_新增途中再操作_只寫入一次`、Kotlin `OrderSourceManagementStoreTest.send_新增寫入失敗_保留輸入並可再送`)，沒有「關閉中」與「已先關閉」的時點。離開頁面後才失敗的寫入改由根層告知：Kotlin `OrderSourceEditStoreTest.send_關閉後寫入失敗_告知次數加一`、`RootFeatureLateWriteFailureTests.lateWriteFailures_共用Store的畫面呈現中_關閉後顯示通知` |
| `destination_取消表單且有暫存通知_等表單關閉` | 沒有接手 (部分) | 何時呈現由四個管理頁共用的宿主決定，由 `LookupManagementUITests.testDiscardChangesButtonTapped_新增表單開著時刪除失敗_表單關閉後才顯示通知` 保護；表單開著時通知不被蓋掉由 Kotlin `OrderSourceManagementStoreTest.send_已有通知時又失敗_保留原本那一則` 保護。取消表單後通知還留在訂單來源頁的狀態裡沒有測試，見「缺口的處理」第 2 項 |
| `deleteResponse_確認框開啟中收到刪除失敗_暫存通知`、`destination_確認框關閉且有暫存_放進通知狀態` | 沒有接手 | 通知在確認框開著時不呈現、關閉後才呈現的行為還在，移到主檔管理共用的呈現宿主，沒有測試，見「缺口的處理」第 4 項 |

### `OrderSourceManagementFeatureFailuresTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `formSheetDismissed_新增成功且沒有待呈現通知_不呈現通知` | 接手 | Kotlin `OrderSourceManagementStoreTest.send_新增名稱含前後空白_寫入修剪後名稱`。逐步比對整份狀態，新增成功只關閉表單，通知維持沒有 |
| `formSheetDismissed_暫存新增失敗_呈現通知並清除暫存` | 平台測試 | 新增失敗不再是通知，改顯示在還開著的表單上；等表單關閉後才呈現一次通知的行為還在 (目前只有刪除失敗會遇到)。關閉中的判斷改由 SwiftUI 的呈現宿主依 sheet 的實際關閉時點決定，不進共用狀態，由 `LookupManagementUITests.testDiscardChangesButtonTapped_新增表單開著時刪除失敗_表單關閉後才顯示通知` 保護 |
| `destination_新增寫入失敗_保留項目並暫存通知` | 接手 | Kotlin `OrderSourceManagementStoreTest.send_新增寫入失敗_保留輸入並可再送`、`LookupFormProblemTests.saveFailedMessage_各種表單_說明失敗的操作`。失敗改在表單上說明 |
| `notice_關閉失敗通知_清除通知且保留項目` | 沒有接手 (部分) | 收到關閉意圖後清掉通知由 Kotlin `OrderSourceManagementStoreTest.send_刪除失敗_清單不變並通知` 保護；訂單來源頁按「知道了」送出哪個意圖沒有測試，見「缺口的處理」第 1 項 |
| `destination_刪除寫入失敗_保留項目並呈現通知` | 接手 | Kotlin `OrderSourceManagementStoreTest.send_刪除失敗_清單不變並通知`、`OrderSourceManagementViewStateTests.init_三種通知_顯示對應文字` |
| `deleteButtonTapped_沒有開啟通知_呈現指定項目的確認框` | 接手 | Kotlin `OrderSourceManagementStoreTest.send_刪除確認_取消不寫入確認後寫入一次`、`OrderSourceManagementViewStateTests.init_有新增表單與刪除確認_欄位逐一對映` |
| `task_指定查詢種類載入失敗_保留舊項目` | 接手 | Kotlin `OrderSourceManagementStoreTest.results_有清單後訂單來源讀取失敗_保留清單`、Kotlin `OrderSourceManagementStoreTest.results_訂單來源讀取失敗後成功_失敗標示保留到成功` |
| `task_其他種類讀取失敗_自己的種類照常載入` | 接手 | Kotlin `OrderSourceManagementStoreTest.results_其他種類失敗與整個查詢失敗_清單保留` |

### `OrderSourceManagementFeatureFormsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `destination_新增名稱為空白_表單保持開啟` | 接手 | Kotlin `OrderSourceManagementStoreTest.send_新增名稱為空白_表單保持開啟` |

### `OrderSourceManagementFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `task_指定查詢種類_載入對應項目` | 接手 | Kotlin `OrderSourceManagementStoreTest.send_開始讀取_清單依主檔順序`、Kotlin `OrderSourceManagementStoreTest.results_訂單來源讀取失敗後成功_失敗標示保留到成功`。管理頁不再寫共用目錄，「其他種類維持原樣」的對象不存在 |
| `addButtonTapped_點擊新增_呈現對應表單`、`destination_新增名稱含前後空白_寫入修剪後名稱` | 接手 | Kotlin `OrderSourceManagementStoreTest.send_新增名稱含前後空白_寫入修剪後名稱`、`OrderSourceManagementStoreBridgeTests.makeOrderSourceManagementStore_新增訂單來源_寫入後關閉表單` |
| `deleteButtonTapped_點擊刪除_呈現刪除確認` | 沒有接手 (部分) | 要刪除的名稱、取消與確認的結果由 Kotlin `OrderSourceManagementStoreTest.send_刪除確認_取消不寫入確認後寫入一次` 保護，確認框的「刪除」由 `LookupManagementUITests.testConfirmDelete_確認刪除訂單來源_清單移除該名稱` 保護；訂單來源頁按「取消」送出哪個意圖沒有測試，見「缺口的處理」第 1 項 |
| `destination_確認刪除項目_寫入並移除項目` | 接手 | Kotlin `OrderSourceManagementStoreTest.send_刪除確認_取消不寫入確認後寫入一次`、`LookupManagementUITests.testConfirmDelete_確認刪除訂單來源_清單移除該名稱` |
| `editButtonTapped_點擊編輯_呈現編輯表單草稿為既有設定` | 接手 | Kotlin `OrderSourceEditFormTest.editingOrderSourceForm_開啟時_內容與選項符合設定`、`OrderSourceManagementStoreBridgeTests.send_編輯既有訂單來源_表單逐欄帶入設定`、`OrderSourceEditUITests.testEditButtonTapped_編輯有設定的訂單來源_表單帶出既有費用與付款方式` |
| `destination_編輯表單送出成功_整份採用服務回傳的目錄` | 接手 | Kotlin `OrderSourceEditStoreTest.send_配置自身費用與付款方式_寫入整筆設定`、`OrderSourceManagementStoreBridgeTests.send_設定費用與付款方式_寫入後關閉表單`。目錄不再採用寫入的回傳值，改在帳本變更後重新讀取：`RootFeatureLookupSyncTests.launch_帳本變更通知到達_重新讀取目錄並更新訂單編輯選項` |
| `destination_編輯表單改名成功_送出改名委派` | 接手 | Kotlin `OrderSourceEditStoreTest.send_改名不撞名_設定不變直接寫入`、Kotlin `LookupRepositoryTest.updateOrderSource_名稱是另一種寫法_視為同一個訂單來源`。委派不再存在，訂單在同一個交易改寫，畫面在帳本變更後重新讀取 |
| `destination_編輯表單合併成功_採用目錄並送出改名委派` | 接手 | Kotlin `OrderSourceEditStoreTest.send_改名撞名_取消不寫入確認後合併`、`OrderSourceManagementStoreBridgeTests.send_改成既有名稱_詢問後合併`、Kotlin `LookupLedgerTest.updateOrderSource_改名與撞名_依處理方式寫入並改寫訂單`。委派不再存在 |
| `updateResponse_服務拒絕且表單關閉中_暫存原因且設定不變` | 接手 | Kotlin `OrderSourceEditStoreTest.send_寫入時被拒絕_表單顯示原因`、`OrderSourceManagementViewStateTests.init_擋下表單的每個原因_對映成既有原因`。原因改在表單上說明 |
| `updateResponse_寫入失敗且表單關閉中_暫存通知且設定不變`、`formSheetDismissed_暫存寫入失敗_呈現失敗通知且設定不變` | 接手 | Kotlin `OrderSourceEditStoreTest.send_寫入失敗_保留輸入並可再送`、`LookupFormProblemTests.saveFailedMessage_各種表單_說明失敗的操作`。失敗改在表單上說明 |
| `formSheetDismissed_暫存設定拒絕原因_呈現原因通知且設定不變` | 沒有接手 (部分) | 原因留在表單由 Kotlin `OrderSourceEditStoreTest.send_寫入時被拒絕_表單顯示原因`、`OrderSourceManagementViewStateTests.init_擋下表單的每個原因_對映成既有原因` 保護；原因對應的文字與帶入的費用項目名稱沒有測試，見「缺口的處理」第 3 項 |

### `PaymentMethodCorrectionFeatureConfirmationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `requested_兩種旗標各自變更_要求使用者確認` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_分類改變且有訂單_確認後才寫入` |
| `confirmed_有待確認請求_寫入並通知父層` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_分類改變且有訂單_確認後才寫入`、`PaymentMethodManagementStoreBridgeTests.send_改變使用中的分類_確認後寫入付款方式與訂單`。通知父層的委派不再存在，訂單改在帳本變更後重新讀取：`SharedWriteThenTCAEditTests.saveRequested_重新載入之後存檔_保留改寫後的值` |
| `cancelled_取消待處理更正_清除請求且不寫入` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_取消回溯更正_保留表單與輸入並可以再次送出`、`PaymentMethodManagementStoreBridgeTests.send_取消更正_保留輸入且資料不變` |
| `requested_交錯更正請求_零筆結果只寫入相符請求且未確認請求不寫入` | 行為不再存在 | 查詢筆數與等待確認時表單留著而且不能再送出，同時只會有一個更正請求：Kotlin `PaymentMethodManagementStoreTest.send_編輯存檔途中_不能修改關閉或再次送出`、Kotlin `PaymentMethodManagementStoreTest.send_確認框開啟時_不能修改關閉或再次送出` |

### `PaymentMethodCorrectionFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `requested_旗標未變更_不查詢筆數直接寫入` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_只改名稱_不查筆數直接寫入` |
| `requested_筆數為零_不需確認直接寫入` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_分類改變但沒有訂單_直接寫入` |
| `requested_目錄缺項且旗標未變_不查詢筆數直接寫入` | 行為不再存在 | 項目不在主檔時不再寫入：開啟前已刪除改顯示通知，開啟後才刪除改回報衝突，由 Kotlin `PaymentMethodManagementStoreTest.send_要編輯的項目已不在_顯示通知`、Kotlin `PaymentMethodManagementStoreTest.send_編輯時項目已刪除_保留輸入且只能關閉` 保護 |
| `requested_寫入成功_整份採用回傳的目錄` | 接手 | `RootFeatureLookupSyncTests.launch_帳本變更通知到達_重新讀取目錄並更新訂單編輯選項`、`SharedWriteThenTCAEditTests.saveRequested_重新載入之後存檔_保留改寫後的值`。目錄不再採用寫入的回傳值，改在帳本變更後重新讀取 |
| `requested_查詢筆數失敗_通知失敗且不寫入` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_查詢筆數失敗_保留輸入且不寫入` |
| `confirmed_付款方式更正寫入失敗_通知失敗` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_確認後寫入失敗_保留輸入並可以再次送出` |

### `PaymentMethodEditFormFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_沿用原名稱與旗標_草稿等於開啟時的值` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_點擊編輯_以目前主檔開啟表單` |
| `binding_草稿名稱改為新值_寫入草稿`、`saveButtonTapped_名稱含前後空白_送出修剪名稱與草稿旗標` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_只改名稱_不查筆數直接寫入`、Kotlin `PaymentMethodManagementStoreTest.send_分類改變且有訂單_確認後才寫入` |
| `binding_切換無卡旗標_寫入旗標`、`isDirty_只切換無卡旗標_算變更`、`isDirty_只切換銀行匯款旗標_算變更`、`isDirty_名稱首尾多空白_仍算變更`、`cancelButtonTapped_有未儲存變更_顯示捨棄確認且不關閉`、`discardChangesButtonTapped_確認捨棄_關閉表單` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_取消有變更的編輯表單_確認後才關閉` |
| `isDirty_未修改_不算變更`、`cancelButtonTapped_無未儲存變更_關閉表單` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_取消沒有變更的編輯表單_直接關閉` |
| `canSubmit_名稱只有空白_不可提交` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_編輯名稱為空白_不寫入` |
| `binding_確認框開啟時設為關閉_草稿與旗標保留且表單不關閉` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_取消有變更的編輯表單_確認後才關閉`，名稱與兩種分類各驗證一次繼續編輯後輸入還在 |

### `PaymentMethodManagementFeatureAlertTimingTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `formSheetDismissed_同時有回溯確認與暫存通知_優先呈現確認` | 行為不再存在 | 更正確認改在還開著的表單上呈現，新增失敗也改顯示在表單上，不會有兩個提示一起等表單關閉 |
| `destination_取消表單且有暫存通知_等表單關閉` | 沒有接手 (部分) | 何時呈現由四個管理頁共用的宿主決定，由 `LookupManagementUITests.testDiscardChangesButtonTapped_新增表單開著時刪除失敗_表單關閉後才顯示通知` 保護；表單開著時收到的通知留在狀態裡由 Kotlin `PaymentMethodManagementStoreTest.send_表單開著時刪除失敗_表單與通知並存` 保護。取消表單後通知還留著沒有測試，見「缺口的處理」第 2 項 |
| `addResponse_表單關閉中_暫存新增失敗通知`、`addResponse_表單已先關閉_立即呈現新增失敗通知` | 行為不再存在 | 存檔途中不能關閉表單，新增失敗顯示在表單上 (Kotlin `PaymentMethodManagementStoreTest.send_新增寫入失敗_保留輸入`)。離開頁面後才失敗的寫入改由根層告知：Kotlin `PaymentMethodManagementStoreTest.close_寫入在關閉後失敗_告知使用者一次`、`RootFeatureLateWriteFailureTests.lateWriteFailures_共用Store的畫面呈現中_關閉後顯示通知` |

### `PaymentMethodManagementFeatureCorrectionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `correction_付款方式更正成功_保留初始載入失敗狀態` | 行為不再存在 | 更正成功不再轉送委派，載入失敗的標示只由查詢結果改變，更正不會碰到它 |
| `destination_編輯付款方式且影響訂單_暫存更正確認` | 接手 | 筆數與等待確認：Kotlin `PaymentMethodManagementStoreTest.send_分類改變且有訂單_確認後才寫入`。確認框的文字與兩個按鈕：`OrderDetailUITests.testLaunch_清除無卡旗標後重啟_獲利持久化為五百二十三元`，先取消並確認表單與改動還在，再確認更正 |
| `destination_確認更正付款方式_一起寫入並更新主檔` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_分類改變且有訂單_確認後才寫入`、`PaymentMethodManagementStoreBridgeTests.send_改變使用中的分類_確認後寫入付款方式與訂單`、`SharedWriteThenTCAEditTests.saveRequested_重新載入之後存檔_保留改寫後的值` |
| `correction_取得相關訂單失敗_暫存通知並保留主檔` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_查詢筆數失敗_保留輸入且不寫入`、`LookupFormProblemTests.saveFailedMessage_各種表單_說明失敗的操作`。失敗改在表單上說明 |
| `correction_更正寫入失敗_顯示通知並保留主檔` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_確認後寫入失敗_保留輸入並可以再次送出`、`LookupFormProblemTests.saveFailedMessage_各種表單_說明失敗的操作`。失敗改在表單上說明 |

### `PaymentMethodManagementFeatureFailuresTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `task_指定查詢種類載入失敗_保留舊項目` | 接手 | Kotlin `PaymentMethodManagementStoreTest.results_讀過之後讀取失敗_保留項目並標示失敗`、Kotlin `PaymentMethodManagementStoreTest.results_第一次讀取失敗_顯示載入失敗直到之後讀到` |
| `task_其他種類讀取失敗_自己的種類照常載入` | 接手 | Kotlin `PaymentMethodManagementStoreTest.results_其他種類讀取失敗_自己的種類照常載入` |
| `destination_刪除寫入失敗_保留項目並呈現通知` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_刪除寫入失敗_顯示通知且保留原通知`、`PaymentMethodManagementViewStateTests.init_三種通知_顯示對應文字` |

### `PaymentMethodManagementFeatureFormsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `destination_付款方式名稱空白_表單保持開啟` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_編輯名稱為空白_不寫入` |
| `editButtonTapped_多筆付款方式同名_使用第一筆旗標` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_編輯同名的付款方式_使用第一筆` |
| `classification_重複名稱或查無名稱_取第一筆同名旗標或無旗標` | 接手 | `PaymentMethodManagementViewStateTests.classification_同名或找不到_取第一筆或沒有分類`、Kotlin `PaymentMethodManagementStoreTest.results_付款方式同名_都顯示第一筆的分類` |

### `PaymentMethodManagementFeatureStoredOrdersTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `destination_訂單未載入時取消無卡旗標_確認兩筆後重算並更新主檔` | 接手 | Kotlin `LookupLedgerTest.countOrders與applyPaymentMethodEdit_訂單使用這個付款方式_回傳依編號排序的改寫訂單`、`PaymentMethodManagementStoreBridgeTests.send_改變使用中的分類_確認後寫入付款方式與訂單`、`OrderDetailUITests.testLaunch_清除無卡旗標後重啟_獲利持久化為五百二十三元`。筆數與重算都取自資料庫，兩筆訂單的無卡折抵與補款歸零 |

### `PaymentMethodManagementFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `task_指定查詢種類_載入對應項目` | 接手 | Kotlin `PaymentMethodManagementStoreTest.results_讀到主檔_列出付款方式與分類`、Kotlin `PaymentMethodManagementStoreTest.results_第一次讀取失敗_顯示載入失敗直到之後讀到`。管理頁不再寫共用目錄，「其他種類維持原樣」的對象不存在 |
| `addButtonTapped_點擊新增_呈現對應表單`、`destination_新增名稱含前後空白_寫入修剪後名稱` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_新增付款方式_寫入修剪名稱與分類並關閉表單`、`PaymentMethodManagementStoreBridgeTests.send_新增付款方式_寫入後關閉表單` |
| `deleteButtonTapped_點擊刪除_呈現刪除確認` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_確認刪除_寫入一次`、Kotlin `PaymentMethodManagementStoreTest.send_取消刪除_不寫入`、`LookupManagementUITests.testConfirmDelete_刪除付款方式先取消再確認_確認後才移除` |
| `destination_確認刪除項目_寫入並移除項目` | 接手 | Kotlin `PaymentMethodManagementStoreTest.send_確認刪除_寫入一次`、Kotlin `LookupLedgerTest.removeItem_四種主檔_目錄不再有這些名稱`、`LookupManagementUITests.testConfirmDelete_刪除付款方式先取消再確認_確認後才移除` |
| `destination_確認刪除項目_採用回傳目錄中已移除的接受清單` | 接手 | Kotlin `LookupRepositoryTest.removeItem_保存的是另一種寫法_刪除主檔與訂單來源的引用`、`RootFeatureLookupSyncTests.launch_帳本變更通知到達_重新讀取目錄並更新訂單編輯選項`。目錄改在帳本變更後重新讀取 |

### `MoreFeatureFeeItemRelayTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `entrySelected_選取費用項目入口_推入費用項目管理` | 接手 | `MoreFeatureTests.toolSelected_訂單來源換到費用項目再返回_各建立與關閉一次`、`MoreFeatureEntrySelectionTests.currentEntry_路徑推入費用項目頁_回傳費用項目入口` |
| `path_費用項目管理改寫訂單_轉送為費用項目改寫委派` | 行為不再存在 | 管理頁沒有輸出，費用項目與訂單在同一個交易改寫 (Kotlin `LookupLedgerTest.費用項目_新增改名與刪除_回傳目錄與跟著改名的訂單`)，訂單清單改在帳本變更後重新讀取 |

### `MoreFeatureRelaysTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `path_主檔改名_帶種類轉送委派`、`path_訂單來源改名_帶種類轉送委派`、`path_付款方式更正完成_轉送委派` | 行為不再存在 | 管理頁沒有輸出，更多頁不再轉送改名與更正。訂單與選項改在帳本變更後重新讀取，由 `SharedWriteThenTCAEditTests.saveRequested_重新載入之後存檔_保留改寫後的值`、`RootFeatureLookupSyncTests.launch_類別改名後變更通知到達_訂單與選項都只剩新名稱` 保護；沒有輸出由 `LookupManagementStoreBridgeTests.close_關閉後_沒有輸出而且送出意圖沒有作用`、`OrderSourceManagementStoreBridgeTests.close_關閉後_沒有輸出而且送出意圖沒有作用`、`PaymentMethodManagementStoreBridgeTests.close_關閉後_沒有輸出而且送出意圖沒有作用` 保護 |

### `MoreFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `entrySelected_推入訂單來源頁_建立對應種類` | 接手 | `MoreFeatureTests.toolSelected_訂單來源換到費用項目再返回_各建立與關閉一次` |
| `entrySelected_推入商品類別頁_建立對應種類`、`entrySelected_推入付款方式頁_建立對應種類`、`entrySelected_推入對帳狀態頁_建立對應種類` | 接手 | `MoreFeatureTests.toolSelected_類別換到對帳狀態與付款方式再返回_各建立與關閉一次` |

### `MoreFeatureToolLoadCancellationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `entrySelected_訂單來源頁讀取中返回入口_取消讀取且不接收主檔回應`、`entrySelected_訂單來源頁讀取中改選匯率_取消舊讀取且不接收主檔回應` | 接手 | 離開頁面時關閉 Store：`MoreFeatureTests.toolSelected_訂單來源換到費用項目再返回_各建立與關閉一次`、`MoreFeatureTests.toolSelected_類別換到對帳狀態與付款方式再返回_各建立與關閉一次`。關閉時取消讀取而且沒有新的值：Kotlin `StoreTest.close_副作用讀取中_取消而且沒有新的值` |

### `OrderWritesFeatureCascadeTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `cascadeRequested_四種主檔改名_只更新指定種類` | 接手 | Kotlin `LookupKindTest.renamingReference_名稱的兩種寫法_只改該種主檔的欄位`、`SharedLookupAdapterTests.renameItem_使用中的主檔_訂單一起改寫`。同一筆訂單的其他類別不變由 `order-mutation` 對照檔的 `rename category` 案例保護。記憶體清單不再自行改寫 |

### `OrderWritesFeatureRequestsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `storedOrdersApplyRequested_主檔交易回傳的訂單_只覆寫現存訂單且不落盤` | 行為不再存在 | 主檔寫入後不再把改寫的訂單交給訂單清單逐筆替換，這個動作已移除，改在帳本變更後整份重新讀取，清單等於資料庫目前的訂單：`SharedWriteThenTCAEditTests.saveRequested_重新載入之後存檔_保留改寫後的值`、`OrdersLoadFeatureRequestsTests.refreshRequested_重新讀取途中又收到變更_只套用第二次結果` |
| `receiptToggleRequested_不存在或收款未變_保留訂單且不寫入` | 接手 | `OrderWritesFeatureReceiptTests.receiptToggleRequested_訂單已經刪除_回報衝突`、`OrderWritesFeatureReceiptTests.receiptToggleRequested_保存的訂單已經是目標狀態_不寫入`。判斷改以資料庫保存的訂單為準，訂單不存在時另外告知使用者 |

### `OrderWritesFeatureStoredOrdersTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `storedOrdersApplyRequested_訂單已改寫_依編號原樣替換且保留順序`、`storedOrdersApplyRequested_包含已刪除的訂單_不加回清單`、`storedOrdersApplyRequested_回傳的訂單編號重複_採用後面出現的那一筆`、`storedOrdersApplyRequested_沒有回傳訂單_現存訂單不變` | 行為不再存在 | 同 `OrderWritesFeatureRequestsTests` 的 `storedOrdersApplyRequested_主檔交易回傳的訂單_只覆寫現存訂單且不落盤` |

### `ProjectionWriteBoundaryGuardsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `sharedProjectionViolations_掃描正式原始碼_沒有投影寫入或可寫參考外傳` | 改名 | `ProjectionWriteBoundaryGuardsTests.sharedProjectionViolations_掃描正式原始碼_沒有投影寫入`，斷言相同。「可寫參考外傳」只檢查開團目錄，開團功能不再持有共用訂單，規則沒有對象而移除 |

### `ParityFixtureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `check_campaignSummary_和對照檔相同` | 接手 | Swift 的開團彙總已移除，由 Kotlin 以同一份 `campaign-summary` 對照檔比對 (對照的內容在 `CampaignSummaryParity`，測試類別由建置產生) |

### `SnapshotLookupsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `lookupManagementView_商品類別載入失敗_顯示錯誤文字` | 接手 | `SnapshotLookupsTests.lookupManagementView_商品類別載入失敗_只顯示錯誤文字`。第一次讀取失敗時不再同時顯示空狀態與筆數 |

### `CampaignEditUITests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `testSaveButtonTapped_開團寫入失敗_表單關閉後顯示失敗提示` | 接手 | `CampaignEditUITests.testSaveButtonTapped_開團寫入失敗_表單保留輸入並顯示原因`。失敗改在表單上說明 |
| `testTapAlertButton_開團寫入失敗提示按知道了_回到空列表且不含失敗開團` | 接手 | `CampaignEditUITests.testDiscardChanges_開團寫入失敗後捨棄_回到空列表且不含失敗開團` |

### `LookupManagementUITests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `testSaveButtonTapped_失敗通知顯示中收到第二則_維持第一則且仍能開刪除確認` | 接手 | `LookupManagementUITests.testDiscardChangesButtonTapped_新增表單開著時刪除失敗_表單關閉後才顯示通知`、Kotlin `OrderSourceManagementStoreTest.send_已有通知時又失敗_保留原本那一則`、Kotlin `PaymentMethodManagementStoreTest.send_刪除寫入失敗_顯示通知且保留原通知`。新增失敗不再是通知，商品類別與對帳狀態只剩刪除失敗一種通知 |
| `testSaveButtonTapped_新增寫入失敗_顯示操作失敗提示` | 接手 | `LookupManagementUITests.testSaveButtonTapped_新增寫入失敗_表單保留輸入並顯示原因`。失敗改在表單上說明 |
| `testTapAlertButton_新增失敗提示按知道了_清單不出現新名稱` | 接手 | `LookupManagementUITests.testDiscardChangesButtonTapped_新增寫入失敗後捨棄_清單不出現新名稱` |

### `DashboardStoreTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `send_點選開團_輸出前往該開團` | 接手 | Kotlin `DashboardStoreTest.send_點選開團_輸出前往該開團的詳情`、Kotlin `DashboardStoreTest.send_點選已不存在的開團_輸出前往開團清單`。目的地由開團名稱改成開團編號 |

### `InsightsStoreTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `send_點選開團_輸出前往該開團` | 接手 | Kotlin `InsightsStoreTest.send_點選開團_輸出前往該開團的詳情`、Kotlin `InsightsStoreTest.send_點選已不存在的開團_輸出前往開團清單`。目的地由開團名稱改成開團編號 |

### 缺口的處理

| 項次 | 行為 | 處理 | 測試或理由 |
| --- | --- | --- | --- |
| 1 | 各管理頁的取消刪除與關閉通知 | 補測試 | `LookupPresentationIntentTests` 的四個測試，逐一比對每個操作送出的意圖 |
| 2 | 訂單來源與付款方式關閉表單後保留等待中的通知 | 補測試 | 加進 Kotlin `OrderSourceManagementStoreTest.send_已有通知時又失敗_保留原本那一則` 與 Kotlin `PaymentMethodManagementStoreTest.send_表單開著時刪除失敗_表單與通知並存` |
| 3 | 訂單來源被擋下的原因文字 | 接受 | 只影響文字，被擋下的規則與是否寫入都有測試 |
| 4 | 刪除確認框開著時才到的失敗通知 | 接受 | 與上一組第 6 項相同 |
