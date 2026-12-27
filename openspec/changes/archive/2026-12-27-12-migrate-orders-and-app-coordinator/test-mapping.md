# 被刪測試的對照

每個被刪的測試檔一張表，「處理」一欄的意思：

- 接手：其他測試驗證同一個行為，寫出測試名稱。共用模組的測試前面標 Kotlin。
- 平台測試：行為留在 iOS，由 iOS 的測試驗證。
- 改名：同一個測試換了名稱或檔案。
- 行為不再存在：這個行為隨架構移除，寫出理由。
- 沒有接手：核對當時還沒有測試驗證，處理方式在同一組最後的「缺口的處理」。

由一個子代理逐一對照、另一個子代理核對，缺口由主對話處理。

## 第 1 組：訂單表單

對照檔指 `shared/fixtures/parity/` 的案例檔，由建置時產生的 Kotlin 測試 `<主題>ParityTest.compute_所有案例_和對照檔相同` 逐案例比對，下表寫出接手的案例名稱。有任何一項斷言沒有接手者的測試標「沒有接手 (部分)」，說明欄寫出已經接手的部分，並註明「缺口的處理」第 N 項，N 是該表的編號。

### `OrderDraftCustomerTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `resolveWriteResult_合併草稿_沿用主訂單的客戶縮寫與分級` | 接手 | Kotlin `OrderEditSaveRulesTest.orderToSave_合併_沿用主訂單的縮寫與分級` |
| `resolveWriteResult_一般新單_由名稱取縮寫且分級為新客` | 接手 | Kotlin `OrderEditSaveRulesTest.orderToSave_新訂單_由名稱取縮寫且分級為新客` |

### `OrderDraftDefaultCurrencyTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_新訂單預設日圓_使用日圓` | 接手 | Kotlin `OrderEditStoreOpenTest.send_新增訂單_以現在時間與預設幣別建立空白表單` |
| `init_既有韓圓訂單預設日圓_保留韓圓` | 接手 | Kotlin `OrderEditStoreOpenTest.send_編輯既有訂單而有預設幣別_保留訂單幣別` |

### `OrderDraftPhotosTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `resolveWriteResult_既有訂單照片已載入且已編輯_寫入照片` | 接手 | Kotlin `OrderEditStoreSaveTest.save_改過照片_寫照片並帶基底雜湊` |
| `resolveWriteResult_既有訂單照片已載入但未編輯_不寫入照片` | 接手 | Kotlin `OrderEditStoreSaveTest.save_沒改照片_以開啟時內容為基底不寫照片` |
| `resolveWriteResult_既有訂單照片尚未載入_不寫入照片` | 行為不再存在 | 照片參照和訂單一起讀入，沒有「表單已開、照片還沒載入」的狀態；讀不到時表單不開啟，由 Kotlin `OrderEditStoreOpenTest.send_讀取訂單失敗_重試後開啟` 驗證 |
| `resolveWriteResult_新建訂單_一律寫入照片` | 接手 | Kotlin `OrderEditSaveRulesTest.saveRequest_新增訂單_帶暫存照片` |

### `OrderDraftTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_新訂單_帶入自動帶入的費用項目` | 接手 | Kotlin `OrderEditStoreOpenTest.send_新增訂單_以現在時間與預設幣別建立空白表單` |
| `init_既有訂單_沿用訂單的費用清單` | 接手 | Kotlin `OrderEditStoreOpenTest.send_編輯既有訂單_帶入原欄位而且不算修改` |
| `resolveWriteResult_編輯既有訂單欄位為空_沿用既有值` | 接手 | Kotlin `OrderEditSaveRulesTest.orderToSave_既有訂單欄位為空_沿用原值` |
| `resolveWriteResult_新建訂單欄位為空_使用預設值`、`resolveWriteResult_新訂單_寫入費用清單` | 接手 | Kotlin `OrderEditSaveRulesTest.orderToSave_新訂單欄位為空_使用預設值` |
| `resolveWriteResult_非無卡付款_無卡金額歸零且清空對帳狀態` | 接手 | Kotlin `OrderEditSaveRulesTest.orderToSave_非無卡付款_無卡金額歸零且清空對帳狀態` |
| `resolveWriteResult_無卡付款_保留無卡金額與對帳狀態` | 接手 | Kotlin `OrderEditSaveRulesTest.orderToSave_有分類的付款方式_保留對帳狀態` |
| `resolveWriteResult_新訂單費用數值超出範圍_比例夾在零到一且固定金額不小於零`、`resolveWriteResult_既有訂單比例費用超出範圍_夾限後寫入` | 接手 | Kotlin `OrderEditSaveRulesTest.orderToSave_費用超出範圍_限制在有效範圍` |
| `resolveWriteResult_金額為負值_夾限為零` | 接手 | Kotlin `OrderEditSaveRulesTest.orderToSave_金額為負_改成零` |
| `resolveWriteResult_類別與開團名稱含空白或重複_正規化並保留順序`、`resolveWriteResult_備註清空_存為空字串` | 接手 | Kotlin `OrderEditSaveRulesTest.orderToSave_名稱含空白或重複_整理並保留順序` |
| `resolveWriteResult_編輯既有訂單並改備註_保留原訂單的費用快照` | 接手 | Kotlin `OrderEditSaveRulesTest.orderToSave_只改備註_保留費用快照` |

### `OrderEditCampaignOptionsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `list_進行中與已收單開團_保留進行中與既有歸屬` | 接手 | Kotlin `OrderEditStoreOpenTest.results_開團清單_只列收單中的開團`、Kotlin `OrderEditStoreOpenTest.results_已歸屬已收單開團_仍可選擇` |
| `presentation_合併確認到期且來源含已收單開團與舊幣別_保留歸屬並提供多選` | 接手 | 歸屬由 Kotlin `OrderEditStoreOpenTest.send_合併兩筆訂單_依合併規則算出表單` 與 Kotlin `OrderEditStoreOpenTest.results_已歸屬已收單開團_仍可選擇`，舊幣別補進選項由 Kotlin `OrderEditStoreOpenTest.results_主檔訂單與幣別_組成選項`，多選由 Kotlin `OrderEditStoreInputTest.send_合併產生的訂單_複選類別與開團` |

### `OrderEditFeatureBindingTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `binding_顧客名稱改變_同步更新草稿`、`binding_訂單狀態改變_同步更新草稿`、`binding_實收金額改變_同步更新草稿`、`binding_成本欄位改變_同步更新草稿` | 接手 | Kotlin `OrderEditStoreInputTest.send_欄位輸入_更新表單並標示已修改`；Swift 綁定由 `OrderEditBindingsTests.bindings_寫入文字與選單_立即讀回新值` 與 `OrderEditBindingsTests.number_寫入每個金額欄_只改自己的欄位` 驗證 |

### `OrderEditFeatureCampaignsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `campaignsDisplayText_未選開團_呈現為未歸團`、`campaignsDisplayText_已選多個開團_保留名稱並以頓號串接`、`campaignsDisplayText_英文開團名稱等於本地化鍵_保留原始名稱` | 改名 | `OrderEditDisplayTextTests.campaignsDisplayText_各種開團_原樣呈現名稱`，三個測試合成一個參數化測試，斷言相同 |
| `init_開團今日到期_仍列入進行中清單`、`init_結單日已過但狀態仍進行中_不列入清單` | 接手 | Kotlin `OrderEditStoreOpenTest.results_開團清單_只列收單中的開團` |
| `pickers_選取開團名稱_空白清空或有效名稱改為單一開團` | 接手 | Kotlin `OrderEditStoreInputTest.send_單選開團_可改回散單` |
| `pickers_切換開團未選或已選_加入或移除選取` | 接手 | Kotlin `OrderEditStoreInputTest.send_合併產生的訂單_複選類別與開團` |
| `pickers_點選開團按鈕時尚未開啟選擇器_推入開團選擇器` | 接手 | Kotlin `OrderEditStoreInputTest.send_合併產生的訂單_複選類別與開團` (斷言開啟的是開團選擇器)；導覽 (選擇器與照片檢視器同時存在時顯示哪一個) 由 `OrderEditRouteTests.visibleRoute_選擇器與照片檢視器_選擇器優先` 驗證 |

### `OrderEditFeatureCategoriesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `pickers_選取分類且已選多個分類_改為只選新分類` | 接手 | Kotlin `OrderEditStoreInputTest.send_一般訂單選類別_只留新選的` |
| `pickers_切換分類未選或已選_加入或移除選取` | 接手 | 加入由 Kotlin `OrderEditStoreInputTest.send_合併產生的訂單_複選類別與開團`，取消勾選由 Kotlin `OrderEditStoreSaveTest.save_必填缺漏_不寫入` |
| `pickers_合併或一般情境新增分類_尚未落盤時保留原選取` | 接手 | 寫入途中不變由 Kotlin `OrderEditStoreDialogTest.addOption_寫入途中_不能關閉也不能儲存`，寫入後由 Kotlin `OrderEditStoreDialogTest.addOption_一般訂單新增類別_取代選取` 與 Kotlin `OrderEditStoreDialogTest.addOption_合併訂單新增類別_加入選取` |
| `pickers_點選分類按鈕時尚未開啟選擇器_推入分類選擇器` | 接手 | Kotlin `OrderEditStoreInputTest.send_合併產生的訂單_複選類別與開團`；導覽 (選擇器與照片檢視器同時存在時顯示哪一個) 由 `OrderEditRouteTests.visibleRoute_選擇器與照片檢視器_選擇器優先` 驗證 |

### `OrderEditFeatureDatesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `dateComponentsChanged_重選同分鐘且注入秒數非零_草稿不變且未修改`、`dateComponentsChanged_轉走再選回開啟時的分鐘_恢復開啟時的值且未修改`、`dateComponentsChanged_改選另一分鐘_合併注入秒數並標記修改`、`dateComponentsChanged_更新年月日時分_保留注入秒數` | 接手 | Kotlin `OrderEditStoreInputTest.send_選擇日期_以分鐘比較並可還原`；Swift 綁定由 `OrderEditBindingsTests.date_選擇另一個日期_採用選到的分鐘` 驗證 |

### `OrderEditFeatureDeductionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `binding_折抵超過實付_保留輸入且禁止儲存`、`binding_超額折抵調低至合法值_解除超額且可儲存`、`binding_實付逐字降低或提高_保留折抵並更新檢核`、`binding_超額時修改備註或品項_保留折抵與超額判斷` | 接手 | Kotlin `OrderEditStoreInputTest.send_無卡折抵超額_保留輸入並禁止儲存` |
| `binding_實付輸入後還原原值_折抵不變且表單未修改` | 接手 | Kotlin `OrderEditStoreInputTest.send_改回原值_不算修改`；折抵不變另由 `OrderEditInputFocusUITests.testFocusChargedAmountFromLeft_已有折抵時輸入再刪空_還原折抵且直接取消` 驗證 |
| `init_既有或合併草稿折抵超額_保留原值且未修改` | 接手 | Kotlin `OrderEditStoreInputTest.send_開啟超額的訂單_標示超額且不算修改`；判斷不分既有或合併訂單 |
| `pickers_超額折抵切換付款方式_保留折抵並依付款類型檢核` | 沒有接手 (部分) | 依付款方式檢核由 Kotlin `OrderEditStoreInputTest.send_無卡折抵超額_保留輸入並禁止儲存` 驗證；切換後保留折抵數值見「缺口的處理」第 8 項 |
| `binding_合法折抵搭配不同補款_可儲存且折抵與營收相符` | 接手 | Kotlin `OrderEditStoreSaveTest.save_折抵小於收款_可儲存且實收相符`、Kotlin `OrderEditStoreSaveTest.save_折抵等於收款_可儲存且實收為零`、Kotlin `OrderEditStoreSaveTest.save_折抵搭配補款_可儲存且實收含補款` |
| `binding_超額折抵搭配不同補款_保留輸入且禁止儲存` | 接手 | Kotlin `OrderEditStoreInputTest.send_超額折抵搭配補款_仍禁止儲存`、Kotlin `OrderEditStoreInputTest.send_無卡折抵超額_保留輸入並禁止儲存` |
| `isCardlessDeductionExceeded_實付為負且折抵為零_不視為超額` | 接手 | Kotlin `OrderEditStoreInputTest.send_收款金額為負而折抵為零_不算超額` |

### `OrderEditFeatureDirtyStateTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `isDirty_新建訂單尚未編輯_回傳未修改` | 接手 | Kotlin `OrderEditStoreOpenTest.send_新增訂單_以現在時間與預設幣別建立空白表單` |
| `isDirty_既有訂單尚未編輯_回傳未修改` | 接手 | Kotlin `OrderEditStoreOpenTest.send_編輯既有訂單_帶入原欄位而且不算修改` |
| `isDirty_既有訂單編輯後還原_回傳未修改` | 接手 | Kotlin `OrderEditStoreInputTest.send_改回原值_不算修改` |
| `isDirty_只改選擇器路徑_不標記修改` | 接手 | Kotlin `OrderEditStoreInputTest.send_開關選擇器_一次一個且不算修改` |
| `isDirty_新建訂單改顧客名稱_回傳已修改`、`isDirty_新建訂單改備註_回傳已修改` | 接手 | Kotlin `OrderEditStoreInputTest.send_欄位輸入_更新表單並標示已修改`、Kotlin `OrderEditConflictRulesTest.conflictFields_只改一個欄位_只列出該欄位` |
| `isDirty_新建訂單增刪過照片_回傳已修改` | 接手 | Kotlin `OrderEditStoreDialogTest.photos_上限內加入_依序排列`、Kotlin `OrderEditStoreDialogTest.photos_刪除中間的照片_保留其餘順序` |
| `isDirty_只改焦點與照片選取_不標記修改` | 行為不再存在 | 焦點與系統照片選取只留在畫面，不屬於共用狀態，無法影響是否修改的判斷 |
| `photos_既有訂單照片載入完成_不算未儲存變更` | 行為不再存在 | 沒有獨立的照片載入步驟；有照片的訂單開啟後不算修改由 Kotlin `OrderEditStoreOpenTest.send_編輯既有訂單_帶入原欄位而且不算修改` 驗證 |

### `OrderEditFeatureDiscardTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `cancelTapped_草稿已有變更_呈現捨棄確認` | 接手 | Kotlin `OrderEditStoreDialogTest.cancel_有修改_確認後可繼續編輯`、`OrderEditStoreFactoryTests.send_有修改時取消_先詢問再關閉` |
| `destination_選擇捨棄_關閉表單` | 接手 | Kotlin `OrderEditStoreDialogTest.discard_確認捨棄_關閉而且刪除暫存照片` |
| `cancelTapped_草稿沒有變更_直接關閉畫面` | 接手 | Kotlin `OrderEditStoreDialogTest.cancel_沒有修改_直接關閉` |

### `OrderEditFeatureDisplayTextTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `itemQuantityDisplayText_語言與數量不同_保留標籤和數字` | 改名 | `OrderEditDisplayTextTests.quantityText_語言與數量不同_保留標籤和數字` |
| `orderDateTimestampText_注入東十四區行事曆_顯示當地訂單時間` | 改名 | `OrderEditDisplayTextTests.orderDateTimestampText_東十四區_顯示當地訂單時間` |
| `feeRateInputMessage_各語言_顯示相符說明` | 改名 | `OrderEditDisplayTextTests.message_各語言_顯示相符說明` |

### `OrderEditFeatureFeeEntriesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `feeSectionEntries_各來源費用混合_依來源分到兩區` | 接手 | Kotlin `OrderEditStoreInputTest.send_加入與刪除費用_分區與提示`、Kotlin `OrderEditStoreInputTest.send_選訂單來源與付款方式_帶入費用` |
| `shouldShowFeeSectionRateNotice_手續費區有比例費用_顯示說明`、`shouldShowFeeSectionRateNotice_沒有費用_不顯示說明`、`shouldShowOtherCostsRateNotice_其他成本區有比例費用_顯示說明`、`shouldShowOtherCostsRateNotice_其他成本區只有固定金額_不顯示說明`、`shouldShowOtherCostsRateNotice_沒有費用_不顯示說明` | 接手 | Kotlin `OrderEditStoreInputTest.send_加入與刪除費用_分區與提示` |
| `shouldShowFeeSectionRateNotice_手續費區只有固定金額_不顯示說明` | 沒有接手 | 「缺口的處理」第 7 項 |
| `addableFeeItemNames_訂單已有刷卡手續費_不列出已加入的項目`、`pickers_選擇費用項目_加入預設值且來源為其他`、`pickers_選擇已在清單的費用項目_不重複加入` | 接手 | Kotlin `OrderEditStoreInputTest.send_加入與刪除費用_分區與提示` |
| `feeDeleted_刪除其他成本_移除該筆並標為已修改` | 接手 | Kotlin `OrderEditStoreInputTest.send_加入與刪除費用_分區與提示`、Kotlin `OrderEditStoreInputTest.send_刪除原有費用_移除並標示已修改` |
| `feeDeleted_刪除訂單來源帶入的費用_移除該筆並標為已修改` | 接手 | Kotlin `OrderEditStoreInputTest.send_刪除原有費用_移除並標示已修改` |
| `feeDeleted_刪除聚焦中的費用_清除焦點` | 平台測試 | 焦點：`OrderEditStoreFactoryFocusTests.send_刪除費用_只在輸入欄移除時清除焦點` |
| `feeInputValue_比例與固定金額費用_回傳百分比與金額` | 接手 | `OrderEditBindingsTests.number_比例費用_寫回同樣的值不算修改`、Kotlin `OrderEditStoreInputTest.send_加入與刪除費用_分區與提示`；名稱不在清單時改為沒有綁定，由 `OrderEditBindingsTests.number_不是數字或讀不懂_沒有綁定` 驗證 |
| `feeValueChanged_名稱不在清單_草稿不變且未修改` | 接手 | Kotlin `OrderEditStoreInputTest.send_寫回目前的百分比_不算修改` |
| `init_新訂單_帶入自動帶入的費用項目` | 接手 | Kotlin `OrderEditStoreOpenTest.send_新增訂單_以現在時間與預設幣別建立空白表單` |
| `init_既有訂單_沿用訂單的費用清單` | 接手 | Kotlin `OrderEditStoreOpenTest.send_編輯既有訂單_帶入原欄位而且不算修改`、Kotlin `OrderEditStoreInputTest.send_既有訂單組合沒有設定_照原樣顯示` |
| `isNumericFieldFocused_聚焦費用數值欄_判定為數字欄位` | 平台測試 | 焦點：`OrderEditViewStateFocusTests.isNumeric_每個輸入欄_只有數字欄位成立` |

### `OrderEditFeatureFeeRatePercentTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `feeValueChanged_範例百分比_捨入兩位小數後寫回費用數值`、`feeValueChanged_負百分比中點_捨入方向遠離零` | 接手 | Kotlin `OrderEditStoreInputTest.send_輸入百分比_捨入兩位後存成小數` |
| `feeValueChanged_固定金額_原樣寫回數值` | 接手 | Kotlin `OrderEditStoreInputTest.send_固定金額費用_原樣保存` |
| `binding_只聚焦費用數值欄不輸入_草稿不變且未修改` | 平台測試 | 焦點與數字欄還沒解析的文字：`OrderEditInputFocusUITests.testFocusFromLeft_零值費用比例未輸入即失焦_還原原值` |
| `feeValueChanged_寫回目前顯示的百分比_草稿不變且未修改` | 接手 | Kotlin `OrderEditStoreInputTest.send_寫回目前的百分比_不算修改` |

### `OrderEditFeatureInitializationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `navigationTitleKey_新訂單_提供新訂單標題`、`navigationTitleKey_既有訂單_提供編輯訂單標題` | 平台測試 | 狀態換成 Swift 值：`OrderEditViewStateTests.title_新訂單與既有訂單_顯示各自的標題`；新訂單的標題文字改為「新增訂單」，只比對正體中文，英文標題不再逐字比對 |
| `navigationTitleKey_合併預填無原始訂單_提供新訂單標題` | 接手 | 合併的表單算新訂單由 Kotlin `OrderEditStoreOpenTest.send_合併兩筆訂單_依合併規則算出表單`，新訂單的標題由 `OrderEditViewStateTests.title_新訂單與既有訂單_顯示各自的標題` 驗證 |
| `init_編輯既有訂單_草稿帶入原始欄位` | 接手 | `OrderEditStoreBridgeTests.makeOrderEditStore_編輯既有訂單_逐欄帶入內容`、Kotlin `OrderEditStoreOpenTest.send_編輯既有訂單_帶入原欄位而且不算修改` |
| `init_既有訂單照片尚未載入_不帶入原照片`、`init_新建訂單_照片直接視為已載入` | 行為不再存在 | 照片參照和訂單一起讀入，沒有「照片是否已載入」的狀態；新訂單可直接加照片由 Kotlin `OrderEditStoreDialogTest.photos_上限內加入_依序排列` 驗證 |
| `init_新訂單_草稿帶入預設值` | 接手 | Kotlin `OrderEditStoreOpenTest.send_新增訂單_以現在時間與預設幣別建立空白表單` |

### `OrderEditFeatureItemsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `addItemTapped_新增訂單項目_追加空白列` | 接手 | Kotlin `OrderEditStoreInputTest.send_增修刪商品_保留其他商品順序` |
| `itemsDeleted_刪除指定索引_保留其他項目順序` | 沒有接手 (部分) | 依識別值刪除由 Kotlin `OrderEditStoreInputTest.send_增修刪商品_保留其他商品順序` 驗證；畫面的列位置換成商品，以及刪除後還有多項時的順序見「缺口的處理」第 2 項 |

### `OrderEditFeatureMergeTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `isMergeContext_各訂單情境_依合併來源判定` | 接手 | Kotlin `OrderEditStoreOpenTest.send_合併兩筆訂單_依合併規則算出表單`、Kotlin `OrderEditStoreOpenTest.send_從開團新增_預先選好開團`、Kotlin `OrderEditStoreInputTest.send_一般訂單選類別_只留新選的`、Kotlin `OrderEditStoreInputTest.send_合併產生的訂單_複選類別與開團` |
| `binding_合併訂單編輯金額欄位_允許更新` | 接手 | Kotlin `OrderEditStoreInputTest.send_欄位輸入_更新表單並標示已修改` (輸入不分模式)、Kotlin `OrderEditStoreInputTest.send_合併確認修改費用_標示已修改` |
| `feeValueChanged_合併結果編輯費用數值_允許更新` | 接手 | Kotlin `OrderEditStoreInputTest.send_合併確認修改費用_標示已修改`、Kotlin `OrderEditStoreInputTest.send_合併產生的訂單_複選類別與開團` |
| `availableStatuses_一般既有訂單_不提供已合併` | 接手 | Kotlin `OrderEditStoreInputTest.send_選擇狀態_只接受可以選的狀態` |
| `availableStatuses_已合併舊單_保留已合併並可改回其他狀態` | 接手 | Kotlin `OrderEditStoreInputTest.send_已合併的舊訂單_可以改回其他狀態` |

### `OrderEditFeatureOrderSourceAndCurrencyTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `pickers_點選訂單來源按鈕時尚未開啟選擇器_推入訂單來源選擇器` | 接手 | Kotlin `OrderEditStoreInputTest.send_開關選擇器_一次一個且不算修改`；導覽 (選擇器與照片檢視器同時存在時顯示哪一個) 由 `OrderEditRouteTests.visibleRoute_選擇器與照片檢視器_選擇器優先` 驗證 |
| `pickers_點選幣別按鈕時尚未開啟選擇器_推入幣別選擇器` | 接手 | Kotlin `OrderEditStoreInputTest.send_開關選擇器_一次一個且不算修改` (開啟的規則不分選擇器)、`OptionPickerCurrencyUITests.testOptionLabel_訂單編輯正體中文_顯示名稱` (點幣別列開啟幣別選擇器)；導覽 (選擇器與照片檢視器同時存在時顯示哪一個) 由 `OrderEditRouteTests.visibleRoute_選擇器與照片檢視器_選擇器優先` 驗證 |
| `pickers_選取訂單來源且草稿尚無來源_更新草稿`、`pickers_選取幣別且草稿為預設台幣_更新草稿` | 接手 | Kotlin `OrderEditStoreInputTest.send_單選_套用並關閉選擇器` |

### `OrderEditFeaturePaymentMethodTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `selectedPaymentMethodFlags_依付款方式查主檔_回傳無卡旗標`、`shouldShowReconciliationStatusRow_依付款方式旗標_無卡或匯款才顯示` | 沒有接手 (部分) | 在主檔的付款方式由 Kotlin `OrderEditStoreInputTest.send_選付款方式_依分類顯示對帳狀態` 與 Kotlin `OrderEditStoreInputTest.send_無卡折抵超額_保留輸入並禁止儲存` 驗證；不在主檔的付款方式見「缺口的處理」第 3 項 |
| `selectedPaymentMethodFlags_依付款方式查主檔_回傳匯款旗標` | 接手 | Kotlin `OrderEditStoreInputTest.send_選付款方式_依分類顯示對帳狀態`、Kotlin `OrderEditSaveRulesTest.orderToSave_有分類的付款方式_保留對帳狀態` |
| `isPaymentMethodSelectable_依訂單來源是否已選_決定能否點選`、`paymentMethodOptions_已選蝦皮_只列出蝦皮接受的付款方式`、`pickers_選取付款方式且草稿尚無付款方式_更新草稿`、`pickers_新訂單選取訂單來源_帶入來源費用並保留自動帶入的費用`、`pickers_已選訂單來源後選取付款方式_帶入付款方式組合的費用`、`pickers_從未選過付款方式的新訂單選取訂單來源_不要求重選付款方式` | 接手 | Kotlin `OrderEditStoreInputTest.send_選訂單來源與付款方式_帶入費用` |
| `paymentMethodOptions_接受清單未排序_依名稱自然排序` | 接手 | Kotlin `FeeEntryResolutionParityTest.compute_所有案例_和對照檔相同` 的 `switching payment method removes its fees` 案例 (主檔依序是 Method 10、Method 2，選項是 Method 2、Method 10)、Kotlin `LocalizedStandardNameCollatorTest.compare_含數字與大小寫的名稱_數值小與小寫在前` |
| `paymentMethodOptions_沒有訂單來源或來源不在主檔_沒有選項` | 接手 | Kotlin `OrderEditStoreInputTest.send_選訂單來源與付款方式_帶入費用`、Kotlin `OrderEditStoreOpenTest.results_來源不在主檔_沒有付款方式選項` |
| `pickers_點選付款方式按鈕時尚未開啟選擇器_推入付款方式選擇器` | 接手 | `OrderEditOptionDraftTests.submissionIntents_無卡付款方式_選起並連到訂單來源`、`OrderEditPaymentMethodUITests.testPaymentMethodPickerTapped_選蝦皮後開選擇器_只列接受的付款方式` |
| `pickers_選取訂單來源且已有同名費用_以來源設定取代` | 接手 | Kotlin `OrderEditStoreInputTest.send_帶入同名費用_以來源設定取代` |
| `pickers_從蝦皮信用卡換到接受信用卡的官網_保留付款方式並換成官網費用`、`pickers_從蝦皮信用卡換到不接受信用卡的IG_清空付款方式並移除其費用` | 接手 | Kotlin `OrderEditStoreInputTest.send_換訂單來源_保留或清空付款方式`；其他費用保留由 Kotlin `FeeEntryResolutionParityTest.compute_所有案例_和對照檔相同` 的 `accepted payment method is kept with new fees` 案例 與 Kotlin `FeeEntryResolutionParityTest.compute_所有案例_和對照檔相同` 的 `payment method not accepted is cleared` 案例 驗證 |
| `pickers_清空付款方式後重選付款方式_解除存檔限制`、`saveTapped_換來源清空付款方式後尚未重選_保留表單且不送存檔請求`、`saveTapped_換來源並重選付款方式後_送出存檔請求並關閉` | 接手 | Kotlin `OrderEditStoreInputTest.send_換訂單來源_保留或清空付款方式` |
| `pickers_選取目前已選的訂單來源_草稿與重選要求維持原樣` | 接手 | Kotlin `OrderEditStoreInputTest.send_換訂單來源_保留或清空付款方式`、Kotlin `OrderEditStoreInputTest.send_選到目前的來源與付款方式_費用不變` |
| `pickers_選取目前已選的付款方式_費用維持原樣` | 接手 | Kotlin `OrderEditStoreInputTest.send_選到目前的來源與付款方式_費用不變` |
| `init_既有訂單的組合沒有設定_付款方式與費用照原樣顯示` | 接手 | Kotlin `OrderEditStoreInputTest.send_既有訂單組合沒有設定_照原樣顯示`、`OrderEditStoreBridgeTests.makeOrderEditStore_既有訂單的組合沒有設定_付款方式與費用照原樣` |

### `OrderEditFeaturePhotosTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `photos_匯入照片且照片已滿_不再追加` | 沒有接手 (部分) | 不再追加由 Kotlin `OrderEditStoreDialogTest.photos_超過上限_只留五張` 驗證；已滿時不算修改見「缺口的處理」第 4 項 |
| `photos_匯入照片超過上限_截取至上限` | 接手 | Kotlin `OrderEditStoreDialogTest.photos_超過上限_只留五張` |
| `photos_選取照片_匯入並清空選取` | 沒有接手 (部分) | 匯入的照片存進訂單由 `OrderEditPhotoImportTests.importedIntent_匯入後儲存_照片存進訂單` 驗證；系統選取的清空與送出見「缺口的處理」第 5 項 |
| `photos_選取照片且一張載入失敗_回報失敗數` | 接手 | `StagedPhotoWriterTests.stage_部分項目失敗_只算失敗張數`、Kotlin `OrderEditStoreDialogTest.photos_部分失敗_回報最近一批的失敗張數`；舊的張數改在這一批完成時換掉，不在開始時先歸零 |
| `photos_選取照片且正規化全數失敗_回報失敗數` | 沒有接手 (部分) | 失敗張數由 `StagedPhotoWriterTests.stage_暫存目錄不存在_算成失敗` 與 `OrderEditPhotoImportTests.photoImportStarted_匯入途中_完成後才能儲存` 驗證；全部失敗時不算修改見「缺口的處理」第 4 項 |
| `photos_選取照片_清除舊失敗數並送達匯入服務` | 沒有接手 (部分) | 失敗張數換成最近一批由 Kotlin `OrderEditStoreDialogTest.photos_部分失敗_回報最近一批的失敗張數` 驗證；選取的項目送達匯入服務見「缺口的處理」第 5 項 |
| `binding_修改顧客名稱_不觸發照片匯入` | 行為不再存在 | 匯入只由照片區段的選取觸發，不再有整份草稿共用的 binding action |
| `photos_刪除指定照片_保留其餘順序`、`photos_刪除照片且索引超出範圍_不變更照片` | 接手 | Kotlin `OrderEditStoreDialogTest.photos_刪除中間的照片_保留其餘順序` |
| `photos_畫面出現且編輯既有訂單_載入原始照片` | 接手 | Kotlin `OrderEditStoreOpenTest.send_編輯既有訂單_帶入原欄位而且不算修改` (照片參照)、`OrderPhotoLoaderTests.load_磁碟上的照片_讀出內容` (照片內容) |
| `pickers_關閉照片檢視_清除照片檢視路徑` | 平台測試 | 導覽：`PhotoViewerUITests.testSwipeToNextPhoto_點第三張縮圖_從第三張開始並可換頁返回` |
| `photos_點選第三張照片_推入照片檢視器` | 沒有接手 (部分) | 點縮圖開啟檢視器由 `PhotoViewerUITests.testSwipeToNextPhoto_點第三張縮圖_從第三張開始並可換頁返回` 驗證；點第幾張就開第幾張見「缺口的處理」第 6 項 |

### `OrderEditFeatureReconciliationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `pickers_新增對帳狀態尚未落盤_保留草稿與選項` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_寫入途中_不能關閉也不能儲存` |
| `init_既有訂單對帳狀態不在清單_帶入草稿並補進選項`、`pickers_選取對帳狀態且草稿尚無對帳狀態_更新草稿` | 接手 | Kotlin `OrderEditStoreInputTest.send_選對帳狀態_更新並關閉選擇器` |
| `pickers_點選對帳狀態按鈕時尚未開啟選擇器_推入對帳狀態選擇器` | 接手 | Kotlin `OrderEditStoreInputTest.send_開關選擇器_一次一個且不算修改` (開啟的規則不分選擇器)、`OrderEditViewStateTests.picker_每一種選擇器_雙向對映`；導覽 (選擇器與照片檢視器同時存在時顯示哪一個) 由 `OrderEditRouteTests.visibleRoute_選擇器與照片檢視器_選擇器優先` 驗證 |

### `OrderEditFocusTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `task_開啟空白訂單_聚焦第一欄位` | 平台測試 | 焦點：`OrderEditViewStateFocusTests.resolvedFocus_空白訂單讀好_聚焦客戶名稱` |
| `task_空白訂單收起鍵盤後從選擇器返回_不重新聚焦` | 平台測試 | 焦點：`OrderEditStoreFactoryFocusTests.send_新增訂單後從選擇器返回_只在開啟時聚焦` |
| `task_開啟既有訂單_不搶走焦點` | 平台測試 | 焦點：`OrderEditStoreFactoryFocusTests.make_編輯既有訂單_不自動聚焦` |
| `cancelTapped_表單未修改_清除焦點` | 平台測試 | 焦點：`OrderEditStoreFactoryFocusTests.send_沒有修改就取消_清除焦點並交出關閉` |
| `saveTapped_欄位有焦點_清除焦點` | 平台測試 | 焦點：`OrderEditStoreFactoryFocusTests.send_儲存_清除焦點並寫入` |
| `init_新建表單初始狀態_沒有焦點` | 平台測試 | 焦點：`OrderEditViewStateFocusTests.initialFocus_讀取中_沒有焦點` |

### `OrderEditOptionsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `task_新訂單且所有服務維持未實作_只設定初始焦點`、`task_照片已載入的既有訂單且所有服務維持未實作_不讀取任何資料` | 行為不再存在 | 表單不再由外部帶入全部資料，共用 Store 開啟時自己讀目前的主檔與訂單；開啟時的焦點由 `OrderEditFocusTests` 一節的測試驗證 |
| `init_選項重複且缺少草稿值_整理清單並保留付款旗標` | 沒有接手 (部分) | 補進訂單的值、去空白與去重由 Kotlin `OrderEditStoreOpenTest.results_主檔訂單與幣別_組成選項` 與 Kotlin `OrderEditStoreOpenTest.results_已歸屬已收單開團_仍可選擇` 驗證，空白名稱不列出由 Kotlin `OrderEditStoreOpenTest.results_主檔更新_替換成功的種類` 驗證；同名的付款方式不再存在，主檔以名稱為主鍵；不在主檔的付款方式沒有分類見「缺口的處理」第 3 項 |
| `init_選項帶入費用項目與訂單來源設定_整理後原樣保留` | 接手 | Kotlin `OrderEditStoreInputTest.send_加入與刪除費用_分區與提示`、Kotlin `OrderEditStoreInputTest.send_選訂單來源與付款方式_帶入費用` |
| `init_草稿付款方式存在主檔_保留主檔旗標` | 沒有接手 (部分) | 採用主檔的分類由 Kotlin `OrderEditStoreInputTest.send_開啟超額的訂單_標示超額且不算修改` 與 Kotlin `OrderEditStoreInputTest.send_付款方式被刪除後重選_換成新的分類` 驗證；去空白後比對見「缺口的處理」第 9 項 |
| `applyAddition_新增或重複名稱_自然排序去重並保留其他欄位` | 接手 | Kotlin `OrderEditStoreOpenTest.results_主檔訂單與幣別_組成選項`、Kotlin `OrderEditStoreDialogTest.addOption_一般訂單新增類別_取代選取`、Kotlin `LocalizedStandardNameCollatorTest.compare_含數字與大小寫的名稱_數值小與小寫在前` |
| `applyAddition_新增付款方式_選項維持不變`、`applyAddedOption_新增已存在的付款方式且旗標不同_選項與選取維持主檔旗標` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_付款方式已存在_分類以主檔為準` |
| `applyAddedOption_新增付款方式_費用換成新組合的設定` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_新增付款方式_來源接受並選取`；換掉舊付款方式的費用並保留其他費用由 Kotlin `FeeEntryResolutionParityTest.compute_所有案例_和對照檔相同` 的 `switching payment method removes its fees` 案例 驗證 |
| `applyAddedOption_新增訂單來源_付款方式清空並移除付款方式帶入的費用` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_新增訂單來源_清空付款方式`；其他費用保留由 Kotlin `FeeEntryResolutionParityTest.compute_所有案例_和對照檔相同` 的 `payment method not accepted is cleared` 案例 驗證 |

### `OrderEditPhotosFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `photos_畫面出現且照片讀取失敗_保留草稿並標記失敗` | 接手 | Kotlin `OrderEditStoreOpenTest.send_讀取訂單失敗_重試後開啟`、`OrderPhotoLoaderTests.load_檔案不在_丟出讀不到並要求補回一次` |
| `binding_匯入部分失敗_只加入成功照片並回報失敗張數` | 接手 | Kotlin `OrderEditStoreDialogTest.photos_部分失敗_回報最近一批的失敗張數`、`OrderEditPhotoImportTests.importedIntent_匯入後儲存_照片存進訂單` |

### `OrderEditPickersFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `addCategoryTapped_子層新增選項_保留清單並送出寫入請求`、`pickers_子層新增分類_保留清單草稿並轉送主檔請求` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_寫入途中_不能關閉也不能儲存`、Kotlin `OrderEditStoreDialogTest.addOption_新增付款方式_來源接受並選取` (名稱去空白後寫入) |
| `init_補齊選項_保留費用項目與訂單來源設定` | 接手 | Kotlin `OrderEditStoreInputTest.send_選訂單來源與付款方式_帶入費用` |
| `replaceCatalogDerivedOptions_主檔目錄有新設定_整份替換並保留其他選項` | 接手 | Kotlin `OrderEditStoreOpenTest.results_主檔更新_替換成功的種類`、Kotlin `OrderEditStoreDialogTest.addOption_新增付款方式_來源接受並選取`；類別也改成跟著新的主檔替換，不再保留開啟時的清單 |
| `replaceCatalogDerivedOptions_草稿的付款方式不在主檔_補入沒有旗標的付款方式` | 沒有接手 (部分) | 付款方式照原樣保留由 Kotlin `OrderEditStoreOpenTest.results_來源不在主檔_沒有付款方式選項` 驗證，選項改成只列訂單來源接受的付款方式；沒有分類見「缺口的處理」第 3 項 |
| `feeItemPickerTapped_點擊新增費用_開啟費用項目選擇器` | 平台測試 | 導覽：`OrderEditFeesUITests.testFeeItemSelected_其他成本區加入包材費_選擇器排除已有項目並帶入預設值`、`OrderEditViewStateTests.picker_每一種選擇器_雙向對映` |
| `feeItemSelected_選定費用項目_轉交父層加入` | 接手 | Kotlin `OrderEditStoreInputTest.send_加入與刪除費用_分區與提示` |

### `OrderSaveGuardTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_訂單來源空白時存檔_不寫入且表單保持開啟` | 接手 | Kotlin `OrderEditStoreSaveTest.save_必填缺漏_不寫入`，焦點留在原欄位由 `OrderEditViewStateFocusTests.resolvedFocus_輸入欄還在_焦點不動` 驗證 |
| `saveTapped_必填缺漏_保留狀態且不送存檔請求` | 沒有接手 (部分) | 缺客戶名稱、來源或類別由 Kotlin `OrderEditStoreSaveTest.save_必填缺漏_不寫入` 驗證；來源或類別只有空白字元見「缺口的處理」第 9 項 |
| `presentation_必填完整時存檔_寫入一次並關閉表單` | 接手 | Kotlin `OrderEditStoreSaveTest.save_必填齊全_寫入一次並回報新增`、`OrdersCoordinatorSheetTests.receive_表單完成_關閉表單且不開啟詳情` |
| `saveTapped_必填齊全但無卡折抵超額_保留表單且不送存檔請求` | 接手 | Kotlin `OrderEditStoreInputTest.send_無卡折抵超額_保留輸入並禁止儲存` |
| `saveTapped_必填含前後空白_送出存檔請求並關閉` | 沒有接手 (部分) | 客戶名稱含空白由 Kotlin `OrderEditStoreSaveTest.save_必填齊全_寫入一次並回報新增` 驗證；來源含空白、類別混有空白名稱時仍可儲存見「缺口的處理」第 9 項 |

### `OrdersFeatureCreateTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_新增含照片訂單存檔_不自動開啟詳情` | 接手 | `OrdersCoordinatorSheetTests.receive_表單完成_關閉表單且不開啟詳情`、Kotlin `OrderEditSaveRulesTest.saveRequest_新增訂單_帶暫存照片` |
| `presentation_新增訂單存檔_不自動開啟詳情` | 接手 | `OrdersCoordinatorSheetTests.receive_表單完成_關閉表單且不開啟詳情`、Kotlin `OrderEditStoreSaveTest.save_必填齊全_寫入一次並回報新增` |
| `presentation_新增操作失敗_不加入訂單` | 接手 | Kotlin `OrderEditStoreSaveTest.save_新增編號已被使用_下次用新編號` |
| `saveResponse_重新讀取先顯示新訂單_清單只有一筆`、`saveResponse_第一次載入途中收到_載入完成後重新載入一次` | 行為不再存在 | 清單只反映資料庫的查詢訂閱，存檔回應不再插入訂單或觸發重新載入 |

### `OrdersFeatureEditAmountsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_更新狀態幣別與金額_儲存後反映訂單` | 沒有接手 (部分) | 收款金額由 Kotlin `OrderEditSaveRulesTest.orderToSave_金額為負_改成零` 與 `OrderEditInputFocusUITests.testFocusChargedAmountFromLeft_已有折抵時提高實付_存檔重開保留折抵` 驗證；既有訂單改過的狀態與幣別存進訂單見「缺口的處理」第 1 項 |
| `presentation_更新成本明細欄位_儲存後反映訂單` | 接手 | 輸入由 Kotlin `OrderEditStoreInputTest.send_欄位輸入_更新表單並標示已修改`；成本與運費取自輸入由 Kotlin `OrderEditSaveRulesTest.orderToSave_金額為負_改成零` (原值都不是零，存成限制後的輸入值)，費用由 Kotlin `OrderEditSaveRulesTest.orderToSave_費用超出範圍_限制在有效範圍` 與 Kotlin `OrderEditSaveRulesTest.orderToSave_只改備註_保留費用快照` |
| `presentation_比例費用超出零至一範圍_夾限後儲存` | 接手 | Kotlin `OrderEditSaveRulesTest.orderToSave_費用超出範圍_限制在有效範圍` |
| `presentation_實收金額輸入負值_夾限為零後儲存` | 接手 | Kotlin `OrderEditSaveRulesTest.orderToSave_金額為負_改成零` |

### `OrdersFeatureEditDeductionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_無卡折抵超過實付_不送出存檔` | 接手 | Kotlin `OrderEditStoreInputTest.send_無卡折抵超額_保留輸入並禁止儲存` |
| `presentation_既有訂單折抵超過上限_不送出存檔` | 接手 | Kotlin `OrderEditStoreInputTest.send_開啟超額的訂單_標示超額且不算修改` |
| `presentation_既有訂單折抵超過上限_調低後才儲存` | 接手 | Kotlin `OrderEditStoreInputTest.send_無卡折抵超額_保留輸入並禁止儲存`、Kotlin `OrderEditStoreSaveTest.save_折抵小於收款_可儲存且實收相符` |

### `OrdersFeatureEditFieldsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_儲存客戶名稱_更新呈現訂單` | 接手 | 名稱寫入由 Kotlin `OrderEditStoreSaveTest.conflictContinue_只保留改過的欄位_以目前內容為基底`；縮寫與分級沿用原訂單由 `OrderEditStoreFactoryTests.send_編輯既有訂單後儲存_寫入並交出更新` 驗證 (整筆比對，原縮寫 MH 和依名稱重算的結果不同) |
| `presentation_儲存訂單備註_更新呈現訂單` | 接手 | Kotlin `OrderEditStoreSaveTest.save_沒改照片_以開啟時內容為基底不寫照片`、`OrderEditStoreFactoryTests.send_編輯既有訂單後儲存_寫入並交出更新` |
| `presentation_客戶名稱含前後空白_去除空白後儲存` | 接手 | Kotlin `OrderEditStoreSaveTest.save_必填齊全_寫入一次並回報新增` |
| `presentation_確認捨棄變更_不修改訂單清單` | 接手 | Kotlin `OrderEditStoreDialogTest.discard_確認捨棄_關閉而且刪除暫存照片` |
| `presentation_儲存分類與開團選取_正規化陣列內容` | 接手 | Kotlin `OrderEditSaveRulesTest.orderToSave_名稱含空白或重複_整理並保留順序` |

### `OrdersFeatureEditPaymentTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_銀行匯款訂單儲存_保留對帳狀態` | 接手 | 依分類保留由 Kotlin `OrderEditSaveRulesTest.orderToSave_有分類的付款方式_保留對帳狀態`，選取的對帳狀態存進訂單由 Kotlin `OrderEditStoreSaveTest.save_新增中付款方式被改名_保留付款欄位`，既有訂單存成新的付款方式由 `OrderEditFeesUITests.testOrderSourceSelected_信用卡訂單換到Instagram_重選付款方式後才能存檔` 驗證 |
| `presentation_改用不需對帳付款方式_清除對帳狀態` | 接手 | Kotlin `OrderEditSaveRulesTest.orderToSave_非無卡付款_無卡金額歸零且清空對帳狀態`；既有訂單存成新的付款方式由 `OrderEditFeesUITests.testOrderSourceSelected_信用卡訂單換到Instagram_重選付款方式後才能存檔` 驗證 |

### `OrdersFeatureFormPrefillTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentNewOrder_新增表單_帶入識別值現在時間與預設幣別` | 接手 | Kotlin `OrderEditStoreOpenTest.send_新增訂單_以現在時間與預設幣別建立空白表單`、Kotlin `OrderEditStoreSaveTest.save_必填齊全_寫入一次並回報新增` (訂單編號) |
| `presentation_同客戶訂單_確認草稿取主訂單身分並加總金額` | 接手 | Kotlin `OrderEditStoreOpenTest.send_合併兩筆訂單_依合併規則算出表單`、Kotlin `OrderMutationParityTest.compute_所有案例_和對照檔相同` 的 `merge same payment method` 案例、Kotlin `OrderMutationParityTest.compute_所有案例_和對照檔相同` 的 `merge notes of both orders` 案例 |
| `presentation_副訂單為無卡付款_確認草稿採用副訂單的付款欄位` | 接手 | Kotlin `OrderEditStoreOpenTest.send_合併兩筆訂單_依合併規則算出表單`、Kotlin `OrderMutationParityTest.compute_所有案例_和對照檔相同` 的 `merge cardless secondary decides the payment method` 案例 |

### `OrdersFeatureOptionWriteFailuresTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `rootRequest_新增類別寫入失敗_資料不變且暫存失敗通知` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_寫入失敗_保留輸入`；失敗改在表單內說明 |
| `formSheetDismissed_新增類別寫入失敗後表單關好_才呈現失敗通知` | 行為不再存在 | 失敗留在表單內呈現，不再等表單關好才顯示；表單先關閉的情況由 Kotlin `OrderEditStoreDialogTest.close_新增選項在關閉後失敗_記入次數` 驗證 |

### `OrdersFeatureOptionWritesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_新增類別_轉送來源表單的新增請求`、`presentation_新增主檔選項_轉送來源表單與旗標且不開啟詳情` | 行為不再存在 | 表單自己寫入主檔，不再把請求轉送給上層；寫入內容由 Kotlin `OrderEditStoreDialogTest.addOption_新增付款方式_來源接受並選取` 與 Kotlin `OrderEditStoreDialogTest.addOption_新增無卡付款方式_保留分類` 驗證 |
| `rootRequest_新增類別寫入成功_加入清單並選取` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_一般訂單新增類別_取代選取`、`OrderEditOptionDraftTests.submissionIntents_名稱主檔_寫入並選起` |
| `rootRequest_來源表單已關閉且重開_不改新表單` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_關閉後才寫入完成_另一個表單只更新選項` |
| `rootRequest_新增無卡付款方式成功_表單選項與選取保留旗標` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_新增無卡付款方式_保留分類` |
| `rootRequest_新增已存在的付款方式且旗標不同_表單選項與選取維持主檔旗標` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_付款方式已存在_分類以主檔為準` |
| `rootRequest_新增訂單來源成功_付款方式依規則清空並移除付款方式的費用` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_新增訂單來源_清空付款方式`；重選前不能儲存由 Kotlin `OrderEditStoreInputTest.send_換訂單來源_保留或清空付款方式` 驗證，其他費用保留由 Kotlin `FeeEntryResolutionParityTest.compute_所有案例_和對照檔相同` 的 `payment method not accepted is cleared` 案例 驗證 |
| `rootRequest_新增付款方式成功_費用換成新組合的設定` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_新增付款方式_來源接受並選取`；換掉舊付款方式的費用並保留其他費用由 Kotlin `FeeEntryResolutionParityTest.compute_所有案例_和對照檔相同` 的 `switching payment method removes its fees` 案例 驗證 |
| `presentation_新增主檔選項名稱含空白_轉送去除空白的請求` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_新增付款方式_來源接受並選取` |
| `rootRequest_新增付款方式完成前已改訂單來源_不選取付款方式且仍要求重選` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_完成前已換訂單來源_不選取付款方式` |
| `presentNewOrder_主檔刪除接受的付款方式後_新編輯器的選項不再含該付款方式` | 接手 | Kotlin `OrderEditStoreInputTest.send_選訂單來源與付款方式_帶入費用` (選項只取自開啟時讀到的接受清單)、Kotlin `OrderEditStoreDialogTest.addOption_新增付款方式_來源接受並選取` (接受清單改變後選項跟著更新) |

### `OrdersFeaturePaymentMethodParityTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_手動編輯改付款方式後儲存_依新旗標正規化付款欄位` | 接手 | Kotlin `OrderEditSaveRulesTest.orderToSave_有分類的付款方式_保留對帳狀態`、Kotlin `OrderEditSaveRulesTest.orderToSave_非無卡付款_無卡金額歸零且清空對帳狀態`；既有訂單存成新的付款方式由 `OrderEditFeesUITests.testOrderSourceSelected_信用卡訂單換到Instagram_重選付款方式後才能存檔` 驗證，沒改的欄位維持原值由 `OrderEditStoreFactoryTests.send_編輯既有訂單後儲存_寫入並交出更新` 驗證 |

### `OrdersFeaturePhotosTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_修改既有訂單照片_儲存後更新訂單` | 接手 | Kotlin `OrderEditStoreSaveTest.save_改過照片_寫照片並帶基底雜湊`、`OrderEditPhotoImportTests.importedIntent_匯入後儲存_照片存進訂單` |
| `presentation_照片尚未載入_保留原照片` | 行為不再存在 | 沒有「照片還沒載入就存檔」的狀態；沒改照片時不寫入照片由 Kotlin `OrderEditStoreSaveTest.save_沒改照片_以開啟時內容為基底不寫照片` 驗證 |

### `OrdersFeatureSaveConflictTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `saveRequested_表單開啟後訂單被改過_不儲存並換成目前的內容` | 接手 | Kotlin `OrderEditStoreSaveTest.save_基底過期_列出不同欄位並保留輸入`、Kotlin `OrderBaseCheckTest.saveOrder_基底有一個欄位不同_回報衝突且不寫入`、`OrderEditStoreFactoryConflictTests.conflict_別處改了類別後繼續_保留備註並採用新類別`；改為留在表單列出不同欄位 |
| `saveRequested_表單開啟後訂單被刪除_移除訂單並關閉詳情` | 接手 | Kotlin `OrderEditStoreSaveTest.save_訂單已刪除_只能關閉`、Kotlin `OrderDetailStoreTest.results_訂單已經不在_只要求關閉一次`、`OrderEditStoreFactoryConflictTests.save_訂單已在別處刪除_說明並只能關閉` |
| `changeStatus_訂單已在別處合併_顯示已合併並說明沒有儲存` | 接手 | Kotlin `OrderListStoreTest.send_改狀態衝突_顯示已在別處變更`、Kotlin `OrderDetailStoreTest.send_訂單已在別處合併_顯示目前內容` |
| `changeStatus_訂單已在別處刪除_移除訂單並關閉詳情` | 接手 | Kotlin `OrderListStoreTest.send_改狀態時訂單已刪除_顯示已不存在`、Kotlin `OrderDetailStoreTest.send_變更狀態時訂單已刪除_說明並關閉`、`OrdersCoordinatorDetailTests.receive_詳情的訂單移除_關閉詳情` |
| `batchStatusChange_其中一筆已在別處合併_整批不變並說明沒有儲存` | 接手 | Kotlin `OrderListStoreTest.send_批次中有訂單已合併_顯示已在別處變更`、Kotlin `OrderBaseCheckTest.updateStatus與updateReceiptStatus_有訂單剛被合併_整批不寫入並交出目前的內容` |
| `batchStatusChange_其中一筆已在別處刪除_其餘照常更新` | 接手 | Kotlin `OrderListStoreTest.send_批次部分訂單已刪除_送出移除的訂單`、Kotlin `OrderBaseCheckTest.updateStatus_訂單另有修改又有不存在的編號_只改狀態並回傳更新後的訂單`、`OrdersCoordinatorDetailTests.receive_詳情的訂單移除_關閉詳情` |
| `saveRequested_合併的來源已在別處改過_復原並換成目前的內容` | 接手 | Kotlin `OrderEditStoreSaveTest.merge_來源在寫入前改過_只能關閉`、Kotlin `OrderBaseCheckTest.mergeOrders_有來源改過或刪除_不寫入並交出目前的來源`、`OrderEditStoreFactoryConflictTests.save_合併來源已改過_不合併並只能關閉` |
| `changeStatus_較舊的讀取進行中_寫入回應取消它並重新讀取` | 行為不再存在 | 清單是資料庫的查詢訂閱，沒有可被取消的整批讀取，也不在寫入後重新讀取 |

### `OrdersFeatureSaveFailureTimingTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `formSheetDismissed_儲存失敗先於關閉回呼到達_關閉後才呈現通知`、`formSheetDismissed_儲存失敗在關閉回呼後到達_到達時直接呈現` | 行為不再存在 | 儲存失敗時表單不關閉，由 Kotlin `OrderEditStoreSaveTest.save_寫入失敗_保留輸入可再次儲存` 驗證；表單關閉後才失敗的寫入改記次數並告知一次，由 Kotlin `OrderEditStoreSaveTest.close_關閉後寫入失敗_記入關閉後失敗次數` 與 Kotlin `AppSessionLateFailureTest.send_看過通知_只有新的失敗再告知` 驗證 |

### 缺口的處理

| 項次 | 行為 | 處理 | 測試或理由 |
| --- | --- | --- | --- |
| 1 | 既有訂單改過的欄位與新訂單的商品存進訂單 | 補測試 | Kotlin `OrderEditSaveRulesTest.orderToSave_既有訂單改了每個欄位_全部寫入`、Kotlin `OrderEditSaveRulesTest.orderToSave_新訂單有兩項商品_依序寫入` |
| 2 | 左滑刪除的是滑動的那一項商品 | 補測試 | `OrderEditBindingsTests.itemIDs_刪除中間的列_只刪除該商品`；Kotlin `OrderEditStoreInputTest.send_增修刪商品_保留其他商品順序` 改成刪除中間一項 |
| 3 | 不在主檔的付款方式沒有分類 | 補測試 | Kotlin `OrderEditStoreInputTest.send_開啟付款方式不在主檔的訂單_視為沒有分類` |
| 4 | 沒有收下任何照片時不算修改 | 補測試 | Kotlin `OrderEditStoreDialogTest.photos_沒有收下任何照片_不算修改` |
| 5 | 選取的照片送進匯入服務並清空選取 | 補測試 | `OrderEditPhotoImportTests.startImport_選取兩張照片_先通知開始再交出結果`；清空選取屬於畫面，以模擬器操作確認 |
| 6 | 點第幾張縮圖就從第幾張開始看 | 補測試 | `PhotoViewerUITests.testSwipeToNextPhoto_點第三張縮圖_從第三張開始並可換頁返回` |
| 7 | 手續費區只有固定金額時不顯示比例說明 | 補測試 | Kotlin `OrderEditStoreInputTest.send_手續費區只有固定金額_不顯示比例提示` |
| 8 | 無卡換成一般付款方式再換回時保留折抵 | 補測試 | 加進 Kotlin `OrderEditStoreInputTest.send_無卡折抵超額_保留輸入並禁止儲存` |
| 9 | 來源、類別與付款方式含空白的判斷 | 接受 | 三個欄位都從選擇器選取，主檔名稱寫入時已去空白，畫面不會產生這種值 |

## 第 2 組：訂單清單的篩選與類別

有任何一項斷言沒有接手者的測試標「沒有接手 (部分)」，說明欄寫出已經接手的部分，缺的部分在「缺口的處理」。

### `OrderCategoryGroupsDisplayTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `displayGroups_搜尋包含食_兩組皆展開且僅顯示相符類別`、`displayGroups_搜尋時已選數_包含搜尋隱藏之已選取類別`、`displayGroups_搜尋中呈現一律展開_儲存為收合也展開` | 接手 | Kotlin `OrderListCategoryRulesTest.displayCategoryGroups_搜尋食_展開兩組只顯示符合` (已收單原本收合，兩個已選類別都被搜尋藏起來仍計入) |
| `displayGroups_搜尋關鍵字僅命中已收單_開團中隱藏且僅回傳已收單組` | 接手 | Kotlin `OrderListCategoryRulesTest.displayCategoryGroups_只命中一組_另一組不顯示` |
| `displayGroups_搜尋純空白文字_視為未搜尋且保留既有展開狀態`、`displayGroups_組別收合_可見類別為空陣列且顯示數不變`、`displayGroups_非搜尋情境_已選數等於該組已選類別數` | 接手 | Kotlin `OrderListCategoryRulesTest.displayCategoryGroups_搜尋只有空白_保留收合狀態` |

### `OrderCategoryGroupsEntryPointTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `groups_只有主檔類別_歸入已收單` | 接手 | Kotlin `OrderListCategoryRulesTest.orderCategoryLists_類別只有主檔或沒有_分組跟著改變` |
| `groups_訂單類別含前後空白_去除空白並合併同名類別` | 接手 | Kotlin `OrderListDataTest.mergedCategories_主檔與訂單_合併去重` |
| `groups_進行中開團的類別含前後空白_去除空白後歸入開團中` | 接手 | Kotlin `OrderListCategoryRulesTest.orderCategoryLists_只有一組_不回傳空的另一組` |
| `groups_主檔與訂單類別混合_合併後依開團分組` | 接手 | Kotlin `OrderListCategoryRulesTest.orderCategoryLists_開團範例_依開團狀態分組`、Kotlin `OrderListFilterTest.receivingData_面板開著_分組更新暫存保留` |
| `groups_未排序類別輸入_各組內依語言排序` | 接手 | Kotlin `OrderListCategoryRulesTest.orderCategoryLists_反向的排序規則_組內反向排列`、Kotlin `OrderListCategoryRulesTest.orderCategoryLists_開團範例_依開團狀態分組`；iOS 的語言排序由 Kotlin `LocalizedStandardNameCollatorTest.compare_含數字與大小寫的名稱_數值小與小寫在前` 驗證 |

### `OrderCategoryGroupsExpansionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `initialExpansion_兩組皆有類別且未選取已收單類別_僅展開開團中` | 沒有接手 (部分) | 沒有選類別時只展開開團中由 Kotlin `OrderListCategoryRulesTest.initialExpandedKinds_依分組與勾選_決定展開` 驗證；原本選的是開團中的「美妝」，已選類別只在開團中時已收單維持收合沒有斷言，見「缺口的處理」第 3 項 |
| `initialExpansion_已選取已收單類別_兩組皆展開`、`initialExpansion_開團中組為空_展開已收單組` | 接手 | Kotlin `OrderListCategoryRulesTest.initialExpandedKinds_依分組與勾選_決定展開` |
| `isSearching_空白或換行文字_判定為非搜尋` | 沒有接手 (部分) | 顯示完整分組由 Kotlin `OrderListCategoryRulesTest.displayCategoryGroups_搜尋只有空白_保留收合狀態` 驗證；點分組標題時的判斷是另一段程式，搜尋文字只有空白時仍能收合與展開沒有斷言，見「缺口的處理」第 11 項 |
| `isSearching_包含有效文字_判定為有效搜尋` | 接手 | Kotlin `OrderListCategoryRulesTest.displayCategoryGroups_搜尋食_展開兩組只顯示符合`、Kotlin `OrderListFilterTest.sheetCategoryGroupToggled_搜尋前後_只記錄非搜尋中的操作` |
| `toggle_切換單一組別_僅更動該組展開狀態` | 沒有接手 (部分) | 切換該組由 Kotlin `OrderListFilterTest.sheetCategoryGroupToggled_搜尋前後_只記錄非搜尋中的操作`、Kotlin `OrderListFilterTest.pickerCategoryGroupToggled_搜尋前後_只記錄非搜尋中的操作` 驗證，但資料只有一組；另一組不受影響沒有斷言，見「缺口的處理」第 6 項 |
| `toggle_已收合組別_展開該組且不影響其他組別` | 沒有接手 (部分) | 展開該組由 Kotlin `OrderListFilterTest.sheetCategoryGroupToggled_搜尋前後_只記錄非搜尋中的操作`、Kotlin `OrderListFilterTest.pickerCategoryGroupToggled_搜尋前後_只記錄非搜尋中的操作` 驗證；另一組維持收合沒有斷言，見「缺口的處理」第 6 項 |
| `toggled_未選中類別_加入選取集合`、`toggled_已選中類別_自選取集合移除` | 接手 | Kotlin `OrderListCategoryRulesTest.togglingCategory_加入與移除_依名稱判斷`；移除一個時保留其他選取由 `OrderFilterSheetUITests.testFilterPendingCategoryToggled_再點其中一格取消_只保留另一格` 驗證 |

### `OrderCategoryGroupsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `groups_開團活動範例表_產生預期分組與排序`、`groups_開團活動範例表每列類別_歸入預期組別` | 接手 | Kotlin `OrderListCategoryRulesTest.orderCategoryLists_開團範例_依開團狀態分組` |
| `groups_原本已收單開團之結單日在未來_仍維持已收單` | 接手 | Kotlin `OrderListCategoryRulesTest.orderCategoryLists_結團但結單日在未來_歸入其他` |
| `groups_訂單關聯未知名稱之開團_歸入已收單` | 接手 | Kotlin `OrderListCategoryRulesTest.orderCategoryLists_不存在的開團_歸入其他` |
| `groups_可用類別為空_回傳空陣列` | 接手 | Kotlin `OrderListCategoryRulesTest.orderCategoryLists_類別只有主檔或沒有_分組跟著改變` |
| `groups_僅單一進行中類別_僅回傳開團中組`、`groups_所有類別皆為開團中_不回傳已收單組`、`groups_所有類別皆為已收單_不回傳開團中組` | 接手 | Kotlin `OrderListCategoryRulesTest.orderCategoryLists_只有一組_不回傳空的另一組` |

### `OrderCategoryPickerFeatureDismissalTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `cancelTapped_只改搜尋焦點與展開_直接委派取消`、`cancelTapped_暫存已回到原集合_直接委派取消` | 接手 | Kotlin `OrderListFilterTest.pickerCancelTapped_有修改_詢問後才捨棄` (選回原集合、收合一組並輸入搜尋後取消會直接關閉；焦點只在畫面，不參與判斷) |
| `cancelTapped_暫存新增書籍_先詢問捨棄且保留集合`、`cancelTapped_暫存改為另一類別_先詢問捨棄且保留集合`、`destination_確認捨棄變更_還原集合並委派取消`、`destination_繼續編輯_保留暫存且不提交` | 接手 | Kotlin `OrderListFilterTest.pickerCancelTapped_有修改_詢問後才捨棄`、`OrderCategoryPickerUITests.testTapDiscardKeepEditing_類別選擇器捨棄確認選繼續編輯_留在選擇器` |

### `OrderCategoryPickerFeatureGroupsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `categoryGroups_搜尋食或品_縮小格子並保留隱藏選取` | 接手 | Kotlin `OrderListCategoryRulesTest.displayCategoryGroups_搜尋食_展開兩組只顯示符合`、Kotlin `OrderListCategoryRulesTest.displayCategoryGroups_只命中一組_另一組不顯示`、Kotlin `OrderListFilterTest.pickerSearchChanged_搜尋與全部_只改暫存` |
| `categoryGroups_搜尋只有空白_保留完整組與收合狀態` | 接手 | Kotlin `OrderListCategoryRulesTest.displayCategoryGroups_搜尋只有空白_保留收合狀態` |
| `categoryGroups_搜尋沒有結果_隱藏所有分組` | 接手 | Kotlin `OrderListCategoryRulesTest.displayCategoryGroups_只命中一組_另一組不顯示` |
| `groupToggled_收合與展開各步驟_只更新指定組` | 沒有接手 (部分) | 單一組的收合與展開由 Kotlin `OrderListFilterTest.pickerCategoryGroupToggled_搜尋前後_只記錄非搜尋中的操作` 驗證，展開已收單時開團中維持展開由 `OrderCategoryPickerLargeUITests.testDoneTapped_捲到末格並選開團中類別_觸發鈕顯示兩項` 驗證；兩組都展開時只收合其中一組沒有斷言，見「缺口的處理」第 6 項 |
| `groupToggled_搜尋中點標題_保留儲存展開與選取` | 接手 | Kotlin `OrderListFilterTest.pickerCategoryGroupToggled_搜尋前後_只記錄非搜尋中的操作` |
| `categoryGroups_日期跨過結單界線_全部歸入已收單並展開` | 接手 | Kotlin `OrderListCategoryRulesTest.orderCategoryLists_日期跨過結單界線_全部歸入其他` |

### `OrderCategoryPickerFeatureSearchTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `searchSubmitted_搜尋欄有焦點_清焦點並保留文字` | 平台測試 | 焦點只在畫面的 `FocusState`，不進共用狀態：`OrderCategoryPickerUITests.testDismissSearchKeyboard_選擇器搜尋欄輸入後按return_收起鍵盤並保留文字` |
| `searchClearTapped_搜尋隱藏已選類別_還原分組並保留選取` | 沒有接手 (部分) | 分組、收合與選取由 Kotlin `OrderListFilterTest.pickerCategoryGroupToggled_搜尋前後_只記錄非搜尋中的操作`、Kotlin `OrderListFilterTest.sheetSearchChanged_選取的類別被搜尋藏起來_清除後選取不變`、`OrderCategoryPickerUITests.testSearchClearTapped_清除搜尋_恢復被篩掉的類別並清空搜尋欄` 驗證；清除後搜尋欄仍有焦點沒有斷言，見「缺口的處理」第 7 項 |
| `binding_輸入搜尋文字_保留暫存集合與未變更狀態` | 接手 | Kotlin `OrderListFilterTest.pickerSearchChanged_搜尋與全部_只改暫存` |
| `binding_搜尋欄取得焦點_保留選取與未變更狀態` | 平台測試 | 焦點只在畫面的 `FocusState`，取得焦點不會送出意圖，不可能改到選取；輸入後持有焦點由 `OrderCategoryPickerUITests.testDismissSearchKeyboard_選擇器搜尋欄輸入後按return_收起鍵盤並保留文字` 驗證 |

### `OrderCategoryPickerFeatureSelectionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `categoryToggled_多選序列各步驟_只更新暫存集合` | 接手 | Kotlin `OrderListFilterTest.pickerDoneTapped_暫存修改_套用完整集合`、Kotlin `OrderListCategoryRulesTest.togglingCategory_加入與移除_依名稱判斷`；移除一個時保留其他選取由 `OrderFilterSheetUITests.testFilterPendingCategoryToggled_再點其中一格取消_只保留另一格` 驗證 (面板與選擇器用同一個 `togglingCategory`) |
| `categoryToggled_已套用零食再選美妝_保留已套用集合`、`doneTapped_暫存美妝與書籍_委派完整集合` | 接手 | Kotlin `OrderListFilterTest.pickerDoneTapped_暫存修改_套用完整集合`、`OrderListViewStateTests.send_類別選擇器_顯示暫存內容並在完成時套用` |
| `allTapped_暫存已選兩項_清空暫存且不提交` | 沒有接手 (部分) | 清空暫存且不提交由 Kotlin `OrderListFilterTest.pickerSearchChanged_搜尋與全部_只改暫存` 驗證；搜尋文字與收合狀態保留沒有斷言，見「缺口的處理」第 5 項 |
| `categoryToggled_暫存已取消零食_選回後不再有變更` | 接手 | Kotlin `OrderListFilterTest.pickerCancelTapped_有修改_詢問後才捨棄` |
| `doneTapped_集合沒有變更_仍委派相同集合` | 接手 | Kotlin `OrderListFilterTest.pickerDoneTapped_沒有修改_只關閉`；不再有委派，集合相同時只關閉、不通知父層 |

### `OrderCategoryPickerFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_開啟類別選擇器_複製集合並計算展開` | 沒有接手 (部分) | 複製已套用的集合由 Kotlin `OrderListFilterTest.pickerDoneTapped_暫存修改_套用完整集合`、Kotlin `OrderListFilterTest.pickerSearchChanged_搜尋與全部_只改暫存` 驗證，展開規則由 Kotlin `OrderListCategoryRulesTest.initialExpandedKinds_依分組與勾選_決定展開` 驗證；開啟時依已選類別決定展開、已選類別不存在時維持收合沒有斷言，見「缺口的處理」第 3 項 |
| `init_已選零食且沒有開團_展開已收單並標記選取` | 接手 | Kotlin `OrderListCategoryRulesTest.initialExpandedKinds_依分組與勾選_決定展開`、Kotlin `OrderListFilterTest.pickerSearchChanged_搜尋與全部_只改暫存`、Kotlin `OrderListFilterTest.categoryPickerTapped_上次留有暫存_再次開啟重新建立` |
| `hasUnappliedChanges_比較暫存與已套用集合_依集合差異判斷` | 接手 | Kotlin `OrderListFilterTest.pickerDoneTapped_暫存修改_套用完整集合`、Kotlin `OrderListFilterTest.pickerSearchChanged_搜尋與全部_只改暫存`、Kotlin `OrderListFilterTest.pickerCancelTapped_有修改_詢問後才捨棄` |
| `hasUnappliedChanges_只改搜尋焦點與展開_維持未變更` | 接手 | Kotlin `OrderListFilterTest.pickerCancelTapped_有修改_詢問後才捨棄`、Kotlin `OrderListFilterTest.pickerSearchChanged_搜尋與全部_只改暫存` |
| `init_前次已收合開團中_再次開啟重算展開` | 接手 | Kotlin `OrderListFilterTest.categoryPickerTapped_上次留有暫存_再次開啟重新建立` |

### `OrderDateSectionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `group_沒有訂單_回傳空區段` | 接手 | Kotlin `OrderListDataTest.sections_沒有列出訂單_沒有區段`、`OrderListViewStateTests.init_沒有訂單_沒有區段與類別入口` |
| `group_午夜邊界與未排序訂單_依日分組並由新到舊` | 接手 | Kotlin `OrderListDataTest.sections_午夜邊界與未排序訂單_依日分組並由新到舊`、`OrderListViewStateTests.init_不同日期的訂單_依日期分組並由新到舊`；標題文字由 `OrderDateSectionTitleFormatStyleTests.format_各種標題內容_依語言顯示` 驗證 |
| `group_同一時刻的訂單_依編號排列` | 接手 | Kotlin `OrderListDataTest.sections_同一時刻的訂單_依編號排列` |

### `OrderFilterFeatureCategoriesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_開啟篩選面板_依分組與已選類別展開` | 沒有接手 (部分) | 展開規則由 Kotlin `OrderListCategoryRulesTest.initialExpandedKinds_依分組與勾選_決定展開` 驗證，沒有選類別時的展開由 `OrderListViewStateTests.send_開啟篩選面板_帶入條件與類別分組` 驗證；帶入已選類別與依它決定展開沒有斷言，見「缺口的處理」第 1、3 項 |
| `init_只有已收單類別_展開已收單` | 接手 | Kotlin `OrderListCategoryRulesTest.initialExpandedKinds_依分組與勾選_決定展開`、Kotlin `OrderListFilterTest.filterSheetTapped_有篩選_複製目前條件` |
| `filterSheetCategoryGroups_未搜尋且兩組已選_合併來源並呈現完整分組` | 接手 | Kotlin `OrderListCategoryRulesTest.orderCategoryLists_開團範例_依開團狀態分組`、Kotlin `OrderListCategoryRulesTest.displayCategoryGroups_搜尋只有空白_保留收合狀態`、`OrderListViewStateTests.send_開啟篩選面板_帶入條件與類別分組` |
| `filterPendingCategoryToggled_多選序列各步驟_只更新暫存集合` | 接手 | Kotlin `OrderListFilterTest.sheetApplyTapped_暫存修改_套用後才改變清單`、Kotlin `OrderListFilterTest.sheetSearchChanged_選取的類別被搜尋藏起來_清除後選取不變`、Kotlin `OrderListCategoryRulesTest.togglingCategory_加入與移除_依名稱判斷`、`OrderFilterSheetUITests.testFilterPendingCategoryToggled_再點其中一格取消_只保留另一格` |
| `filterPendingCategoriesCleared_暫存多類別_清空類別並保留其他條件` | 沒有接手 (部分) | 清空類別與保留付款方式由 Kotlin `OrderListFilterTest.sheetClearTapped_暫存有值_只清暫存` 驗證；保留日期沒有斷言，見「缺口的處理」第 4 項 |
| `filterCategoryGroupToggled_收合與展開各步驟_僅切換指定組` | 沒有接手 (部分) | 單一組的收合與展開由 Kotlin `OrderListFilterTest.sheetCategoryGroupToggled_搜尋前後_只記錄非搜尋中的操作` 驗證，展開已收單時開團中維持展開由 `OrderFilterSheetLargeUITests.testFilterApplyTapped_展開已收單捲到末格_觸發鈕兩項且結果兩筆` 驗證；兩組都展開時只收合其中一組沒有斷言，見「缺口的處理」第 6 項 |
| `init_前次面板已收合_再次開啟重算展開` | 接手 | Kotlin `OrderListFilterTest.sheetCategoryGroupToggled_搜尋前後_只記錄非搜尋中的操作` |
| `destination_本月與兩項類別_列出命中訂單並更新摘要` | 接手 | Kotlin `OrderListFilterTest.sheetApplyTapped_暫存修改_套用後才改變清單`、Kotlin `OrderListDataTest.refiltered_全部條件同時套用_只保留完整符合`；摘要由 `OrderListViewStateDisplayTextTests.filterSummary_各種條件_翻譯固定詞並保留原文`、`OrderFilterSheetUITests.testFilterApplyTapped_本月信用卡與兩類別_觸發鈕顯示兩項且結果為四筆` 驗證 |

### `OrderFilterFeatureClearTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `filterPendingCategoryToggled_暫存已有日期與付款方式_保留其他暫存且不提交`、`destination_三項暫存都變更_提交完整條件並只列出命中訂單` | 接手 | Kotlin `OrderListFilterTest.sheetApplyTapped_暫存修改_套用後才改變清單`、`OrderListViewStateTests.send_修改面板後取消_顯示暫存內容與捨棄確認` |
| `filterClearTapped_已套用三欄非預設_只清除暫存且仍有未套用變更` | 沒有接手 (部分) | 只清除暫存且仍有未套用的變更由 Kotlin `OrderListFilterTest.sheetClearTapped_暫存有值_只清暫存` 驗證；搜尋文字與收合狀態保留沒有斷言，見「缺口的處理」第 5 項 |
| `filterClearTapped_只有暫存三欄已變更_清除後不再有未套用變更`、`filterClearTapped_暫存已是預設_維持停用與未變更`、`destination_清除後套用_提交預設並還原全部摘要` | 接手 | Kotlin `OrderListFilterTest.sheetClearTapped_暫存有值_只清暫存`、`OrderFilterSheetUITests.testFilterClearTapped_清除後套用_回到全部`、`OrderFilterSheetUITests.testFilterSheetTapped_值皆為預設_清除鈕停用` |
| `filterPendingCategoryToggled_暫存已取消原類別_選回後不再有未套用變更` | 接手 | Kotlin `OrderListFilterTest.sheetCancelTapped_沒有修改_直接關閉`、`OrderFilterSheetUITests.testDismissFilterSheetBySwipe_選後再切回原狀_可關閉` |

### `OrderFilterFeatureQueriesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `hasUnappliedFilterChanges_比較三欄暫存_判斷是否有變更` | 接手 | Kotlin `OrderListFilterTest.filtering_面板開著時清單改變_暫存不動並重新比較`、Kotlin `OrderListFilterTest.sheetCancelTapped_有修改_詢問後才捨棄`、Kotlin `OrderListFilterTest.sheetClearTapped_暫存有值_只清暫存`、Kotlin `OrderListFilterTest.sheetCancelTapped_沒有修改_直接關閉` (依序只有日期、類別、付款方式不同，以及沒有不同) |
| `filterSheetCategoryGroups_搜尋主檔與訂單類別_回傳相符名稱` | 沒有接手 (部分) | 合併來源與不分大小寫由 Kotlin `OrderListDataTest.mergedCategories_主檔與訂單_合併去重`、Kotlin `OrderListCategoryRulesTest.displayCategoryGroups_寫法不同的搜尋_仍然符合`、Kotlin `OrderListCategoryRulesTest.displayCategoryGroups_只命中一組_另一組不顯示` 驗證；搜尋文字頭尾有空白仍能比對沒有斷言，見「缺口的處理」第 2 項 |
| `availablePaymentMethodNames_類別搜尋不同文字_完整保留主檔與訂單付款方式` | 接手 | Kotlin `OrderListDataTest.availablePaymentMethods_主檔與訂單_合併後排序`；付款方式清單只在資料改變時整理一次，面板的搜尋文字不參與計算 |
| `filterSheetCategoryGroups_共用主檔更新_讀取最新選項`、`filterSheetCategoryGroups_共用訂單更新_讀取最新選項` | 接手 | Kotlin `OrderListFilterTest.receivingData_面板開著_分組更新暫存保留`、Kotlin `OrderListFilterTest.receivingData_已選類別消失_保留勾選直到清除` |
| `binding_輸入篩選搜尋文字_更新子層搜尋` | 接手 | Kotlin `OrderListFilterTest.sheetCategoryGroupToggled_搜尋前後_只記錄非搜尋中的操作`、Kotlin `OrderListFilterTest.sheetSearchChanged_選取的類別被搜尋藏起來_清除後選取不變`、`OrderListViewStateTests.send_修改面板後取消_顯示暫存內容與捨棄確認` |
| `filterPendingDatePeriodSelected_日期選單選取本月_只改暫存日期`、`filterPendingPaymentMethodSelected_付款選單選取信用卡_只改暫存付款方式` | 接手 | Kotlin `OrderListFilterTest.sheetApplyTapped_暫存修改_套用後才改變清單`、`OrderListViewStateTests.send_修改面板後取消_顯示暫存內容與捨棄確認` |

### `OrderFilterFeatureSearchTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `filterSheetCategoryGroups_搜尋食或品_展開命中組並計入隱藏選取` | 接手 | Kotlin `OrderListCategoryRulesTest.displayCategoryGroups_搜尋食_展開兩組只顯示符合`、Kotlin `OrderListCategoryRulesTest.displayCategoryGroups_只命中一組_另一組不顯示` |
| `filterSheetCategoryGroups_搜尋只有空白_保留完整組與原本收合` | 接手 | Kotlin `OrderListCategoryRulesTest.displayCategoryGroups_搜尋只有空白_保留收合狀態` |
| `filterSheetCategoryGroups_搜尋沒有符合類別_隱藏所有組` | 接手 | Kotlin `OrderListCategoryRulesTest.displayCategoryGroups_只命中一組_另一組不顯示` |
| `filterCategoryGroupToggled_搜尋中點已收單標題_保留儲存展開與選取`、`hasUnappliedFilterChanges_只改搜尋焦點與展開_維持未變更` | 接手 | Kotlin `OrderListFilterTest.sheetCategoryGroupToggled_搜尋前後_只記錄非搜尋中的操作`、Kotlin `OrderListFilterTest.sheetSearchChanged_選取的類別被搜尋藏起來_清除後選取不變` |
| `filterSearchSubmitted_搜尋欄有焦點_清除焦點並保留文字` | 平台測試 | 焦點只在畫面的 `FocusState`，不進共用狀態：`OrderFilterSheetUITests.testDismissSearchKeyboard_篩選搜尋欄輸入後按return_收起鍵盤並保留文字` |
| `filterSearchClearTapped_搜尋隱藏已選類別_恢復組並保留選取與焦點` | 沒有接手 (部分) | 分組、收合與選取由 Kotlin `OrderListFilterTest.sheetCategoryGroupToggled_搜尋前後_只記錄非搜尋中的操作`、Kotlin `OrderListFilterTest.sheetSearchChanged_選取的類別被搜尋藏起來_清除後選取不變`、`OrderFilterSheetUITests.testFilterSearchClearTapped_清除搜尋_恢復被篩掉的類別並清空搜尋欄` 驗證；清除後搜尋欄仍有焦點沒有斷言，見「缺口的處理」第 7 項 |
| `filterSheetCategoryGroups_日期跨過結單界線_已收單組顯示全部類別` | 接手 | Kotlin `OrderListCategoryRulesTest.orderCategoryLists_日期跨過結單界線_全部歸入其他` |
| `filterSheetCategoryGroups_共用開團更新_讀取最新分組並保留展開` | 沒有接手 (部分) | 讀取最新分組由 Kotlin `OrderListFilterTest.receivingData_面板開著_分組更新暫存保留` 驗證；使用者手動收合的組在更新後維持收合沒有斷言，見「缺口的處理」第 5 項 |

### `OrderFilterFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `filterPendingDatePeriodSelected_選擇本月_保留已套用日期`、`filterPendingCategoryToggled_選擇美妝_保留已套用類別`、`filterPendingPaymentMethodSelected_選擇信用卡_保留已套用付款方式`、`filterApplyTapped_暫存三欄已變更_委派完整選擇` | 接手 | Kotlin `OrderListFilterTest.sheetApplyTapped_暫存修改_套用後才改變清單`、`OrderListViewStateTests.send_修改面板後取消_顯示暫存內容與捨棄確認` |
| `filterCancelTapped_沒有未套用變更_委派取消` | 接手 | Kotlin `OrderListFilterTest.sheetCancelTapped_沒有修改_直接關閉` |
| `filterCancelTapped_仍有暫存變更_呈現捨棄確認`、`destination_確認捨棄_還原暫存並委派取消`、`destination_繼續編輯_保留暫存選擇` | 接手 | Kotlin `OrderListFilterTest.sheetCancelTapped_有修改_詢問後才捨棄`、`OrderListViewStateTests.send_修改面板後取消_顯示暫存內容與捨棄確認`、`OrderFilterSheetUITests.testTapDiscardKeepEditing_篩選捨棄確認選繼續編輯_留在篩選畫面` |
| `destination_已套用三欄非預設_還原目前選擇` | 接手 | Kotlin `OrderListFilterTest.sheetCancelTapped_有修改_詢問後才捨棄`；捨棄時整個面板移除，已套用的條件從頭到尾沒有改過，不需要還原 |

### `OrderListFeatureCategoryPickerApplyTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `destination_類別選擇器加選美妝_不改背後清單篩選` | 接手 | Kotlin `OrderListFilterTest.pickerDoneTapped_暫存修改_套用完整集合`、`OrderListViewStateTests.send_類別選擇器_顯示暫存內容並在完成時套用` |
| `destination_完成兩項類別且日期付款並用_套用類別並關閉` | 接手 | Kotlin `OrderListFilterTest.pickerDoneTapped_暫存修改_套用完整集合`、Kotlin `OrderListDataTest.refiltered_全部條件同時套用_只保留完整符合`；日期、付款方式與狀態在完成後維持由 `OrdersRegularClearFiltersUITests.testClearFiltersTapped_有篩選條件_三項回到預設且狀態維持` 的前置檢查驗證 (只在寬版執行) |
| `destination_類別全部取消後完成_保留日期與付款方式` | 接手 | Kotlin `OrderListFilterTest.pickerDoneTapped_暫存修改_套用完整集合`；日期與付款方式維持由 `OrdersRegularClearFiltersUITests.testClearFiltersTapped_有篩選條件_三項回到預設且狀態維持` 的前置檢查驗證 (同一段程式，只在寬版執行) |
| `destination_完成時集合相同_只關閉選擇器且不委派` | 接手 | Kotlin `OrderListFilterTest.pickerDoneTapped_沒有修改_只關閉` |
| `destination_確認捨棄類別_保留已套用集合並關閉`、`destination_未變更類別而取消_保留集合並關閉` | 接手 | Kotlin `OrderListFilterTest.pickerCancelTapped_有修改_詢問後才捨棄`、Kotlin `OrderListFilterTest.pickerSearchChanged_搜尋與全部_只改暫存` |

### `OrderListFeatureCategoryPickerRootTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `launch_根功能刷新日期_同步類別選擇器並保留草稿` | 沒有接手 (部分) | 時間改變後重新整理由 Kotlin `OrderListStoreTest.events_跨月回到前景_送出排除的訂單` 驗證，暫存的類別保留由 Kotlin `OrderListFilterTest.receivingData_面板開著_分組更新暫存保留` 驗證；搜尋文字與收合狀態保留沒有斷言，見「缺口的處理」第 5 項 |
| `campaigns_根功能更新開團_類別選擇器引用讀到新值` | 沒有接手 (部分) | 開團改變後重新分組由 Kotlin `OrderListFilterTest.receivingData_面板開著_分組更新暫存保留`、Kotlin `OrderListCategoryRulesTest.orderCategoryLists_只有一組_不回傳空的另一組` 驗證；收合狀態保留沒有斷言，見「缺口的處理」第 5 項 |

### `OrderListFeatureCategoryPickerSyncTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `applyFilterNavigation_類別選擇器已開啟_同步基準並保留草稿` | 沒有接手 (部分) | 重新比較與暫存保留由 Kotlin `OrderListFilterTest.filtering_面板開著時清單改變_暫存不動並重新比較` 驗證，日期重設與付款方式保留由 Kotlin `OrderListFilterTest.customerOrdersRequested_有篩選_改成只看該客戶` 驗證；搜尋文字保留沒有斷言，見「缺口的處理」第 5 項 |
| `availableCategories_已選類別從資料消失_清單與選擇器均無可選類別` | 接手 | Kotlin `OrderListFilterTest.receivingData_已選類別消失_保留勾選直到清除`、Kotlin `OrderListFilterTest.receivingData_面板開著_分組更新暫存保留` |
| `categoryGroups_共用主檔更新_讀到新類別` | 接手 | Kotlin `OrderListFilterTest.receivingData_面板開著_分組更新暫存保留` |

### `OrderListFeatureCategoryPickerTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `categoryPickerTapped_日期脈絡為空_補注入時間並建立目的地` | 行為不再存在 | 開啟選擇器不再記錄時間：Store 建立時就讀時間與曆法，資料晚到時補上分組。由 Kotlin `OrderListStoreTest.send_開始後資料到齊_顯示內容`、Kotlin `OrderListFilterTest.receivingData_面板開著_分組更新暫存保留` 驗證 |
| `categoryPickerTapped_清單殘留搜尋文字_選擇器搜尋文字為空`、`categoryPickerTapped_篩選面板已開啟_切換為互斥類別目的地`、`categoryPickerTapped_前次草稿仍在_重建集合搜尋與展開` | 接手 | Kotlin `OrderListFilterTest.categoryPickerTapped_上次留有暫存_再次開啟重新建立` |
| `filterSheetTapped_類別選擇器已開啟_切換為互斥篩選目的地` | 沒有接手 (部分) | 關閉選擇器並開啟面板由 Kotlin `OrderListFilterTest.filterSheetTapped_有篩選_複製目前條件` 驗證；面板帶入已選類別沒有斷言，見「缺口的處理」第 1 項 |

### `OrderListFeatureClearFilterPresentationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `clearFiltersTapped_整合篩選已開啟_同步基準並保留草稿`、`clearFiltersTapped_類別選擇器已開啟_同步基準並保留草稿` | 沒有接手 (部分) | 重新比較與暫存保留由 Kotlin `OrderListFilterTest.filtering_面板開著時清單改變_暫存不動並重新比較`、Kotlin `OrderListFilterTest.filtersCleared_有篩選_保留搜尋與狀態` 驗證 (清除篩選與改變條件走同一個 `filtering`)；面板與選擇器的搜尋文字與收合狀態保留沒有斷言，見「缺口的處理」第 5 項 |
| `resolve_篩選觸發鈕摘要_使用各語言冒號` | 平台測試 | 格式化：`OrderListViewStateDisplayTextTests.unifiedFilterTitle_各種條件_使用各語言的冒號` |

### `OrderListFeatureClearFiltersTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `clearFiltersTapped_狀態搜尋與三項篩選並用_清除三項並保留狀態與搜尋`、`clearFiltersTapped_單項或混合條件啟用_還原預設並保留狀態與搜尋`、`clearFiltersTapped_清除後仍沒有相符訂單_保留狀態與搜尋且不委派` | 接手 | Kotlin `OrderListFilterTest.filtersCleared_有篩選_保留搜尋與狀態`、Kotlin `OrderListFilterTest.receivingData_已選類別消失_保留勾選直到清除`、`OrdersRegularClearFiltersUITests.testClearFiltersTapped_有篩選條件_三項回到預設且狀態維持` |
| `clearFiltersTapped_三項已是預設_保留狀態與搜尋且不委派` | 接手 | Kotlin `OrderListFilterTest.filtering_值沒有改變_不通知`、Kotlin `OrderListFilterTest.filtersCleared_有篩選_保留搜尋與狀態` |
| `clearFiltersTapped_類別變更後清除_顯示全部訂單且不委派`、`clearFiltersTapped_已選類別從資料消失_清空篩選並還原剩餘訂單` | 接手 | Kotlin `OrderListFilterTest.receivingData_已選類別消失_保留勾選直到清除` |

### `OrderListFeatureDatesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `datePeriodSelected_即時時間與記錄不同_依記錄日期篩選` | 接手 | Kotlin `OrderListStoreTest.events_跨月回到前景_送出排除的訂單` (時鐘已到下個月時選本月，仍列出記錄時間那個月的訂單) |
| `refreshDateContext_跨午夜_日期標題由今天改為昨天` | 接手 | Kotlin `OrderListDataTest.receivingData_跨午夜_今天改為昨天`；標題文字由 `OrderDateSectionTitleFormatStyleTests.format_各種標題內容_依語言顯示` 驗證 |
| `refreshDateContext_時區不同_同一日訂單合併成一個區段` | 接手 | Kotlin `OrderListDataTest.receivingData_時區改變_併成同一個區段` |
| `listSnapshot_沒有日期脈絡_回傳空清單與空區段` | 行為不再存在 | 沒有時間時不會整理資料，狀態裡本來就沒有列，不需要另外判斷。初始狀態由 `OrderListStoreFactoryTests.make_共用資料庫_初始狀態是載入中` 驗證 |
| `dateSections_篩選無結果_回傳空區段` | 接手 | Kotlin `OrderListDataTest.sections_沒有列出訂單_沒有區段` |

### `OrderListFeatureDestinationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `filterSheetTapped_日期脈絡為空_補上注入時間並傳給面板` | 行為不再存在 | 開啟面板不再記錄時間：Store 建立時就讀時間與曆法，面板沒有自己的一份。由 Kotlin `OrderListStoreTest.send_開始後資料到齊_顯示內容`、Kotlin `OrderListFilterTest.receivingData_面板開著_分組更新暫存保留` 驗證 |
| `launch_根功能刷新日期_同步面板且保留暫存` | 沒有接手 (部分) | 時間改變後重新整理由 Kotlin `OrderListStoreTest.events_跨月回到前景_送出排除的訂單` 驗證，暫存的類別保留由 Kotlin `OrderListFilterTest.receivingData_面板開著_分組更新暫存保留` 驗證；搜尋文字保留沒有斷言，見「缺口的處理」第 5 項 |
| `applyFilterNavigation_面板已開啟_同步比較基準並保留草稿` | 接手 | Kotlin `OrderListFilterTest.filtering_面板開著時清單改變_暫存不動並重新比較`、Kotlin `OrderListFilterTest.customerOrdersRequested_有篩選_改成只看該客戶` |
| `campaigns_根功能更新開團_已開啟面板引用讀到新值` | 接手 | Kotlin `OrderListFilterTest.receivingData_面板開著_分組更新暫存保留` |

### `OrderListFeatureFilterCriteriaTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `filteredOrders_沒有篩選與空白搜尋_保留輸入順序` | 接手 | Kotlin `OrderListDataTest.refiltered_沒有篩選與空白搜尋_保留帳本順序` |
| `filteredOrders_所有狀態篩選_僅保留指定狀態` | 接手 | Kotlin `OrderListDataTest.refiltered_各個狀態_只保留同狀態` |
| `filteredOrders_類別篩選_只保留精確符合者`、`filteredOrders_付款方式篩選_只保留精確符合者`、`filteredOrders_類別與付款方式組合_只保留精確符合者` | 接手 | Kotlin `OrderListDataTest.refiltered_類別與付款方式_大小寫不同不符合` |
| `filteredOrders_搜尋既有欄位與非搜尋欄位_只回傳符合者` | 接手 | Kotlin `OrderListDataTest.refiltered_搜尋各欄位_只符合可搜尋的欄位` |
| `filteredOrders_日期區間端點_包含起點排除終點` | 接手 | Kotlin `OrderListDataTest.refiltered_日期區間端點_包含起點排除終點`、Kotlin `OrderListDataTest.refiltered_週一起算_本週從週一開始`、Kotlin `OrderListDataTest.refiltered_台北時區的本月_以台北月初起算` |
| `filteredOrders_多類別與狀態範例_回傳所有條件相符訂單` | 接手 | Kotlin `OrderListDataTest.refiltered_多類別與狀態_取交集` |
| `filteredOrders_多類別結合全部篩選_只保留完整相符訂單` | 接手 | Kotlin `OrderListDataTest.refiltered_全部條件同時套用_只保留完整符合` |

### `OrderListFeatureFilterDelegatesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `destination_套用多類別_只列出符合的訂單` | 接手 | Kotlin `OrderListFilterTest.sheetApplyTapped_暫存修改_套用後才改變清單`、Kotlin `OrderListDataTest.refiltered_多類別與狀態_取交集` |
| `destination_多類別集合相同_關閉且保留類別` | 沒有接手 (部分) | 沒有修改就套用只會關閉由 Kotlin `OrderListFilterTest.sheetApplyTapped_沒有修改_只關閉` 驗證，但那裡沒有已選的類別；已選類別時開啟再套用仍保留沒有斷言，見「缺口的處理」第 1 項 |
| `destination_套用三欄篩選_保留狀態搜尋並關閉目的地` | 沒有接手 (部分) | 三欄套用並關閉由 Kotlin `OrderListFilterTest.sheetApplyTapped_暫存修改_套用後才改變清單` 驗證；狀態與搜尋文字保留沒有斷言，見「缺口的處理」第 4 項 |
| `datePeriodSelected_篩選面板開啟中_同步子層已套用值` | 接手 | Kotlin `OrderListFilterTest.filtering_面板開著時清單改變_暫存不動並重新比較` |
| `applyFilterNavigation_篩選面板開啟中_同步子層並保留付款方式` | 接手 | Kotlin `OrderListFilterTest.customerOrdersRequested_有篩選_改成只看該客戶`、Kotlin `OrderListFilterTest.categoryOrdersRequested_有搜尋_改成只看該類別`、Kotlin `OrderListFilterTest.filtering_面板開著時清單改變_暫存不動並重新比較` |

### `OrderListFeatureFilterLabelsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `categoryFilterTitle_各種選取集合_顯示對應標題` | 改名 | `OrderListViewStateDisplayTextTests.categoryFilterTitle_各種選取項數_顯示對應標題` (案例與預期文字相同) |
| `paymentMethodFilterTitle_各種付款方式與語言_顯示對應標題` | 改名 | `OrderListViewStateDisplayTextTests.paymentMethodFilterTitle_各種付款方式_顯示對應標題` (原本的案例都在，預期文字相同) |
| `hasCategoryFilter_未選類別_回傳否`、`hasCategoryFilter_已選類別_回傳是`、`hasPaymentMethodFilter_未選付款方式_回傳否`、`hasPaymentMethodFilter_已選付款方式_回傳是` | 平台測試 | 畫面值的判斷留在 Swift：`OrderListViewStatePresentationTests.hasFilter_各種條件_各自判斷有沒有套用` |
| `hasAvailableCategories_主檔與訂單類別組合_依是否有非空白類別回傳` | 接手 | Kotlin `OrderListDataTest.options_主檔與訂單都沒有類別_不顯示類別入口`、`OrderListViewStateTests.init_讀到訂單_列出篩選與批次的選項`、`OrderListViewStateTests.init_沒有訂單_沒有區段與類別入口` |

### `OrderListFeatureFilterPendingTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `destination_調整待確認日期_不改已提交值`、`destination_調整待確認類別_不改已提交值`、`destination_調整待確認付款方式_不改已提交值` | 接手 | Kotlin `OrderListFilterTest.sheetApplyTapped_暫存修改_套用後才改變清單`、`OrderListViewStateTests.send_修改面板後取消_顯示暫存內容與捨棄確認` |
| `destination_輸入篩選搜尋文字_只過濾分類且保留完整付款方式` | 接手 | Kotlin `OrderListFilterTest.sheetSearchChanged_選取的類別被搜尋藏起來_清除後選取不變`、Kotlin `OrderListCategoryRulesTest.displayCategoryGroups_寫法不同的搜尋_仍然符合`、Kotlin `OrderListDataTest.availablePaymentMethods_主檔與訂單_合併後排序`；付款方式清單只在資料改變時整理一次，面板的搜尋文字不參與計算 |

### `OrderListFeatureFilterSheetTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `destination_關閉篩選面板_清除子層狀態` | 接手 | Kotlin `OrderListFilterTest.sheetCancelTapped_有修改_詢問後才捨棄` (下滑關閉的 `SheetDismissed`) |
| `destination_關閉類別選擇器_清除子層狀態` | 接手 | Kotlin `OrderListFilterTest.pickerSearchChanged_搜尋與全部_只改暫存` (下滑關閉的 `PickerDismissed`) |
| `filterSheetTapped_開啟篩選面板_複製已提交篩選值` | 沒有接手 (部分) | 付款方式由 Kotlin `OrderListFilterTest.filterSheetTapped_有篩選_複製目前條件` 驗證，日期由 `OrderListViewStateTests.send_開啟篩選面板_帶入條件與類別分組` 驗證，重新開啟時清空搜尋由 Kotlin `OrderListFilterTest.categoryPickerTapped_上次留有暫存_再次開啟重新建立`、Kotlin `OrderListFilterTest.sheetCategoryGroupToggled_搜尋前後_只記錄非搜尋中的操作` 驗證；帶入已選類別沒有斷言，見「缺口的處理」第 1 項 |
| `destination_待確認篩選三項都變更_提交完整條件並只列出命中訂單` | 接手 | Kotlin `OrderListFilterTest.sheetApplyTapped_暫存修改_套用後才改變清單`、Kotlin `OrderListDataTest.refiltered_全部條件同時套用_只保留完整符合` |
| `destination_待確認篩選只改類別_只提交類別並關閉面板` | 接手 | Kotlin `OrderListFilterTest.sheetApplyTapped_暫存修改_套用後才改變清單`、Kotlin `OrderListFilterTest.sheetSearchChanged_選取的類別被搜尋藏起來_清除後選取不變`；摘要由 `OrderListViewStateDisplayTextTests.filterSummary_各種條件_翻譯固定詞並保留原文`、`OrderListViewStateDisplayTextTests.unifiedFilterTitle_各種條件_使用各語言的冒號` 驗證 |
| `destination_待確認篩選沒有變更_關閉面板且保留原值` | 沒有接手 (部分) | 沒有修改就套用只會關閉由 Kotlin `OrderListFilterTest.sheetApplyTapped_沒有修改_只關閉` 驗證，但那裡沒有已選的類別；已選類別時開啟再套用仍保留沒有斷言，見「缺口的處理」第 1 項 |
| `destination_待確認篩選有變更_呈現捨棄確認`、`destination_確認捨棄待確認篩選_還原並關閉面板` | 接手 | Kotlin `OrderListFilterTest.sheetCancelTapped_有修改_詢問後才捨棄`、`OrderListViewStateTests.send_修改面板後取消_顯示暫存內容與捨棄確認` |
| `destination_待確認篩選沒有變更_直接關閉面板` | 沒有接手 (部分) | 沒有修改就取消會直接關閉由 Kotlin `OrderListFilterTest.sheetCancelTapped_沒有修改_直接關閉` 驗證，但那裡沒有已選的類別；已選類別時開啟再取消不詢問沒有斷言，見「缺口的處理」第 1 項 |

### `OrderListFeatureFilterSummaryTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `filterSummary_範例表各種組合_顯示摘要與啟用狀態` | 平台測試 | 格式化：`OrderListViewStateDisplayTextTests.filterSummary_各種條件_翻譯固定詞並保留原文`；有沒有套用篩選由 Kotlin `OrderListFilterTest.hasActiveFilters_各個條件_只看日期類別與付款方式` 驗證 |
| `filterSummary_已套用多個類別_顯示本地化數量` | 平台測試 | 格式化：`OrderListViewStateDisplayTextTests.filterSummary_各種條件_翻譯固定詞並保留原文` |

同一個檔案另有不在清單裡的 `filterSummary_已套用各種篩選_本地化固定詞並保留原文`，也由 `OrderListViewStateDisplayTextTests.filterSummary_各種條件_翻譯固定詞並保留原文` 以相同的案例接手。

### `OrderListFeatureFilteredOrdersTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `filteredOrders_狀態篩選_只回傳相符狀態的訂單` | 接手 | Kotlin `OrderListDataTest.refiltered_各個狀態_只保留同狀態` |
| `filteredOrders_日期篩選_只回傳本月的訂單` | 接手 | Kotlin `OrderListDataTest.refiltered_日期區間端點_包含起點排除終點` |
| `filteredOrders_類別篩選_只回傳相符類別的訂單` | 接手 | Kotlin `OrderListDataTest.refiltered_多類別與狀態_取交集` |
| `filteredOrders_付款方式篩選_只回傳相符付款方式的訂單` | 接手 | Kotlin `OrderListDataTest.refiltered_類別與付款方式_大小寫不同不符合` |

### `OrderListFeatureFiltersTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `searchTextChanged_多組查詢_只列出符合的訂單` | 接手 | Kotlin `OrderListDataTest.refiltered_搜尋各欄位_只符合可搜尋的欄位`、Kotlin `OrderListFilterTest.filtering_條件改變_重新挑選並通知`、`OrderListViewStateTests.send_改變篩選_顯示條件與符合的訂單` |
| `statusFilterSelected_集運中狀態_只列出相符訂單` | 接手 | Kotlin `OrderListDataTest.refiltered_各個狀態_只保留同狀態`、Kotlin `OrderListFilterTest.filtering_條件改變_重新挑選並通知` |
| `destination_清除分類篩選_列出全部訂單` | 接手 | Kotlin `OrderListFilterTest.pickerDoneTapped_暫存修改_套用完整集合` |
| `destination_分類與狀態篩選並用_只列出同時符合的訂單`、`destination_訂單含多個分類_符合任一類別只列出命中訂單` | 接手 | Kotlin `OrderListDataTest.refiltered_多類別與狀態_取交集` |
| `paymentMethodFilterSelected_清除付款方式篩選_列出全部訂單` | 接手 | Kotlin `OrderListFilterTest.sheetClearTapped_暫存有值_只清暫存`、Kotlin `OrderListDataTest.refiltered_類別與付款方式_大小寫不同不符合` |
| `paymentMethodFilterSelected_分類與付款方式篩選並用_只列出同時符合的訂單` | 接手 | Kotlin `OrderListDataTest.refiltered_全部條件同時套用_只保留完整符合`、Kotlin `OrderListDataTest.refiltered_類別與付款方式_大小寫不同不符合` |

### `OrderListFeaturePresentationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `listSnapshot_類別篩選_保留相符訂單的來源順序` | 接手 | Kotlin `OrderListDataTest.refiltered_沒有篩選與空白搜尋_保留帳本順序`、Kotlin `OrderListDataTest.refiltered_多類別與狀態_取交集` |
| `listSnapshot_尚無日期脈絡_回傳空識別值` | 行為不再存在 | 沒有時間時不會整理資料，狀態裡本來就沒有列，不需要另外判斷。初始狀態由 `OrderListStoreFactoryTests.make_共用資料庫_初始狀態是載入中` 驗證 |
| `listSnapshot_篩選無結果_回傳否` | 沒有接手 (部分) | 至少列出一筆才算全選由 Kotlin `OrderListStoreTest.send_沒有訂單時全選_不是全部勾選` 驗證；已勾選訂單後把清單篩到沒有結果，重新判斷全選沒有斷言，見「缺口的處理」第 10 項 |
| `listSnapshot_清單為空_回傳否` | 接手 | Kotlin `OrderListStoreTest.send_沒有訂單時全選_不是全部勾選` |
| `listSnapshot_僅勾選部分結果_回傳否`、`listSnapshot_勾選全部相符結果_回傳是`、`listSnapshot_另含篩選外勾選_回傳是` | 接手 | Kotlin `OrderListStoreTest.send_多選操作_維持勾選與全選判斷`、`OrderListViewStateTests.send_多選操作_顯示勾選的訂單` |

### `OrderListFeatureSelectionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `selectionModeToggled_多選中已勾選訂單_離開並清空勾選`、`orderSelectionToggled_未勾選訂單_加入勾選`、`selectionModeToggled_未在多選_進入多選`、`orderSelectionToggled_已勾選訂單_取消勾選`、`clearSelectionTapped_已勾選多筆_清空勾選並留在多選`、`selectAllTapped_多選中_勾選全部篩選後訂單`、`selectAllTapped_狀態篩選中_只勾選相符狀態的訂單` | 接手 | Kotlin `OrderListStoreTest.send_多選操作_維持勾選與全選判斷`、`OrderListViewStateTests.send_多選操作_顯示勾選的訂單` |
| `batchStatusChanged_目標狀態為已合併_不寫入並維持選取`、`batchStatusChanged_狀態沒有變更_退出並清空選取` | 接手 | Kotlin `OrderListStoreTest.send_批次沒有要改的訂單_不寫入` |
| `batchTargetStatuses_批次狀態清單_保留順序並排除已合併` | 接手 | Kotlin `OrderListFilterTest.statusOptions_固定清單_排除不可選的狀態`、`OrderListViewStateTests.init_讀到訂單_列出篩選與批次的選項` |
| `batchStatusChanged_混合狀態與選取_只請求實際變更` | 接手 | Kotlin `OrderListStoreTest.send_批次改狀態_只寫狀態不同的訂單` (略過狀態相同的)、`OrderListStoreFactoryTests.send_批次改狀態_只改勾選的訂單` (不動沒有勾選的) |

### `OrderListFeatureSnapshotTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `listSnapshot_各種勾選集合_保留篩選內容順序與全選狀態` | 接手 | Kotlin `OrderListStoreTest.send_多選操作_維持勾選與全選判斷`、Kotlin `OrderListDataTest.refiltered_沒有篩選與空白搜尋_保留帳本順序`、`OrderListViewStateTests.send_多選操作_顯示勾選的訂單` |
| `listSnapshot_取得後篩選改變_保留舊快照並回傳新結果` | 沒有接手 (部分) | 不再另外取得快照，舊的狀態是不可變的值，不會跟著變；篩選改變後列出新結果由 Kotlin `OrderListFilterTest.filtering_條件改變_重新挑選並通知` 驗證；篩選改變後重新判斷是不是全選沒有斷言，見「缺口的處理」第 10 項 |

### `OrderListFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `task_各種已載入旗標_記錄日期並委派載入` | 接手 | Kotlin `OrderListStoreTest.send_開始後資料到齊_顯示內容`；不再委派載入，Store 自己訂閱訂單、開團與主檔 |
| `retryTapped_已有日期記錄_更新日期並委派載入` | 接手 | Kotlin `OrderListStoreTest.send_第一次讀取失敗後重試_重新讀取` |
| `newOrderTapped_點擊新增_委派新增請求`、`editOrderTapped_點擊編輯_委派編輯請求`、`mergeOrderTapped_點擊合併_委派合併請求` | 接手 | Kotlin `OrderListStoreTest.send_開啟表單與合併_送出目的地`、`OrderListStoreFactoryTests.send_新增編輯與合併_交出目的地` |
| `deleteOrderTapped_點擊刪除_委派刪除請求` | 接手 | Kotlin `OrderListStoreTest.send_確認刪除_刪除一次並通知`、`OrderListStoreFactoryTests.send_確認刪除_移除訂單並通知父層` |
| `aiSummaryTapped_點擊摘要_委派摘要請求` | 接手 | Kotlin `OrderListStoreTest.send_摘要已啟用_送出提示`、Kotlin `OrderListStoreTest.send_摘要未啟用_提示並可前往設定` |

### `OrderStatusTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `orderBrowsingCases_狀態篩選_包含已合併` | 接手 | 篩選列的狀態改由共用模組提供：Kotlin `OrderListFilterTest.statusOptions_固定清單_排除不可選的狀態` (只排除已取消，所以包含已合併)、`OrderListViewStateTests.init_讀到訂單_列出篩選與批次的選項` |

### `OrdersFeatureFilterPathTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `list_篩選後仍含目的地_保留017與詳情` | 平台測試 | 導覽留在平台：`OrdersCoordinatorDetailTests.receive_篩選後仍列出_保留詳情`、`OrdersAdaptiveLayoutUITests.testSearchTextChanged_並排已選取後搜尋命中與排除_命中保留選取且排除後清空` |
| `list_篩選後排除目的地_清空路徑` | 平台測試 | 導覽留在平台：`OrdersCoordinatorDetailTests.receive_篩選排除詳情的訂單_延後才收合`、`OrdersNavigationUITests.testClearFiltersTapped_類別篩選已排除詳情_清除後不自動選取訂單` |
| `list_篩選後結果為空_清空路徑` | 平台測試 | 導覽留在平台：`OrdersCoordinatorDetailTests.receive_篩選排除詳情的訂單_延後才收合`、`OrdersNavigationUITests.testSearchTextChanged_搜尋排除詳情後恢復結果_清除path且不自動選取` |
| `list_無目的地篩選後有結果_維持未選取` | 平台測試 | 導覽留在平台：`OrdersNavigationUITests.testSearchTextChanged_搜尋排除詳情後恢復結果_清除path且不自動選取`、`OrdersNavigationUITests.testClearFiltersTapped_類別篩選已排除詳情_清除後不自動選取訂單` |
| `list_三項待確認皆變更_目的地符合最終條件保留詳情` | 平台測試 | 導覽留在平台：`OrdersCoordinatorDetailTests.receive_篩選後仍列出_保留詳情`；套用面板只通知一次條件改變由 Kotlin `OrderListFilterTest.sheetApplyTapped_暫存修改_套用後才改變清單` 驗證 |
| `list_三項待確認皆變更_目的地不符最終條件清空路徑` | 平台測試 | 導覽留在平台：`OrdersCoordinatorDetailTests.receive_篩選排除詳情的訂單_延後才收合`；套用面板只通知一次條件改變由 Kotlin `OrderListFilterTest.sheetApplyTapped_暫存修改_套用後才改變清單` 驗證 |
| `list_三項待確認皆變更_無目的地維持未選取` | 平台測試 | 導覽留在平台：`OrdersCoordinatorDetailTests.showOrders_沒有開啟詳情_不自動開啟`、`OrdersNavigationUITests.testClearFiltersTapped_類別篩選已排除詳情_清除後不自動選取訂單`；套用面板只通知一次條件改變由 Kotlin `OrderListFilterTest.sheetApplyTapped_暫存修改_套用後才改變清單` 驗證 |

### `OrdersFeatureFilterSheetPerformanceTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `testFilterSheetCategoryGroups_小規模千筆訂單_耗時未超過退化門檻`、`testFilterSheetCategoryGroups_大規模萬筆訂單_耗時未超過退化門檻` | 沒有接手 | 分組的耗時不再量測，見「缺口的處理」第 8 項 |

### `OrdersListQueryTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `mergedCategories_主檔與訂單類別組合_依規則合併去重` | 沒有接手 (部分) | 合併、去除訂單類別的空白與去重由 Kotlin `OrderListDataTest.mergedCategories_主檔與訂單_合併去重` 驗證；主檔名稱帶空白時原樣保留沒有斷言，見「缺口的處理」第 9 項 |

### `OrdersSearchCancellationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `searchTextChanged_取消搜尋_清空查詢並恢復完整清單` | 接手 | `OrderListViewStateTests.send_搜尋後清空_區段與列的內容不變` |
| `searchTextChanged_取消搜尋且有類別篩選_保留其他篩選` | 沒有接手 (部分) | 清空搜尋由 `OrderListViewStateTests.send_搜尋後清空_區段與列的內容不變` 驗證；已選類別維持沒有斷言，見「缺口的處理」第 4 項 |

### 缺口的處理

| 項次 | 行為 | 處理 | 測試或理由 |
| --- | --- | --- | --- |
| 1 | 開啟篩選面板時帶入已選的類別 | 補測試 | 加進 Kotlin `OrderListFilterTest.filterSheetTapped_有篩選_複製目前條件` |
| 2 | 類別搜尋文字的頭尾空白不影響比對 | 補測試 | 加進 Kotlin `OrderListCategoryRulesTest.displayCategoryGroups_寫法不同的搜尋_仍然符合` |
| 3 | 依已選類別決定已收單要不要展開 | 補測試 | Kotlin `OrderListFilterTest.openingSheets_已選其他分組的類別_兩組都展開`；另加兩個例子到 Kotlin `OrderListCategoryRulesTest.initialExpandedKinds_依分組與勾選_決定展開` |
| 4 | 只改一項條件時保留其他條件 | 補測試 | 加進 Kotlin `OrderListFilterTest` 的 `sheetApplyTapped_暫存修改_套用後才改變清單`、`categoryOrdersRequested_有搜尋_改成只看該類別` 與 `sheetClearTapped_暫存有值_只清暫存` |
| 5 | 面板開著時資料或條件改變，保留收合與搜尋文字 | 補測試 | Kotlin `OrderListFilterTest.receivingData_收合並搜尋中_保留收合與搜尋文字` |
| 6 | 收合或展開一組時不影響另一組 | 補測試 | Kotlin `OrderListFilterTest.openingSheets_已選其他分組的類別_兩組都展開` |
| 7 | 清除搜尋文字後搜尋欄仍有焦點 | 接受 | 沒有改動資料，再點一次搜尋欄就能繼續 |
| 8 | 大量訂單時類別分組的耗時 | 接受 | 分組只在資料改變時於背景計算一次，輸入與勾選不再走過訂單 |
| 9 | 主檔名稱帶頭尾空白時原樣保留 | 接受 | 主檔寫入時已去空白，只有舊資料會遇到，而且只影響顯示 |
| 10 | 多選時條件改變，重新判斷是不是全選 | 補測試 | Kotlin `OrderListFilterTest.filtering_多選中改變條件_重新判斷全選` |
| 11 | 搜尋文字只有空白時仍能收合與展開 | 補測試 | 加進 Kotlin `OrderListFilterTest` 的 `sheetCategoryGroupToggled_搜尋前後_只記錄非搜尋中的操作` 與 `pickerCategoryGroupToggled_搜尋前後_只記錄非搜尋中的操作` |

## 第 3 組：訂單詳情、合併與清單寫入

Kotlin 的 `OrderMutationParityTest` 在建置時由對照檔產生，原始碼裡沒有這個檔案。

### `OrderDetailFeatureCostTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `costComponents_含三種運費與兩筆費用_依明細列出各區塊與色調`、`costComponents_三種運費皆非零_列出商品成本與三種運費` | 接手 | Kotlin `OrderDetailDataTest.toDetailData_三種運費與兩筆費用_依順序列出成本項目`、`OrderDetailCostComponentTests.init_共用模組的每個種類_逐一對映`、`OrderDetailCostComponentTests.tone_四個費用項目_依位置輪流使用色調`、`OrderDetailCostComponentTests.title_不同語言_只翻譯固定項目` |
| `costComponents_四個費用項目_依名稱順序輪流使用橘藍綠紫再橘` | 接手 | Kotlin `OrderDetailDataTest.toDetailData_四個費用項目_依名稱順序給位置`、`OrderDetailCostComponentTests.tone_四個費用項目_依位置輪流使用色調` |
| `costComponents_費用項目與國際運費同名_兩塊都在且識別與色調各自獨立` | 接手 | Kotlin `OrderDetailDataTest.toDetailData_費用與國際運費同名_兩項都在`、`OrderDetailCostComponentTests.init_費用與國際運費同名_識別與色調各自獨立` |
| `costComponents_費用名稱等於catalogKey_標題原樣顯示不查翻譯` | 接手 | Kotlin `OrderDetailDataTest.toDetailData_費用名稱等於翻譯鍵_原樣帶出`、`OrderDetailCostComponentTests.title_不同語言_只翻譯固定項目` |
| `costComponents_非正值項目_全部篩掉` | 沒有接手 | Kotlin `OrderDetailDataTest.toDetailData_非正值項目_不列出` 的案例總成本不是正值，整段成本拆解都不存在，沒有測到逐項篩選。見「缺口的處理」第 7 項 |
| `costComponents_零值與極小正值混合_只保留正值` | 接手 | Kotlin `OrderDetailDataTest.toDetailData_零與極小正值混合_只留正值` |
| `costComponentTitle_不同語言_解析既有成本翻譯` | 接手 | `OrderDetailCostComponentTests.title_不同語言_只翻譯固定項目` |

### `OrderDetailFeatureDisplayTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `orderSourceText_來源有前後空白_去除空白` | 接手 | Kotlin `OrderDetailDataTest.toDetailData_訂單來源有前後空白_去除空白` |
| `orderSourceText_來源只有空白_顯示空狀態` | 接手 | Kotlin `OrderDetailDataTest.toDetailData_訂單來源只有空白_沒有來源`、`OrderDetailViewStateTests.displayText_有無內容_串接或顯示空狀態` |
| `categoriesText_類別含空白與空值_串接有效類別`、`campaignNamesText_開團含空白與空值_串接有效名稱` | 接手 | Kotlin `OrderDetailDataTest.toDetailData_名稱含空白與空值_只留有效名稱`、`OrderDetailViewStateTests.displayText_有無內容_串接或顯示空狀態` |
| `categoriesText_沒有有效類別_顯示空狀態`、`campaignNamesText_沒有有效開團_回傳nil` | 接手 | Kotlin `OrderDetailDataTest.toDetailData_名稱全是空白_是空清單`、`OrderDetailViewStateTests.displayText_有無內容_串接或顯示空狀態` |
| `hasNotes_只有空白備註_回傳假` | 接手 | Kotlin `OrderDetailDataTest.toDetailData_備註只有空白_沒有備註` |
| `hasNotes_有內容備註_回傳真` | 接手 | Kotlin `OrderDetailDataTest.toDetailData_備註有內容_原樣顯示` |
| `hasCardlessAdjustments_無卡折抵與補款皆為零_回傳假` | 接手 | Kotlin `OrderDetailDataTest.toDetailData_無卡金額皆為零_沒有無卡明細` |
| `hasCardlessAdjustments_有無卡折抵金額_回傳真`、`hasCardlessAdjustments_只有無卡補款金額_回傳真` | 接手 | Kotlin `OrderDetailDataTest.toDetailData_只有一種無卡金額_有無卡明細` |
| `hasCostBreakdown_總成本為零_回傳假`、`hasCostBreakdown_總成本為正_回傳真` | 接手 | Kotlin `OrderDetailDataTest.toDetailData_總成本為零或正值_決定有沒有成本拆解` |
| `hasCardlessAdjustments_訂單不存在_回傳假`、`hasCostBreakdown_訂單不存在_回傳假`、`orderSourceText_訂單不存在_顯示空狀態` | 行為不再存在 | 詳情的欄位只從讀到的訂單算出，沒有訂單時沒有內容可以判斷。訂單不在時詳情自己要求關閉：Kotlin `OrderDetailStoreTest.results_訂單已經不在_只要求關閉一次`、`OrderDetailViewStateTests.init_還沒有內容_分辨載入中與失敗` |

### `OrderDetailFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `selectableStatuses_一般訂單_排除已合併`、`selectableStatuses_已合併訂單_保留全部狀態` | 接手 | Kotlin `OrderDetailDataTest.toDetailData_狀態選項_只有已合併訂單含已合併` |
| `canMerge_不同訂單狀態_依規則提供資格` | 接手 | Kotlin `OrderDetailDataTest.toDetailData_已合併或已取消_不提供合併` |
| `costComponents_含三筆費用_提供七項金額與色調` | 接手 | Kotlin `OrderDetailDataTest.toDetailData_三筆費用_算出七項金額`、`OrderDetailCostComponentTests.tone_四個費用項目_依位置輪流使用色調` |
| `order_共用訂單更新_立即讀取新值` | 接手 | Kotlin `OrderDetailStoreTest.results_訂單改變_換成新的內容` |
| `order_找不到訂單_清空內容與選項` | 接手 | Kotlin `OrderDetailStoreTest.results_訂單已經不在_只要求關閉一次`、Kotlin `OrderDetailStoreTest.send_還沒有內容時操作_沒有作用` |
| `statusChanged_選擇已到貨_委派狀態請求` | 接手 | Kotlin `OrderDetailStoreTest.send_選擇新狀態_寫入並顯示結果`、`OrderDetailStoreFactoryTests.send_選擇新狀態_寫入並更新詳情`。詳情自己寫入，不再委派 |
| `editTapped_點擊編輯_委派編輯請求`、`mergeTapped_點擊合併_委派合併請求` | 接手 | Kotlin `OrderDetailStoreTest.send_編輯與合併_要求開啟畫面`、`OrderDetailStoreFactoryTests.send_編輯與合併_交出目的地而且不寫入訂單` |
| `deleteTapped_點擊刪除_委派刪除請求` | 接手 | Kotlin `OrderDetailStoreTest.send_確認刪除_刪除並要求關閉`、Kotlin `OrderDetailStoreTest.send_放棄刪除_不寫入`。詳情自己確認並刪除，不再委派 |

### `OrderMarginFormatStyleTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `orderMargin_收款為零_顯示佔位符號` | 接手 | Kotlin `OrderDetailDataTest.toDetailData_沒有收款_沒有毛利率`、`OptionalPlaceholderFormatStyleTests.optionalPlaceholder_毛利率與各語言_顯示一位小數百分比` |
| `orderMargin_正收款與各地區_顯示一位小數百分比` | 接手 | Kotlin `OrderDetailDataTest.toDetailData_有收款與成本_算出摘要`、`OptionalPlaceholderFormatStyleTests.optionalPlaceholder_毛利率與各語言_顯示一位小數百分比`。畫面自己寫小數位數，由 `SnapshotOrderDetailTests.orderDetailView_不同外觀與字級_各區段都看得到` 的基準圖保護 |
| `orderMargin_舊訂單收款為負_顯示佔位符號` | 沒有接手 | 目前只測收款為零，沒有測收款為負。見「缺口的處理」第 1 項 |

### `OrderMergeFeatureCandidateSelectionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `candidateTapped_合併照片未超過上限_直接送出完成委派` | 接手 | Kotlin `OrderMergeStoreTest.send_照片未超過上限_直接完成`、`OrderMergeStoreFactoryTests.send_照片沒有超過上限_直接交出全部照片` |
| `candidateTapped_合併照片超過上限_進入挑選步驟` | 接手 | Kotlin `OrderMergeStoreTest.send_照片超過上限_挑選後依順序保留`、`OrderMergeStoreFactoryTests.send_照片超過上限_挑選後交出保留的照片` |
| `candidateTapped_選定候選訂單_依編號讀取雙方照片` | 接手 | Kotlin `OrderMergeStoreTest.send_照片未超過上限_直接完成`、Kotlin `OrderMergeStoreTest.send_選取候選_依序完成` |
| `candidateTapped_載入照片失敗_顯示通知並停留候選步驟` | 接手 | Kotlin `OrderMergeStoreTest.send_來源訂單讀取失敗_說明後可以重試`、`OrderMergeNoticeTests.message_每個通知_說明不能繼續的原因`。選取時只讀訂單上的照片雜湊，不讀照片檔，所以失敗的是訂單讀取 |

### `OrderMergeFeaturePhotoSelectionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `backToCandidatesTapped_返回候選步驟_清除照片暫存` | 接手 | Kotlin `OrderMergeStoreTest.send_返回候選清單_清掉挑選`、`OrderMergeStoreFactoryTests.send_返回後取消_回到候選清單並要求關閉` |
| `photoToggled_已達保留照片上限_忽略新增選取` | 接手 | Kotlin `OrderMergeStoreTest.send_照片超過上限_挑選後依順序保留`、`OrderMergeStoreFactoryTests.send_照片超過上限_挑選後交出保留的照片` |
| `photoToggled_已勾選照片_取消勾選`、`photoToggled_未達上限_加入勾選` | 接手 | Kotlin `OrderMergeStoreTest.send_切換照片_更新勾選` |
| `photoStepConfirmTapped_確認保留照片_依索引順序送出委派` | 接手 | Kotlin `OrderMergeStoreTest.send_照片超過上限_挑選後依順序保留`、`OrderMergeStoreFactoryTests.send_照片超過上限_挑選後交出保留的照片` |

### `OrderMergeFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `candidates_各種資格組合_只回傳符合資格訂單` | 接手 | Kotlin `OrderMergeCandidateRulesTest.buildOrderMergeBoard_各種訂單_只列出可合併的`、Kotlin `OrderStatusRulesTest.canMerge_所有訂單狀態_僅取消與已合併不可合併` (已送達也可以合併) |
| `binding_輸入搜尋文字_即時篩選候選訂單` | 接手 | Kotlin `OrderMergeCandidateRulesTest.sections_搜尋不同欄位_只留符合的列`、Kotlin `OrderMergeStoreTest.send_輸入搜尋文字_篩選既有的列`、`OrderMergeStoreFactoryTests.binding_輸入搜尋文字_只留下符合的訂單` |
| `candidateSections_多日期候選訂單_依日期分組並新到舊排序` | 接手 | Kotlin `OrderMergeCandidateRulesTest.sections_兩個日期_由新到舊分組`、`OrderDateSectionTitleFormatStyleTests.format_各種標題內容_依語言顯示` |
| `candidateSections_輸入搜尋文字_只分組符合候選項目` | 接手 | Kotlin `OrderMergeCandidateRulesTest.sections_搜尋後分組_沒有符合的日期不出現` |
| `candidateSections_日期脈絡為東十四區午夜_分成今天昨天與更早` | 接手 | Kotlin `OrderMergeCandidateRulesTest.sections_時區跨午夜_依當地日期分組` |
| `candidateFilterNotice_最後一個區段_附上篩選說明`、`candidateFilterNotice_非最後一個區段_不附上篩選說明` | 接手 | Kotlin `OrderMergeCandidateRulesTest.sections_多個區段_只有最後一段有說明`、`OrderMergeViewStateTests.message_照片與篩選_帶入數值`。說明文字只比對正體中文，英文只確認不是空白：`LocalizationCatalogTests.findBlankLocalizations_每個需翻譯條目_中英文值皆非空白` |

### `OrderStatusPresentationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `tone_各訂單狀態_對應設計系統語意色調` | 接手 | `OrderStatusStyleTests.tone_各訂單狀態_對應語意色調`。逐一比對十個狀態，但預期值換成新設計系統的色調：報價中、已確認、已採購、運送中與已到貨原本分成提示與強調兩種，現在都是品牌色 |

### `OrderStatusRulesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `selectableStatuses_一般訂單_排除已合併` | 接手 | Kotlin `OrderStatusRulesTest.selectableStatuses_一般訂單_排除已合併` |
| `selectableStatuses_已合併訂單_包含已合併` | 接手 | Kotlin `OrderStatusRulesTest.selectableStatuses_已合併訂單_包含已合併` |
| `canMerge_所有訂單狀態_僅取消與已合併不可合併` | 接手 | Kotlin `OrderStatusRulesTest.canMerge_所有訂單狀態_僅取消與已合併不可合併` |

### `OrderWriteOperationsFailureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `message_各失敗原因_依App語言解析完整文字` | 接手 | 狀態、批次、刪除、已在別處更新與已不存在：`OrderListNoticeTests.message_每個通知_依語言說明沒有完成的操作` (正體中文與英文)。收款：`CampaignNoticeTests.title_每個通知_說明原因並決定能否前往設定`。儲存與合併：`OrderEditViewStateTests.problem_三種原因_各有自己的說明`。四種新增選項：`OrderEditViewStateTests.addOption_每一種主檔_雙向對映並各有說明`。後兩組只比對翻譯鍵，中文與英文只確認不是空白：`LocalizationCatalogTests.findBlankLocalizations_每個需翻譯條目_中英文值皆非空白` |

### `OrderWritesFeatureBatchDeleteTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `batchStatusChangeRequested_寫入成功_依編號更新現有訂單` | 接手 | Kotlin `OrderListStoreTest.send_批次改狀態_只寫狀態不同的訂單`、Kotlin `OrderListStoreTest.send_批次部分訂單已刪除_送出移除的訂單`、`OrderListStoreFactoryTests.send_批次改狀態_只改勾選的訂單` |
| `batchStatusChangeRequested_寫入失敗_整批不變並回報失敗` | 接手 | Kotlin `OrderListStoreTest.send_批次寫入失敗_顯示批次失敗`、Kotlin `DatabaseHandleTest.write_途中失敗_沒有寫入任何資料`、Kotlin `LedgerWriterTest.write_交易丟出例外_回報失敗而且下一筆照常寫入` |
| `deleteRequested_刪除成功_移除訂單並通知容器` | 接手 | Kotlin `OrderListStoreTest.send_確認刪除_刪除一次並通知`、`OrderListStoreFactoryTests.send_確認刪除_移除訂單並通知父層` |
| `deleteRequested_刪除失敗_保留訂單並回報失敗` | 接手 | Kotlin `OrderListStoreTest.send_刪除失敗_顯示刪除失敗`、Kotlin `OrderDetailStoreTest.send_刪除失敗_保留內容並可重試` |

### `OrderWritesFeatureCascadeTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `cascadeRequested_刪除開團_保留其他歸屬與訂單`、`cascadeRequested_開團改名_只替換目標歸屬`、`cascadeRequested_開團改名無效或未變_保留訂單` | 行為不再存在 | 訂單清單不再自己改寫記憶體中的開團歸屬，開團改名或刪除時由資料層在同一次交易改寫訂單，清單再從資料庫讀到結果。改寫規則由 Kotlin `OrderMutationParityTest.compute_所有案例_和對照檔相同`、Kotlin `CampaignRepositoryTest.renameCampaign與removeCampaign_訂單的開團名稱是另一種寫法_也會更新`、Kotlin `OrderEditingTest.renaming_名稱的兩種寫法_視為同一個名稱`、Kotlin `OrderEditingTest.removingCampaign_名稱的兩種寫法_移除` 保護 |

### `OrderWritesFeatureCreateTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `saveRequested_原訂單存在或已移除_一律以原訂單為基底更新` | 接手 | Kotlin `OrderEditStoreSaveTest.save_沒改照片_以開啟時內容為基底不寫照片`、Kotlin `OrderEditStoreSaveTest.save_訂單已刪除_只能關閉`、Kotlin `OrderEditStoreOpenTest.results_重新讀取清單_不動使用者的輸入` |
| `saveRequested_新建含照片成功_建立後插入訂單` | 接手 | 客戶、縮寫、分級與類別：Kotlin `OrderEditStoreSaveTest.save_必填齊全_寫入一次並回報新增`。照片：Kotlin `OrderEditSaveRulesTest.saveRequest_新增訂單_帶暫存照片`、Kotlin `OrderEditStoreDialogTest.photos_處理途中_全部處理完才能儲存`、`SharedOrderLedgerTests.createOrder_完整欄位的訂單_讀回相同的內容與照片` |
| `saveRequested_新建撞號_不加入訂單並回報失敗` | 接手 | Kotlin `OrderEditStoreSaveTest.save_新增編號已被使用_下次用新編號`、`SharedOrderLedgerTests.insert_編號已存在_丟出編號衝突` |

### `OrderWritesFeatureMergeTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `saveRequested_合併成功_先更新訂單再單次落盤` | 接手 | Kotlin `OrderEditStoreSaveTest.merge_寫入成功_回報來源編號`、`OrderEditStoreFactoryTests.send_合併確認後儲存_寫入並交出合併`。寫入完成後才更新畫面，不再先改記憶體 |
| `saveRequested_合併失敗_回滾快照並回報失敗` | 接手 | Kotlin `OrderEditStoreSaveTest.merge_寫入失敗_顯示合併失敗`、Kotlin `OrderRepositoryTest.mergeOrders_寫入失敗_來源不變且其他訂單的修改保留`、`SharedOrderLedgerTests.mergeOrders_數量超出範圍_整批失敗` |
| `saveRequested_合併等待期間另一筆改變_失敗只回復來源訂單` | 行為不再存在 | 沒有先改記憶體，也就沒有回復快照。等待期間其他訂單的修改由 Kotlin `OrderRepositoryTest.mergeOrders_寫入失敗_來源不變且其他訂單的修改保留` 保護 |

### `OrderWritesFeatureReceiptTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `receiptToggleRequested_寫入成功_成功後更新共用訂單` | 接手 | Kotlin `CampaignDetailStoreTest.send_切換收款_寫入相反狀態`、`CampaignDetailStoreFactoryTests.send_切換收款與編輯_寫入收款狀態並交出目的地` |
| `receiptToggleRequested_寫入失敗_資料不變並回報失敗` | 接手 | Kotlin `CampaignDetailStoreTest.send_收款寫入失敗_顯示通知且內容不變` |
| `receiptToggleRequested_訂單已經刪除_回報衝突` | 接手 | Kotlin `CampaignDetailStoreTest.send_訂單已在別處合併或刪除_告知沒有變更` |
| `receiptToggleRequested_清單沒有最新的訂單_讀出保存的訂單後寫入`、`receiptToggleRequested_保存的訂單已經是目標狀態_不寫入` | 行為不再存在 | 開團詳情直接用自己從資料庫讀到的訂單寫入，沒有另一份可能較舊的訂單清單，所以不需要先讀再比對 |

### `OrderWritesFeatureSaveTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `saveRequested_編輯成功_依照片意圖寫入後更新訂單` | 接手 | Kotlin `OrderEditStoreSaveTest.save_沒改照片_以開啟時內容為基底不寫照片`、Kotlin `OrderEditStoreSaveTest.save_改過照片_寫照片並帶基底雜湊`、`OrderEditStoreFactoryTests.send_編輯既有訂單後儲存_寫入並交出更新` |
| `saveRequested_編輯失敗_保留資料並回報失敗` | 接手 | Kotlin `OrderEditStoreSaveTest.save_寫入失敗_保留輸入可再次儲存`、`OrderEditStoreFactoryTests.send_寫入失敗_說明原因並保留輸入` |
| `saveResponse_更新目標已移除_不重新插入訂單` | 行為不再存在 | 寫入的回覆不再套用到記憶體中的清單。訂單已刪除時不會重新新增，由 Kotlin `OrderEditStoreSaveTest.save_訂單已刪除_只能關閉`、`SharedOrderLedgerTests.saveOrder_訂單已經刪除_丟出衝突而不重新新增` 保護 |

### `OrderWritesFeatureStatusTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `statusChangeRequested_寫入成功_成功後更新共用訂單` | 接手 | Kotlin `OrderListStoreTest.send_改狀態成功_寫入一次並放行`、`OrderListStoreFactoryTests.send_改一筆狀態_寫入並更新清單` |
| `statusChangeRequested_寫入失敗_資料不變並回報失敗` | 接手 | Kotlin `OrderListStoreTest.send_改狀態寫入失敗_顯示失敗並可重試` |

### `OrderWritesFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `statusChangeRequested_目標為已合併_拒絕且保留訂單` | 接手 | 通知：`OrderListViewStateTests.send_手動改成已合併_顯示通知後可以關閉`。訂單不變：Kotlin `OrderBaseCheckTest.updateStatus_新的狀態是已合併_失敗且訂單不變`。詳情：Kotlin `OrderDetailStoreTest.send_選擇已合併_拒絕`、`OrderDetailStoreFactoryTests.send_選擇已合併_告知使用者而且不寫入` |
| `statusChangeRequested_不存在或狀態未變_不寫入` | 接手 | Kotlin `OrderListStoreTest.send_狀態相同或訂單不存在_不寫入` |
| `batchStatusChangeRequested_含已合併目標_拒絕整批寫入` | 接手 | Kotlin `OrderListStoreTest.send_批次沒有要改的訂單_不寫入`、Kotlin `OrderListFilterTest.statusOptions_固定清單_排除不可選的狀態`。批次選單不列已合併，所以拒絕時不再顯示通知 |
| `deleteResponse_目標已移除_保留清單並回報刪除完成` | 沒有接手 | 清單先收到更新、刪除的回覆才到時，仍要通知父層。見「缺口的處理」第 6 項 |

### `OrdersDetailNavigationFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `showDetail_訂單存在_清空舊堆疊後只推入該訂單` | 平台測試 | 導覽：`OrdersCoordinatorDetailTests.selectOrder_選另一筆_取代目前的詳情`、`OrdersCoordinatorDetailTests.selectOrder_選取訂單_開啟詳情` |
| `init_共用訂單非空_不自動開啟詳情`、`init_共用訂單為空_詳情路徑為空`、`applyLoadedOrders_冷啟動載入訂單_維持詳情路徑為空` | 平台測試 | 導覽：`OrdersCoordinatorDetailTests.showOrders_沒有開啟詳情_不自動開啟`。讀到訂單時清單沒有送出任何輸出：Kotlin `OrderListStoreTest.send_開始後資料到齊_顯示內容` |
| `popDetail_訂單不在堆疊中_堆疊維持不動` | 平台測試 | 導覽：`OrdersCoordinatorDetailTests.receive_其他訂單移除_保留詳情` |
| `applyLoadedOrders_所有訂單仍存在_堆疊維持不動` | 接手 | Kotlin `OrderDetailStoreTest.results_訂單改變_換成新的內容` |
| `applyLoadedOrders_首筆訂單已不存在_堆疊清空` | 接手 | Kotlin `OrderDetailStoreTest.results_訂單已經不在_只要求關閉一次`、`OrderDetailStoreFactoryTests.make_訂單在別處刪除_交出關閉的要求` |
| `apply_詳情移除識別值_移除指定詳情` | 平台測試 | 導覽：`OrdersCoordinatorDetailTests.receive_詳情的訂單移除_關閉詳情`、`OrdersCoordinatorSheetTests.receive_合併完成_只關閉來源訂單的詳情` |
| `popDetail_訂單位於中間_保留前方元素識別值`、`applyLoadedOrders_中間訂單已不存在_移除該詳情與其後元素` | 行為不再存在 | 訂單分頁的堆疊最多只有一個詳情，沒有中間的元素 |
| `showDetail_訂單不存在_堆疊維持不動` | 行為不再存在 | 開啟詳情前不再檢查訂單是否存在，不存在時由詳情自己要求關閉：Kotlin `OrderDetailStoreTest.results_訂單已經不在_只要求關閉一次` |
| `apply_合併失敗旗標_移除已不存在的詳情`、`apply_未設定合併失敗旗標_堆疊維持不動` | 行為不再存在 | 合併寫入成功才更新畫面，失敗時沒有要回復的訂單，這個旗標不存在 |

### `OrdersFeatureAIDisabledAlertTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_點選前往設定_送出開啟設定委派` | 接手 | Kotlin `OrderListStoreTest.send_摘要未啟用_提示並可前往設定`、`OrderListStoreFactoryTests.send_前往AI設定_交出輸出`、`AppCoordinatorTests.receive_前往AI設定_停在設定頁` |

### `OrdersFeatureAISummaryProjectionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `list_摘要投影啟用且設定服務未覆寫_呈現指定模型` | 沒有接手 (部分) | 呈現摘要：Kotlin `OrderListStoreTest.send_摘要已啟用_送出提示`、`OrdersCoordinatorPromptTests.receive_要求AI摘要_呈現摘要`。只剩使用者選的模型沒有測試，見「缺口的處理」第 3 項 |
| `list_摘要投影停用且設定服務未覆寫_呈現啟用提示` | 接手 | Kotlin `OrderListStoreTest.send_摘要未啟用_提示並可前往設定`、`OrderListViewStateTests.send_AI摘要沒有啟用_顯示提示` |

### `OrdersFeatureDateRefreshTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `refreshDateContext_本月篩選跨到下月_清空目前詳情` | 接手 | Kotlin `OrderListStoreTest.events_跨月回到前景_送出排除的訂單`、`OrdersCoordinatorDetailTests.receive_跨日後日期區間多排除訂單_只收合這次排除的` |
| `refreshDateContext_本月篩選同月跨日_保留目前詳情與識別值`、`refreshDateContext_全部時間跨到下月_保留目前詳情`、`refreshDateContext_詳情已被狀態篩選排除_保留目前詳情` | 接手 | Kotlin `OrderListDataTest.receivingData_沒有多排除訂單_不通知`、`OrdersCoordinatorDetailTests.receive_跨日後日期區間多排除訂單_只收合這次排除的` |
| `list_清單已先更新日期後搜尋仍排除_清空目前詳情` | 接手 | Kotlin `OrderListFilterTest.filtering_條件改變_重新挑選並通知`、`OrdersCoordinatorDetailTests.receive_篩選排除詳情的訂單_延後才收合` |
| `applyFilterNavigation_舊日期篩選已排除但新搜尋命中_保留目前詳情` | 接手 | Kotlin `OrderListFilterTest.customerOrdersRequested_有篩選_改成只看該客戶`、`OrdersCoordinatorDetailTests.showOrders_客戶的訂單仍包含詳情_保留詳情` |
| `refreshDateContext_詳情被清空_放棄等待回應的請求` | 行為不再存在 | 編輯與合併不再等前一筆寫入回覆，沒有等待中的請求可以放棄 |
| `applyFilterNavigation_等待寫入回應_放棄請求` | 接手 | 由其他分頁帶條件過來時，沒有列出詳情就收合、仍然列出就保留：`OrdersCoordinatorDetailTests.showOrders_類別的訂單不包含詳情_立刻收合`、`OrdersCoordinatorDetailTests.showOrders_客戶的訂單仍包含詳情_保留詳情`。放棄等待中請求的部分不再存在，理由同上一列 |
| `refreshDateContext_清單已先更新日期_保留目前詳情` | 行為不再存在 | 日期只由清單的 Store 更新一次，沒有「清單先更新、容器後更新」兩份日期 |

### `OrdersFeatureDeleteEditFailuresTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `rootRequest_刪除寫入失敗後重新載入_讀回原訂單` | 接手 | Kotlin `OrderListStoreTest.send_刪除失敗_顯示刪除失敗`、Kotlin `DatabaseHandleTest.write_途中失敗_沒有寫入任何資料`、Kotlin `LedgerWriterTest.write_交易丟出例外_回報失敗而且下一筆照常寫入`、`OrderDetailMoreMenuUITests.testDeleteTapped_刪除失敗提示關閉後再刪除_確認框仍可開啟`。資料庫在交易失敗時不留下任何變更，不再逐種寫入各測一次 |
| `rootRequest_編輯儲存失敗後重新載入_讀回原訂單` | 接手 | `OrderEditStoreFactoryTests.send_寫入失敗_說明原因並保留輸入`、Kotlin `OrderRepositoryTest.saveOrderPersistingPhotos_有一張暫存檔不存在_訂單與照片都不變`、Kotlin `DatabaseHandleTest.write_途中失敗_沒有寫入任何資料`、Kotlin `LedgerWriterTest.write_交易丟出例外_回報失敗而且下一筆照常寫入` |

### `OrdersFeatureDeletionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `list_點選既有訂單_呈現刪除確認` | 接手 | Kotlin `OrderListStoreTest.send_確認刪除_刪除一次並通知`、`OrderListDeleteConfirmationTests.message_共用模組的刪除確認_帶入客戶姓名` |
| `presentation_確認刪除訂單_移除詳情路徑` | 接手 | `OrderListStoreFactoryTests.send_確認刪除_移除訂單並通知父層`、`OrdersCoordinatorDetailTests.receive_詳情的訂單移除_關閉詳情` |
| `deleteResponse_重新讀取先移除訂單_仍關閉詳情與表單` | 沒有接手 | 收到通知後關閉詳情與表單有測試 (`OrdersCoordinatorDetailTests.receive_詳情的訂單移除_關閉詳情`、`OrdersCoordinatorSheetTests.receive_訂單移除_只關閉編輯它的表單`)，但沒有測到清單先更新時通知仍會送出。見「缺口的處理」第 6 項 |

### `OrdersFeatureDetailTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_刪除目前詳情訂單_清空詳情路徑`、`writes_刪除目前詳情訂單且仍有其他訂單_清空路徑` | 平台測試 | 導覽：`OrdersCoordinatorDetailTests.receive_詳情的訂單移除_關閉詳情` |
| `writes_刪除堆疊後方訂單_保留前方詳情識別值` | 行為不再存在 | 訂單分頁的堆疊最多只有一個詳情。刪除的不是目前詳情時保留詳情：`OrdersCoordinatorDetailTests.receive_其他訂單移除_保留詳情` |
| `writes_合併目前詳情來源_清除詳情且不開啟結果`、`writes_合併無關訂單_保留目前詳情與路徑識別值` | 平台測試 | 導覽：`OrdersCoordinatorSheetTests.receive_合併完成_只關閉來源訂單的詳情` |
| `list_批次勾選其他訂單_保留目前詳情路徑`、`list_全選批次訂單_保留目前詳情路徑`、`list_進入批次模式且詳情不符篩選_保留明確目標` | 接手 | Kotlin `OrderListStoreTest.send_多選操作_維持勾選與全選判斷`。多選不送出篩選改變的輸出，詳情就不會收合 |
| `writes_詳情改成篩選外狀態_保留路徑並更新內容` | 接手 | `OrdersCoordinatorDetailTests.receive_篩選沒有改變而訂單不再列出_保留詳情`、Kotlin `OrderDetailStoreTest.results_訂單改變_換成新的內容` |
| `load_首載訂單_不自動開啟詳情`、`list_清除篩選且無詳情_不自動開啟詳情` | 平台測試 | 導覽：`OrdersCoordinatorDetailTests.showOrders_沒有開啟詳情_不自動開啟`。讀到訂單時清單沒有送出任何輸出：Kotlin `OrderListStoreTest.send_開始後資料到齊_顯示內容`。清除篩選：`OrdersNavigationUITests.testClearFiltersTapped_類別篩選已排除詳情_清除後不自動選取訂單` |
| `load_刷新仍包含目前詳情_保留路徑識別值與詳情` | 接手 | Kotlin `OrderDetailStoreTest.results_訂單改變_換成新的內容` |
| `load_詳情訂單合併後消失_清空失效路徑` | 接手 | Kotlin `OrderDetailStoreTest.results_訂單已經不在_只要求關閉一次`、`OrderDetailStoreFactoryTests.make_訂單在別處刪除_交出關閉的要求` |
| `detailSelectionChanged_原生返回清單_清空路徑` | 平台測試 | 導覽：`OrdersCoordinatorDetailTests.selectOrder_返回清單_關閉詳情一次`、`OrdersNavigationUITests.testDetailSelectionChanged_收合版選取訂單後原生返回_詳情顯示營收4980且path清空` |
| `detailSelectionChanged_重選目前訂單_保留路徑元素識別值` | 平台測試 | 導覽：`OrdersCoordinatorDetailTests.selectOrder_已經開著同一筆_保留原本的詳情` |
| `detailSelectionChanged_選取其他訂單_以新詳情取代路徑` | 平台測試 | 導覽：`OrdersCoordinatorDetailTests.selectOrder_選另一筆_取代目前的詳情`、`OrdersNavigationUITests.testDetailSelectionChanged_改選另一筆訂單_path與詳情同步` |
| `detailSelectionChanged_訂單不存在_保留路徑` | 行為不再存在 | 選取前不再檢查訂單是否存在；清單上的列都來自資料庫，開啟後訂單已經不在時由詳情自己要求關閉：Kotlin `OrderDetailStoreTest.results_訂單已經不在_只要求關閉一次` |
| `list_篩選面板排除推入詳情_清空路徑` | 接手 | Kotlin `OrderListFilterTest.sheetApplyTapped_暫存修改_套用後才改變清單`、`OrdersCoordinatorDetailTests.receive_篩選排除詳情的訂單_延後才收合` |
| `list_類別選擇器排除推入詳情_清空路徑` | 接手 | Kotlin `OrderListFilterTest.pickerDoneTapped_暫存修改_套用完整集合`、`OrdersCoordinatorDetailTests.receive_篩選排除詳情的訂單_延後才收合` |
| `list_狀態篩選排除推入詳情_清空路徑`、`list_日期篩選排除推入詳情_清空路徑`、`list_付款篩選排除推入詳情_清空路徑` | 接手 | Kotlin `OrderListFilterTest.filtering_條件改變_重新挑選並通知`、`OrdersCoordinatorDetailTests.receive_篩選排除詳情的訂單_延後才收合` |
| `list_搜尋排除推入詳情_下一個動作清空路徑` | 接手 | Kotlin `OrderListFilterTest.filtering_條件改變_重新挑選並通知`、`OrdersCoordinatorDetailTests.receive_篩選排除詳情的訂單_延後才收合`、`OrdersNavigationUITests.testSearchTextChanged_搜尋排除詳情後恢復結果_清除path且不自動選取` |
| `list_狀態篩選仍命中推入詳情_保留路徑識別值與詳情`、`list_日期篩選仍命中推入詳情_保留路徑識別值與詳情`、`list_付款篩選仍命中推入詳情_保留路徑識別值與詳情`、`list_搜尋仍命中推入詳情_保留路徑識別值與詳情` | 接手 | Kotlin `OrderListFilterTest.filtering_條件改變_重新挑選並通知`、`OrdersCoordinatorDetailTests.receive_篩選後仍列出_保留詳情` |
| `list_類別選擇器仍命中推入詳情_保留路徑識別值與詳情` | 接手 | Kotlin `OrderListFilterTest.pickerDoneTapped_暫存修改_套用完整集合`、`OrdersCoordinatorDetailTests.receive_篩選後仍列出_保留詳情` |
| `list_篩選面板仍命中推入詳情_保留路徑識別值與詳情` | 接手 | Kotlin `OrderListFilterTest.sheetApplyTapped_暫存修改_套用後才改變清單`、`OrdersCoordinatorDetailTests.receive_篩選後仍列出_保留詳情` |
| `list_清除篩選仍命中推入詳情_保留路徑識別值與詳情` | 接手 | Kotlin `OrderListFilterTest.filtersCleared_有篩選_保留搜尋與狀態`、`OrdersCoordinatorDetailTests.receive_篩選後仍列出_保留詳情` |

### `OrdersFeatureFailureTimingTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_三種表單開啟中收到通知_暫存通知並保留表單`、`presentation_三種表單關閉_標記關閉中並保留暫存通知` | 平台測試 | 導覽：`OrdersAlertPlanTests.init_sheet還在畫面上_全部等待`、`OrdersCoordinatorPromptTests.alertPlan_sheet開著時有通知_關閉動畫結束後才出現` |
| `presentation_關閉中已有暫存通知_只保留最新一則`、`formSheetDismissed_關閉中有暫存通知_呈現最新一則` | 接手 | Kotlin `OrderListStoreTest.send_通知還開著又失敗_改成最新的通知`、`OrdersCoordinatorPromptTests.alertPlan_sheet開著時有通知_關閉動畫結束後才出現` |
| `formSheetDismissed_通知已取出後再次回呼_不重複呈現` | 行為不再存在 | 沒有暫存通知的佇列，要呈現什麼由目前的狀態算出，動畫結束的回呼重複到達時不會多取一次 |

### `OrdersFeatureListEntryTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `list_點選既有訂單_呈現編輯狀態` | 接手 | Kotlin `OrderEditStoreOpenTest.send_編輯既有訂單_帶入原欄位而且不算修改`、`OrderEditStoreFactoryTests.send_編輯既有訂單後儲存_寫入並交出更新` (訂單來源與付款方式不變)、`OrdersCoordinatorSheetTests.present_表單_立即呈現` |
| `list_點選新增訂單_呈現空白編輯狀態` | 接手 | Kotlin `OrderEditStoreOpenTest.send_新增訂單_以現在時間與預設幣別建立空白表單`、`OrdersCoordinatorSheetTests.present_表單_立即呈現` |
| `list_點選新增訂單且主檔有費用項目_帶入費用選項與新訂單費用` | 接手 | Kotlin `OrderEditStoreOpenTest.results_主檔訂單與幣別_組成選項`、Kotlin `OrderEditStoreOpenTest.send_新增訂單_以現在時間與預設幣別建立空白表單`、Kotlin `OrderEditStoreInputTest.send_加入與刪除費用_分區與提示` |
| `list_點選既有訂單且主檔有費用項目_帶入費用選項並沿用訂單費用` | 接手 | Kotlin `OrderEditStoreOpenTest.send_編輯既有訂單_帶入原欄位而且不算修改`、Kotlin `OrderEditStoreOpenTest.results_主檔訂單與幣別_組成選項` |
| `presentation_編輯既有訂單_保留目前詳情路徑` | 平台測試 | 導覽：`OrderEditFeesUITests.testOrderSourceSelected_信用卡訂單換到Instagram_重選付款方式後才能存檔`、`OrderEditZhuyinInputUITests.testFocusFromLeft_備註尾端逐鍵注音組字_存檔重開保留原文與候選字`，由詳情開啟編輯，存檔後回到詳情。寫入的內容與基底：Kotlin `OrderEditStoreSaveTest.save_沒改照片_以開啟時內容為基底不寫照片` |
| `detail_推入訂單明細路徑_增加堆疊元素` | 平台測試 | 導覽：`OrdersCoordinatorDetailTests.selectOrder_選取訂單_開啟詳情` |

### `OrdersFeatureListRequestsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `list_已載入分頁再次出現_先記錄日期再經容器請求載入` | 接手 | Kotlin `OrderListStoreTest.results_顯示中讀取失敗_保留內容並在出現時重讀` |
| `list_開始合併時已有日期脈絡_候選沿用清單時間與時區`、`list_清單尚無日期脈絡_候選使用注入時間與時區` | 行為不再存在 | 合併的 Store 自己讀時間與時區，不再由清單帶入。依當地日期分組由 Kotlin `OrderMergeCandidateRulesTest.sections_時區跨午夜_依當地日期分組` 保護 |

### `OrdersFeatureLoadAndSummaryTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `rootRequest_載入訂單清單_不自動開啟詳情` | 接手 | Kotlin `OrderListStoreTest.send_開始後資料到齊_顯示內容`、Kotlin `OrderListStoreTest.send_第一次讀取失敗後重試_重新讀取`、`OrdersCoordinatorDetailTests.showOrders_沒有開啟詳情_不自動開啟` |
| `rootRequest_已有開團投影後載入訂單_保留投影` | 行為不再存在 | 清單的 Store 自己訂閱訂單與開團，不再由容器帶入開團的投影 |
| `list_摘要功能已啟用_呈現摘要畫面` | 沒有接手 (部分) | 呈現摘要：Kotlin `OrderListStoreTest.send_摘要已啟用_送出提示`、`OrdersCoordinatorPromptTests.receive_要求AI摘要_呈現摘要`。只剩使用者選的模型沒有測試，見「缺口的處理」第 3 項 |
| `list_摘要功能已停用_呈現提醒` | 接手 | Kotlin `OrderListStoreTest.send_摘要未啟用_提示並可前往設定`、`OrderListViewStateTests.send_AI摘要沒有啟用_顯示提示` |

### `OrdersFeatureMergeCandidatesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `list_主訂單可合併_列出同客戶同幣別候選` | 接手 | Kotlin `OrderMergeCandidateRulesTest.buildOrderMergeBoard_各種訂單_只列出可合併的`、`OrderMergeStoreFactoryTests.make_讀到訂單_依日期列出候選`、`OrderListStoreFactoryTests.send_新增編輯與合併_交出目的地` |
| `list_主訂單已合併或已取消_不開啟候選清單` | 接手 | Kotlin `OrderListStoreTest.send_開啟表單與合併_送出目的地`、Kotlin `OrderListDataTest.toOrderListRow_已合併或已取消_不能合併`、Kotlin `OrderDetailStoreTest.send_已取消訂單按合併_沒有作用` |
| `formSheetDismissed_選取候選訂單_延遲開啟預填合併草稿` | 接手 | `OrdersCoordinatorSheetTests.receive_選好合併的訂單_候選關閉後才呈現確認表單`、Kotlin `OrderEditStoreOpenTest.send_合併兩筆訂單_依合併規則算出表單`、Kotlin `OrderMutationParityTest.compute_所有案例_和對照檔相同` |

### `OrdersFeatureMergePrefillTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_合併預填草稿未修改_取消直接關閉` | 接手 | Kotlin `OrderEditStoreOpenTest.send_合併兩筆訂單_依合併規則算出表單`、Kotlin `OrderEditStoreDialogTest.cancel_沒有修改_直接關閉`、`MergeFlowUITests.testDismissSheetBySwipe_合併確認未修改_關閉表單並回到詳情` |
| `presentation_合併確認修改顧客名稱_才判定已修改` | 接手 | Kotlin `OrderEditStoreOpenTest.send_合併兩筆訂單_依合併規則算出表單`、Kotlin `OrderEditStoreInputTest.send_欄位輸入_更新表單並標示已修改` |
| `presentation_合併確認開啟_帶入合併後的費用清單並保留付款方式` | 沒有接手 (部分) | 費用清單：Kotlin `OrderMutationParityTest.compute_所有案例_和對照檔相同`、Kotlin `OrderEditStoreInputTest.send_合併確認修改費用_標示已修改`。訂單來源不接受合併後的付款方式時仍保留它，沒有測試，見「缺口的處理」第 5 項 |
| `presentation_合併確認修改預填的費用數值_更新費用並判定已修改` | 接手 | Kotlin `OrderEditStoreInputTest.send_合併確認修改費用_標示已修改` |

### `OrdersFeatureMergeSaveTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_儲存合併草稿_新增訂單並標記來源` | 接手 | Kotlin `OrderEditStoreSaveTest.merge_寫入成功_回報來源編號`、`OrderEditStoreFactoryTests.send_合併確認後儲存_寫入並交出合併`。沿用主訂單的縮寫與分級：Kotlin `OrderEditSaveRulesTest.orderToSave_合併_沿用主訂單的縮寫與分級` |
| `presentation_完成合併且保留照片_明確寫入合併照片` | 沒有接手 | 儲存合併的測試都沒有保留照片。見「缺口的處理」第 2 項 |
| `presentation_合併草稿按下取消_詢問是否捨棄` | 接手 | Kotlin `OrderEditStoreDialogTest.cancel_有修改_確認後可繼續編輯`、Kotlin `OrderEditStoreInputTest.send_合併確認修改費用_標示已修改` |

### `OrdersFeatureMergeTimingTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_合併轉場中到達失敗通知_暫存通知不搶先呈現` | 平台測試 | 導覽：`OrdersCoordinatorPromptTests.alertPlan_合併換成確認表單的期間_不呈現通知` |
| `formSheetDismissed_合併轉場中關閉回呼先到_到期後先開啟確認表單`、`presentation_合併候選完成且關閉回呼未到_到期時暫存確認表單`、`formSheetDismissed_延遲先完成關閉回呼晚到_仍優先開啟確認表單` | 平台測試 | 導覽：`OrdersCoordinatorSheetTests.receive_選好合併的訂單_候選關閉後才呈現確認表單`、`OrdersCoordinatorPromptTests.alertPlan_合併換成確認表單的期間_不呈現通知`。不再有 500 毫秒的延遲，候選清單的關閉動畫結束就開啟確認表單 |
| `presentation_合併確認表單開啟中到達失敗通知_暫存通知並保留表單`、`presentation_關閉合併確認表單_標記關閉中並保留暫存通知`、`formSheetDismissed_合併確認表單關閉中有暫存通知_關好後呈現通知` | 平台測試 | 導覽：`OrdersAlertPlanTests.init_sheet還在畫面上_全部等待`、`OrdersCoordinatorPromptTests.alertPlan_sheet開著時有通知_關閉動畫結束後才出現` |
| `refreshRequested_合併等待回應期間收到變更_回應後重讀一次` | 行為不再存在 | 合併等待寫入時不再暫停重新讀取。讀取途中的變更合併成下一次讀取：Kotlin `LedgerQueryTest.results_讀取途中多次變更_合併成下一次讀取` |

### `OrdersFeatureMergeWritesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `presentation_編輯表單儲存合併寫入失敗_還原來源並暫存失敗通知` | 接手 | Kotlin `OrderEditStoreSaveTest.merge_寫入失敗_顯示合併失敗`、Kotlin `OrderRepositoryTest.mergeOrders_寫入失敗_來源不變且其他訂單的修改保留`。表單留在畫面上說明失敗，不再先關閉再通知 |
| `saveRequested_合併等待寫入時另一筆訂單改變_失敗後保留它的改變` | 行為不再存在 | 沒有先改記憶體，也就沒有回復快照。資料庫的結果由 Kotlin `OrderRepositoryTest.mergeOrders_寫入失敗_來源不變且其他訂單的修改保留` 保護 |
| `formSheetDismissed_合併失敗通知已暫存_關好表單後呈現失敗提示` | 行為不再存在 | 合併失敗顯示在還開著的表單上，不再等表單關閉：Kotlin `OrderEditStoreSaveTest.merge_寫入失敗_顯示合併失敗` |

### `OrdersFeaturePendingWriteTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `edit_改狀態還沒回應_回應之後才以新的狀態開啟並存檔`、`edit_改狀態失敗_仍開啟表單並暫存通知`、`edit_兩筆先後要求編輯_只開啟最後一筆`、`edit_回應到達時訂單已刪除_放棄編輯`、`requested_等待期間更換詳情_放棄請求` | 行為不再存在 | 開啟編輯不再等前一筆寫入回覆。表單開啟時從資料庫讀目前的訂單，存檔時比對基底，別處改過就停下來讓使用者決定：Kotlin `OrderEditStoreOpenTest.send_訂單不存在_只能關閉`、Kotlin `OrderEditStoreSaveTest.save_基底過期_列出不同欄位並保留輸入`、Kotlin `OrderEditStoreSaveTest.conflictContinue_只保留改過的欄位_以目前內容為基底`、`OrderEditStoreFactoryConflictTests.conflict_別處改了類別後繼續_保留備註並採用新類別` |
| `edit_等待期間開啟其他呈現_放棄編輯`、`edit_回應到達時已有通知_放棄編輯`、`merge_等待期間開啟其他呈現_放棄合併`、`pendingRequest_回應到達時開著篩選面板_放棄請求` | 行為不再存在 | 沒有等待寫入的請求。同一時間只有一種呈現，由 `OrdersCoordinatorSheetTests.present_已經有sheet_不開第二張`、`OrdersCoordinatorSheetTests.present_篩選面板開著_不開sheet` 保護 |
| `merge_任一筆還沒回應_回應之後以最新的內容開啟候選` | 行為不再存在 | 開啟合併不再等前一筆寫入回覆。選好候選時重新讀取兩筆訂單，寫入前再比對來源：Kotlin `OrderMergeStoreTest.send_照片未超過上限_直接完成`、Kotlin `OrderMergeStoreTest.send_候選已經合併_說明來源已變更`、Kotlin `OrderEditStoreSaveTest.merge_來源在寫入前改過_只能關閉` |

### `OrdersFeaturePerformanceTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `testFilteredOrders_千筆訂單無搜尋文字_耗時未超過退化門檻`、`testFilteredOrders_千筆訂單搜尋命中六百筆_耗時未超過退化門檻`、`testFilteredOrders_千筆訂單全部篩選同時套用_耗時未超過退化門檻` | 平台測試 | 效能：`SharedStoreHostPerformanceTests.testSend_沿用對映過的列_送出時間不超過門檻`，改量二千筆訂單逐字搜尋時，從送出到取得畫面內容的時間 |
| `testCategoryGroups_小規模千筆訂單_耗時未超過退化門檻`、`testCategoryGroups_大規模萬筆訂單_耗時未超過退化門檻` | 沒有接手 | 分組結果由 Kotlin 的 `OrderListCategoryRulesTest` 保護，耗時沒有測試。見「缺口的處理」第 8 項 |

### `OrdersFeatureRequestOutcomeTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `requestOutcome_請求的訂單不存在_回傳none` | 接手 | Kotlin `OrderListStoreTest.send_開啟表單與合併_送出目的地`、Kotlin `OrderListStoreTest.send_取消刪除或訂單不存在_不寫入`、Kotlin `OrderEditStoreOpenTest.send_訂單不存在_只能關閉` |
| `requestOutcome_編輯既有訂單缺少表單識別值_回傳none`、`requestOutcome_編輯既有訂單缺少日期脈絡_回傳none`、`requestOutcome_合併可合併訂單兩者皆無日期脈絡_回傳none` | 行為不再存在 | 表單與合併的 Store 自己產生識別值、自己讀時間，沒有「缺少」的情況 |
| `requestOutcome_已合併訂單發起合併_回傳none` | 接手 | Kotlin `OrderListStoreTest.send_開啟表單與合併_送出目的地` |
| `requestOutcome_單筆狀態變更_轉送寫入子層的請求` | 接手 | Kotlin `OrderListStoreTest.send_改狀態成功_寫入一次並放行` |
| `requestOutcome_批次狀態變更_轉送寫入子層的請求` | 接手 | Kotlin `OrderListStoreTest.send_批次改狀態_只寫狀態不同的訂單` |
| `requestOutcome_多類別篩選後要求摘要_只傳相符明細與完整範圍` | 沒有接手 (部分) | 明細與範圍：Kotlin `OrderListStoreTest.send_摘要已啟用_送出提示`、Kotlin `OrderListSummaryPromptTest.summaryPrompt_多個類別_依排序規則列出`。只剩使用者選的模型沒有測試，見「缺口的處理」第 3 項 |

### `OrdersFeatureRequestPresentationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `requestOutcome_編輯既有訂單齊備識別值與日期脈絡_呈現編輯表單` | 接手 | Kotlin `OrderListStoreTest.send_開啟表單與合併_送出目的地`、Kotlin `OrderEditStoreOpenTest.send_編輯既有訂單_帶入原欄位而且不算修改` |
| `requestOutcome_新增訂單齊備識別值與日期脈絡_呈現空白表單` | 接手 | Kotlin `OrderListStoreTest.send_開啟表單與合併_送出目的地`、Kotlin `OrderEditStoreOpenTest.send_新增訂單_以現在時間與預設幣別建立空白表單` |
| `requestOutcome_刪除訂單_呈現刪除確認alert` | 接手 | Kotlin `OrderListStoreTest.send_確認刪除_刪除一次並通知`、`OrderListDeleteConfirmationTests.message_共用模組的刪除確認_帶入客戶姓名`、`OrdersAlertPlanTests.message_從清單與詳情刪除_標題與說明相同` |
| `requestOutcome_合併可合併訂單清單已有日期脈絡_沿用清單的日期脈絡`、`requestOutcome_合併可合併訂單清單無日期脈絡_改用傳入的日期脈絡` | 行為不再存在 | 合併的 Store 自己讀時間與時區。候選清單的內容由 Kotlin `OrderMergeCandidateRulesTest.buildOrderMergeBoard_各種訂單_只列出可合併的` 保護 |
| `requestOutcome_AI摘要未啟用_呈現未啟用的提示` | 接手 | Kotlin `OrderListStoreTest.send_摘要未啟用_提示並可前往設定`、`AISummaryUITests.testAiSummaryTapped_AI未開啟_顯示提示且可關閉` |
| `requestOutcome_AI摘要已啟用_呈現帶模型與提示文字的摘要` | 沒有接手 (部分) | 提示文字：Kotlin `OrderListStoreTest.send_摘要已啟用_送出提示`、`OrdersCoordinatorPromptTests.receive_要求AI摘要_呈現摘要`。只剩使用者選的模型沒有測試，見「缺口的處理」第 3 項 |

### `OrdersFeatureRequestRequirementsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `requiresFormID_請求種類_依規則決定是否需要表單識別值`、`requiresDateContext_請求種類_依規則決定是否需要日期脈絡`、`requiresDateContext_清單已有日期脈絡_合併不需要` | 行為不再存在 | 容器不再替表單與合併準備識別值與日期，沒有「這個請求需要什麼」的判斷 |

### `OrdersFeatureStatusFailuresTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `rootRequest_訂單狀態寫入失敗後重新載入_讀回原訂單` | 接手 | Kotlin `OrderListStoreTest.send_改狀態寫入失敗_顯示失敗並可重試`、Kotlin `DatabaseHandleTest.write_途中失敗_沒有寫入任何資料`、Kotlin `LedgerWriterTest.write_交易丟出例外_回報失敗而且下一筆照常寫入` |
| `rootRequest_收款狀態寫入失敗後重新載入_讀回原訂單` | 接手 | Kotlin `CampaignDetailStoreTest.send_收款寫入失敗_顯示通知且內容不變`、Kotlin `DatabaseHandleTest.write_途中失敗_沒有寫入任何資料`、Kotlin `LedgerWriterTest.write_交易丟出例外_回報失敗而且下一筆照常寫入` |
| `rootRequest_批次狀態寫入失敗後重新載入_讀回原訂單` | 接手 | Kotlin `OrderListStoreTest.send_批次寫入失敗_顯示批次失敗`、Kotlin `DatabaseHandleTest.write_途中失敗_沒有寫入任何資料`、Kotlin `LedgerWriterTest.write_交易丟出例外_回報失敗而且下一筆照常寫入` |

### `OrdersFeatureStatusWritesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `list_批次更新多筆訂單_跳過相同狀態並離開選取` | 接手 | Kotlin `OrderListStoreTest.send_批次改狀態_只寫狀態不同的訂單`、`OrderListStoreFactoryTests.send_批次改狀態_只改勾選的訂單` |
| `list_目標為已合併_拒絕寫入並呈現失敗` | 接手 | 通知：`OrderListViewStateTests.send_手動改成已合併_顯示通知後可以關閉`。訂單不變：Kotlin `OrderBaseCheckTest.updateStatus_新的狀態是已合併_失敗且訂單不變` |
| `list_合併來源訂單改回一般狀態_成功儲存` | 接手 | Kotlin `OrderListStoreTest.send_已合併訂單改回一般狀態_帶已合併寫入` |
| `list_狀態寫入失敗_資料不變並呈現失敗提示`、`list_狀態寫入失敗後再次成功_更新為新狀態` | 接手 | Kotlin `OrderListStoreTest.send_改狀態寫入失敗_顯示失敗並可重試` |

### `OrdersFeatureSummaryPromptTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `requestOutcome_類別範圍範例_列出排序後的選取名稱` | 接手 | Kotlin `OrderListSummaryPromptTest.summaryPrompt_多個類別_依排序規則列出`、Kotlin `OrderListSummaryPromptTest.summaryPrompt_沒有訂單與類別篩選_完整提示帶空明細`、Kotlin `OrderListSummaryPromptTest.summaryPrompt_指定類別_完整提示帶類別與明細` |
| `requestOutcome_沒有商品明細_提示保留空明細文字` | 接手 | Kotlin `OrderListSummaryPromptTest.summaryPrompt_訂單沒有商品_帶空明細`、Kotlin `OrderListSummaryPromptTest.summaryPrompt_沒有訂單與類別篩選_完整提示帶空明細` |
| `requestOutcome_空白類別品名與多幣別_保留原有格式` | 接手 | Kotlin `OrderListSummaryPromptTest.summaryPrompt_空白類別品名與多幣別_保留格式` |
| `requestOutcome_品項數在上限前後_只截取二百筆` | 接手 | Kotlin `OrderListSummaryPromptTest.summaryPrompt_品項數在上限前後_只列二百筆` |
| `requestOutcome_跨訂單超過上限_略過所有後續品項` | 接手 | Kotlin `OrderListSummaryPromptTest.summaryPrompt_跨訂單超過上限_略過後續品項` |
| `requestOutcome_沒有類別篩選_顯示所有類別範圍` | 接手 | Kotlin `OrderListSummaryPromptTest.summaryPrompt_沒有訂單與類別篩選_完整提示帶空明細` |
| `requestOutcome_指定類別篩選_顯示類別與明細` | 接手 | Kotlin `OrderListSummaryPromptTest.summaryPrompt_指定類別_完整提示帶類別與明細` |

### `OrdersFeatureWriteOutcomeTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `writeOutcome_新增訂單存檔_不自動開啟詳情` | 平台測試 | 導覽：`OrdersCoordinatorSheetTests.receive_表單完成_關閉表單且不開啟詳情` |
| `writeOutcome_新增訂單存檔_保留既有詳情path` | 沒有接手 | `OrdersCoordinatorSheetTests.receive_表單完成_關閉表單且不開啟詳情` 只測沒有開啟詳情的情況。見「缺口的處理」第 4 項 |
| `writeOutcome_編輯既有訂單_保留目前詳情path` | 平台測試 | 導覽：`OrderEditFeesUITests.testOrderSourceSelected_信用卡訂單換到Instagram_重選付款方式後才能存檔`、`OrderEditZhuyinInputUITests.testFocusFromLeft_備註尾端逐鍵注音組字_存檔重開保留原文與候選字`，由詳情開啟編輯，存檔後回到詳情 |
| `writeOutcome_合併完成_標記來源詳情移除`、`writeOutcome_合併結果已有詳情path_標記來源詳情移除` | 平台測試 | 導覽：`OrdersCoordinatorSheetTests.receive_合併完成_只關閉來源訂單的詳情` |
| `writeOutcome_刪除訂單_移除詳情並關閉表單` | 平台測試 | 導覽：`OrdersCoordinatorDetailTests.receive_詳情的訂單移除_關閉詳情`、`OrdersCoordinatorSheetTests.receive_訂單移除_只關閉編輯它的表單` |
| `writeOutcome_寫入失敗_依原因決定是否移除詳情並顯示通知` | 接手 | 合併失敗：Kotlin `OrderEditStoreSaveTest.merge_寫入失敗_顯示合併失敗`、`OrderEditViewStateTests.problem_三種原因_各有自己的說明`。刪除失敗：Kotlin `OrderListStoreTest.send_刪除失敗_顯示刪除失敗`。別處改過或刪除：Kotlin `OrderListStoreTest.send_改狀態衝突_顯示已在別處變更`、Kotlin `OrderListStoreTest.send_改狀態時訂單已刪除_顯示已不存在`、Kotlin `OrderDetailStoreTest.send_變更狀態時訂單已刪除_說明並關閉`、`OrdersCoordinatorDetailTests.receive_詳情說明原因後要求關閉_回到清單並留下說明`、`OrderListNoticeTests.message_每個通知_依語言說明沒有完成的操作` |

### `OrdersLoadFeatureRequestsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `loadRequested_第一次讀取暫停時重複請求_只讀取一次`、`loadRequested_已載入_略過讀取` | 行為不再存在 | 畫面不再要求讀取，每個 Store 訂閱一次資料庫的查詢，變更時自動收到新內容。多個訂閱者只讀一次由 Kotlin `LedgerQueryTest.results_兩個訂閱者_只讀一次而且都收到新訂單` 保護 |
| `loadRequested_讀取失敗_回報錯誤並委派父層`、`loadRequested_失敗後再次請求_清除錯誤並重新讀取` | 接手 | Kotlin `OrderListStoreTest.send_第一次讀取失敗後重試_重新讀取` |
| `refreshRequested_第一次讀取途中收到變更_讀完後再讀一次`、`refreshRequested_重新讀取途中又收到變更_只套用第二次結果` | 接手 | Kotlin `LedgerQueryTest.results_讀取途中多次變更_合併成下一次讀取`、`OrderListViewStateTests.observe_訂單改變_顯示新的內容`。讀取由資料層的查詢負責，途中的變更合併成下一次讀取，最後收到最新內容 |
| `refreshRequested_重新讀取失敗_保留內容並在下次變更再讀` | 接手 | Kotlin `OrderListStoreTest.results_顯示中讀取失敗_保留內容並在出現時重讀`、Kotlin `LedgerQueryTest.results_讀取回傳失敗_來源繼續並在變更後重讀` |

### `OrdersLoadFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `loadRequested_讀取成功_更新共用訂單與載入狀態` | 接手 | Kotlin `OrderListStoreTest.send_開始後資料到齊_顯示內容` |
| `loadRequested_訂單讀取失敗_保留資料並委派錯誤` | 接手 | Kotlin `OrderListStoreTest.send_第一次讀取失敗後重試_重新讀取`、Kotlin `OrderListStoreTest.results_顯示中讀取失敗_保留內容並在出現時重讀`。失敗的文字：`OrderListValueMappingTests.loadState_每種進度_失敗時帶著訊息` 比對正體中文，英文只確認不是空白：`LocalizationCatalogTests.findBlankLocalizations_每個需翻譯條目_中英文值皆非空白` |

### `OrdersLoadStateTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `loadState_訂單已載入_解析為內容狀態` | 接手 | Kotlin `OrderListStoreTest.send_開始後資料到齊_顯示內容`、`OrderListValueMappingTests.loadState_每種進度_失敗時帶著訊息` |
| `loadState_已載入但殘留錯誤訊息_仍解析為內容狀態` | 接手 | Kotlin `OrderListStoreTest.results_顯示中讀取失敗_保留內容並在出現時重讀` |
| `loadState_尚未載入且有錯誤_解析為失敗狀態`、`load_訂單載入失敗_顯示失敗原因` | 接手 | Kotlin `OrderListStoreTest.send_第一次讀取失敗後重試_重新讀取`、`OrderListValueMappingTests.loadState_每種進度_失敗時帶著訊息` |
| `loadState_尚未載入且沒有錯誤_解析為載入狀態` | 接手 | `OrderListStoreFactoryTests.make_共用資料庫_初始狀態是載入中`、`OrderListValueMappingTests.loadState_每種進度_失敗時帶著訊息` |
| `rootRequest_重新載入成功_恢復訂單內容` | 接手 | Kotlin `OrderListStoreTest.send_第一次讀取失敗後重試_重新讀取` |
| `load_重複載入失敗_維持失敗狀態` | 平台測試 | UI 測試：`OrdersLoadFailureUITests.testRetryTapped_訂單每次讀取皆失敗_重新讀取後仍顯示失敗與重試鍵` |
| `rootRequest_失敗後切回訂單分頁_重讀並顯示訂單` | 接手 | Kotlin `OrderListStoreTest.results_顯示中讀取失敗_保留內容並在出現時重讀`、Kotlin `OrderListStoreTest.send_第一次讀取失敗後重試_重新讀取`。畫面出現與按重試走同一段處理，前者由顯示中失敗的案例驗證，第一次讀取失敗由重試的案例驗證 |

### `OrdersPresentationFeatureAISummaryTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `destination_摘要要求關閉_清空目的地並標記關閉中`、`sharedStores_移除時還有關閉要求_補送相同的事件` | 平台測試 | 導覽：`OrdersCoordinatorPromptTests.dismissSheet_AI摘要_移除並關閉一次` |
| `aiSummaryCloseRequested_摘要不在畫面上_沒有作用` | 平台測試 | 導覽：`OrdersCoordinatorPromptTests.receive_AI摘要晚到的關閉要求_不影響表單` |
| `sharedStores_呈現中與等待呈現都有摘要_依序列出`、`sharedStores_其他目的地_沒有共用Store` | 行為不再存在 | 不再列舉畫面上的共用 Store 逐一關閉，每個呈現項目自己持有並關閉 Store，由 `OrdersCoordinatorSheetTests.close_有詳情與sheet_全部關閉` 保護 |

### `OrdersPresentationFeatureDelegateTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `destination_表單請求存檔_轉送存檔請求` | 接手 | Kotlin `OrderEditStoreSaveTest.save_必填齊全_寫入一次並回報新增` |
| `destination_表單請求新增選項_轉送帶表單識別值的寫入請求` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_新增訂單來源_清空付款方式`、Kotlin `OrderEditStoreDialogTest.addOption_關閉後才寫入完成_另一個表單只更新選項` |
| `destination_表單請求新增付款方式_轉送帶目前訂單來源的寫入請求` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_新增付款方式_來源接受並選取` |
| `destination_有訂單來源時新增商品類別_轉送不帶訂單來源的寫入請求` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_一般訂單新增類別_取代選取`、Kotlin `OrderEditStoreDialogTest.addOption_寫入途中_不能關閉也不能儲存` |
| `destination_尚未選訂單來源時新增付款方式_轉送不帶訂單來源的寫入請求` | 行為不再存在 | 選訂單來源之前不能開啟付款方式選擇器，也就不能從那裡新增：Kotlin `OrderEditStoreInputTest.send_選訂單來源與付款方式_帶入費用`、`OrderEditPaymentMethodUITests.testPaymentMethodPickerTapped_未選訂單來源_付款方式列停用並提示先選來源` |
| `destination_合併候選完成_轉送合併候選完成` | 平台測試 | 導覽：`OrdersCoordinatorSheetTests.receive_選好合併的訂單_候選關閉後才呈現確認表單` |
| `destination_確認刪除_清空提示並轉送刪除訂單` | 接手 | Kotlin `OrderListStoreTest.send_確認刪除_刪除一次並通知` |
| `destination_前往開啟設定_清空提示並轉送設定請求` | 接手 | Kotlin `OrderListStoreTest.send_摘要未啟用_提示並可前往設定`、`AppCoordinatorTests.receive_前往AI設定_停在設定頁` |

### `OrdersPresentationFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `present_無目的地_直接設定表單` | 平台測試 | 導覽：`OrdersCoordinatorSheetTests.present_表單_立即呈現` |
| `finishFormClosing_有暫存通知_呈現通知並清空暫存`、`finishFormClosing_無暫存通知_目的地維持清空` | 平台測試 | 導覽：`OrdersCoordinatorPromptTests.alertPlan_sheet開著時有通知_關閉動畫結束後才出現` |
| `finishFormClosing_確認表單已就緒且有暫存通知_先呈現確認表單`、`finishFormClosing_等候合併確認中_不呈現暫存通知` | 平台測試 | 導覽：`OrdersCoordinatorPromptTests.alertPlan_合併換成確認表單的期間_不呈現通知` |
| `presentMergeConfirmation_關閉中_確認表單等候關閉完成`、`presentMergeConfirmation_關閉已完成_直接呈現確認表單` | 平台測試 | 導覽：`OrdersCoordinatorSheetTests.receive_選好合併的訂單_候選關閉後才呈現確認表單`、`OrdersCoordinatorSheetTests.present_前一張還在關閉_等關閉後呈現最後一個` |
| `apply_關閉原訂單的表單_清空目的地並標記關閉中`、`apply_關閉其他訂單_表單維持開啟` | 平台測試 | 導覽：`OrdersCoordinatorSheetTests.receive_訂單移除_只關閉編輯它的表單` |
| `applyOptionAddition_新增選項且表單識別值相符_寫回來源表單` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_新增訂單來源_清空付款方式` |
| `applyOptionAddition_新增選項且表單識別值不符_表單內容不變` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_關閉後才寫入完成_另一個表單只更新選項` |

### `OrdersPresentationFeatureTransitionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `destination_表單關閉_清空目的地並標記關閉中` | 平台測試 | 導覽：`OrdersCoordinatorSheetTests.dismissSheet_表單可以關閉_移除並關閉一次`、`OrdersCoordinatorSheetTests.present_前一張還在關閉_等關閉後呈現最後一個` |
| `notice_提示關閉_只清空通知` | 平台測試 | 導覽：`OrderListViewStateTests.send_手動改成已合併_顯示通知後可以關閉` |
| `destination_刪除確認關閉_釋出暫存通知`、`noticeRequested_刪除確認開啟中_保留確認並暫存通知` | 平台測試 | 導覽：`OrdersAlertPlanTests.init_多項同時存在_依先後只呈現一項` |
| `noticeRequested_表單開啟中_暫存通知且表單維持開啟`、`noticeRequested_合併候選開啟中_暫存通知且表單維持開啟`、`noticeRequested_表單關閉中_暫存通知且目的地維持清空` | 平台測試 | 導覽：`OrdersAlertPlanTests.init_sheet還在畫面上_全部等待`、`OrdersCoordinatorPromptTests.alertPlan_sheet開著時有通知_關閉動畫結束後才出現` |
| `noticeRequested_表單開啟中已有暫存_只保留最新一則` | 接手 | Kotlin `OrderListStoreTest.send_通知還開著又失敗_改成最新的通知`、`OrdersCoordinatorPromptTests.alertPlan_sheet開著時有通知_關閉動畫結束後才出現` |
| `noticeRequested_無表單_直接呈現通知` | 平台測試 | 導覽：`OrdersAlertPlanTests.init_多項同時存在_依先後只呈現一項` |
| `noticeRequested_通知顯示中收到新通知_保留原通知` | 行為不再存在 | 改成換成最新的通知：Kotlin `OrderListStoreTest.send_通知還開著又失敗_改成最新的通知` |
| `mergeCandidateCompleted_合併候選完成_清空目的地並於500ms後送出確認` | 平台測試 | 導覽：`OrdersCoordinatorSheetTests.receive_選好合併的訂單_候選關閉後才呈現確認表單`。改成等關閉動畫結束，不再等 500 毫秒 |
| `noticeRequested_500ms前到達的通知_暫存且確認尚未送出` | 平台測試 | 導覽：`OrdersCoordinatorPromptTests.alertPlan_合併換成確認表單的期間_不呈現通知` |

### `OrdersSharedStateTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `writes_寫入容器複本_原容器同步更新訂單`、`writes_寫入獨立容器_其他容器保留初值` | 行為不再存在 | 訂單不再放在容器的共用記憶體，每個 Store 各自訂閱資料庫。同一個查詢的訂閱者都收到新訂單由 Kotlin `LedgerQueryTest.results_兩個訂閱者_只讀一次而且都收到新訂單` 保護 |

### 缺口的處理

| 項次 | 行為 | 處理 | 測試或理由 |
| --- | --- | --- | --- |
| 1 | 收款為負時不顯示毛利率 | 補測試 | Kotlin `OrderDetailDataTest.toDetailData_實收為負_沒有毛利率` |
| 2 | 合併後保留的照片寫進新訂單 | 補測試 | Kotlin `OrderEditStoreSaveTest.merge_保留兩筆來源的照片_依挑選順序寫入` |
| 3 | AI 摘要使用設定選的模型 | 補測試 | Kotlin `OrderListStoreTest.send_選了其他模型_摘要使用該模型` |
| 4 | 存檔後保留已開啟的詳情 | 補測試 | `OrdersCoordinatorSheetTests.receive_開著詳情時表單完成_保留原本的詳情` |
| 5 | 合併確認保留訂單來源不接受的付款方式 | 補測試 | Kotlin `OrderEditStoreOpenTest.send_合併而來源不接受付款方式_保留付款方式` |
| 6 | 清單先更新、刪除的回覆才到時仍通知父層 | 補測試 | Kotlin `OrderListStoreTest.send_刪除的回覆晚於更新_仍通知訂單移除` |
| 7 | 成本拆解逐項去掉負值 | 補測試 | Kotlin `OrderDetailDataTest.toDetailData_部分項目為負_只列正值` |
| 8 | 類別分組的耗時 | 接受 | 與上一組第 8 項相同 |

## 第 4 組：啟動、鎖定與跨分頁

「沒有接手 (部分)」表示有任何一項斷言沒有接手者，說明欄寫出已經接手的部分，缺的部分在「缺口的處理」。

### `LaunchPersistenceTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `makeDatabase_容器已有資料_讀到同一份資料` | 改名 | `LaunchPersistenceTests.database_容器已有資料_讀到同一份資料` |

### `LedgerMirroringCompositionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `liveValue_已注入_三個Service都寫入共用資料庫並寫回` | 接手 | `LedgerMirroringCompositionTests.writeRunner_三種帳本寫入_都寫入共用資料庫並寫回` |
| `liveValue_切換之後讀取_只使用共用資料庫` | 接手 | `LedgerMirroringCompositionTests.fetch_切換之後讀取_只使用共用資料庫` |

### `BLUITestConfigurationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_帶合成訂單清單旗標_顯示合成訂單清單`、`init_未帶合成訂單清單旗標_不顯示合成訂單清單` | 行為不再存在 | 合成訂單清單只用來在正式的共用訂單清單完成前驗證橋接與效能，畫面、旗標與 Store 都已移除 |

### `BLUITestHarnessMigrationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `applyMigrationPolicy_各種啟動_只有UI測試先匯入並比對` | 接手 | `BLUITestHarnessMigrationTests.applyMigrationPolicy_各種啟動_只有指定遷移的UI測試先匯入並比對`；沒有指定遷移的 UI 測試改成直接寫入共用資料庫，由 `BLUITestConfigurationTests.shouldSeedSharedDatabase_各種啟動_只有沒指定遷移的UI測試直接寫入` 與 `BLUITestSeedSwitchTests.prepare_沒有指定遷移_直接寫入而不匯入也不比對` 驗證 |

### `BLUITestSeedCategoryFilterTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `seed_本月信用卡選美妝與書籍_回傳四筆` | 接手 | 種子的內容：`BLUITestSeedCategoryFilterTests.seed_本月信用卡的美妝與書籍_只有四筆訂單符合`；篩選的計算：Kotlin `OrderListDataTest.refiltered_全部條件同時套用_只保留完整符合` |
| `seed_不限條件_回傳全部十筆` | 接手 | `BLUITestSeedCategoryFilterTests.seed_分類篩選情境_讀回三個開團與十筆訂單`、`BLUITestSeedCategoryFilterTests.seed_分類篩選情境_十筆訂單都已確認`；不篩選時全部列出：Kotlin `OrderListDataTest.refiltered_沒有篩選與空白搜尋_保留帳本順序` |

### `SyntheticOrderListLaunchTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `makeHandle_帶合成訂單清單旗標_回傳handle`、`makeHandle_沒有要求_回傳nil` | 行為不再存在 | 合成訂單清單已移除，沒有這個啟動入口 |

### `SyntheticOrderListMappingTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `makeViewState_正規化的金額_換算成數值` | 平台測試 | 狀態換成 Swift 值：`OrderListViewStateTests.init_有商品的訂單_欄位逐一對映` |
| `makeViewState_列的金額格式錯誤_顯示空值並記一筆fault` | 沒有接手 (部分) | 讀不懂時沒有值並記一次由 `SharedFieldReaderTests.decimal_格式錯誤_沒有值並記下欄位名稱`、`SharedFieldReaderTests.decimal_同一欄位重複讀不懂_只記一次` 驗證；正式訂單清單的列沒有套用這個規則的測試，見「缺口的處理」第 6 項 |
| `makeViewState_搜尋後清空_列的內容不變` | 平台測試 | 狀態換成 Swift 值：`OrderListViewStateTests.send_搜尋後清空_區段與列的內容不變` |
| `makeViewState_資料改變_使用新的列` | 平台測試 | 狀態換成 Swift 值：`OrderListViewStateTests.observe_訂單改變_顯示新的內容`、`SharedRowCacheTests.prepare_重新建立過列_丟棄並放開之前的列` |

### `SyntheticOrderListStoreTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `currentState_列建立完成_依日期分組` | 接手 | `OrderListViewStateTests.init_不同日期的訂單_依日期分組並由新到舊`、Kotlin `OrderListDataTest.sections_午夜邊界與未排序訂單_依日分組並由新到舊` |
| `send_逐字輸入搜尋文字_完整輸入時符合507列` | 接手 | 搜尋的結果：Kotlin `OrderListDataTest.refiltered_搜尋各欄位_只符合可搜尋的欄位`；逐字輸入沿用同一列：`OrderListStoreBridgeTests.send_搜尋文字_沿用同一個列物件`、Kotlin `OrderListDataTest.refiltered_輸入搜尋文字前後_同一列是同一個物件`。507 是合成資料的筆數，資料已移除 |
| `send_重新建立列_完成前保留原本的列` | 接手 | `OrderListStoreBridgeTests.send_改變訂單狀態_新的列完成前保留原本的列` |
| `currentState_同一個狀態_取得同一個物件` | 接手 | `CustomersStoreBridgeTests.currentState_同一個狀態_取得同一個物件` (所有共用 Store 用同一種橋接) |
| `observe_停止收集後送出再重新收集_恰好收到一次` | 接手 | `SharedStoreHostTests.observe_停止訂閱期間發出的輸出_重新訂閱後交出一次`、`OrderListStoreBridgeTests.close_有還沒取走的輸出_關閉後沒有輸出` |
| `body_兩個view顯示同一個Store_輸出合計交付一次` | 接手 | `SharedStoreContainerViewTests.body_同一個handle的兩個view_輸出只交給父層一次` |
| `send_頭尾有空白的文字_原樣保留且儲存時去除` | 接手 | 輸入時保留尾端空白：`OrderEditBindingsTests.bindings_寫入文字與選單_立即讀回新值`；儲存時去除：Kotlin `OrderEditStoreSaveTest.save_必填齊全_寫入一次並回報新增` |
| `amountBinding_依序寫入整數與小數_保存正規化的字串` | 平台測試 | 數字欄還沒解析的文字：`OrderEditBindingsTests.number_寫入每個金額欄_只改自己的欄位`；輸入到一半的文字與讀出的數值由 Kotlin `OrderEditStoreInputTest.send_金額欄輸入中_保留文字並讀出目前的數值` 驗證 |
| `amountBinding_金額格式錯誤_不可編輯也不可儲存` | 平台測試 | 狀態換成 Swift 值：`OrderEditViewStateTests.canSave_收款金額讀不懂_不能編輯也不能儲存`、`OrderEditBindingsTests.number_不是數字或讀不懂_沒有綁定` |

### `LateWriteFailureClientTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `counts_沒有失敗_先送出零` | 接手 | 沒有失敗時從零開始：Kotlin `AppSessionLaunchTest.makeAppSessionStore_平台還在判斷_第一個狀態是判斷中`；建立前已經有失敗也收得到：Kotlin `AppSessionLateFailureTest.makeAppSessionStore_建立前已經有失敗_仍然告知` |

### `LedgerChangeClientTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `changes_寫入一筆_收到較大序號時寫回已排入` | 接手 | Kotlin `LedgerWriterTest.write_已接上掛勾_寫回排好之後變更序號才前進` |

### `LedgerRefreshGateTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `requestRefresh_沒有載入過_不處理` | 接手 | Kotlin `LedgerQueryTest.results_訂閱者離開後新增訂單再訂閱_第一份結果含有新訂單` (沒有訂閱者時收到變更不讀取) |
| `requestRefresh_序號不大於讀取序號_不處理`、`requestRefresh_第一次載入中_記下補讀`、`restartRefresh_不能讀取_記下補讀`、`finishRead_第一次載入途中有通知_套用後重讀`、`finishRead_第一次載入序號落後_套用後重讀`、`finishRead_序號落後_再讀` | 接手 | Kotlin `LedgerQueryTest.results_讀取途中多次變更_合併成下一次讀取` (斷言讀取次數，已經讀進來的變更不會再多讀一次) |
| `requestRefresh_序號較新_記下目前序號並讀取`、`finishRead_第一次載入沒有過時_套用`、`finishRead_重新讀取成功_套用` | 接手 | Kotlin `LedgerQueryTest.results_兩個訂閱者_只讀一次而且都收到新訂單` |
| `requestRefresh_讀取序號已清空_讀取`、`finishRead_重新讀取失敗_清掉序號` | 接手 | 失敗後可以再讀：Kotlin `LedgerQueryTest.results_讀取回傳失敗_來源繼續並在變更後重讀`、Kotlin `LedgerQueryTest.reloadAfterFailure_重讀失敗後_補讀一次而且之後不再讀取`；失敗時保留內容：Kotlin `OrderListStoreTest.results_顯示中讀取失敗_保留內容並在出現時重讀` |
| `restartRefresh_序號沒有變大_仍然讀取` | 接手 | Kotlin `LedgerQueryTest.reload_帳本沒有變更_重新讀取一次` |
| `restartRefresh_沒有載入過_不處理` | 行為不再存在 | 寫入端不再要求重讀，寫入完成由變更序號通知；只有正在訂閱的畫面會要求重讀，不會有還沒載入就重讀的情況 |
| `requestRefresh_暫停重讀_記下補讀`、`finishRead_暫停重讀_丟棄` | 行為不再存在 | 寫入時不再先改記憶體裡的內容，所以沒有等待寫入回應時暫停重讀的狀態。寫入與重讀交錯時最後的內容由 Kotlin `OrderDetailStoreTest.send_寫入完成時正在整理更新的內容_最後顯示更新的內容` 驗證 |

### `AppLockFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `scenePhaseChanged_進入背景且保護已啟用_鎖定內容` | 接手 | Kotlin `AppSessionLockTest.send_解鎖後進入背景再回來_上鎖並重新驗證` |
| `scenePhaseChanged_進入背景且保護未啟用_維持未鎖定` | 接手 | Kotlin `AppSessionLockTest.send_沒有啟用鎖定_不上鎖也不驗證` |
| `scenePhaseChanged_回到前景且鎖定中驗證成功_解除鎖定並送出回前景委派` | 接手 | 解鎖：Kotlin `AppSessionLockTest.send_回到前景且鎖住_驗證成功後解鎖`；回到前景的後續工作：Kotlin `AppSessionLaunchTest.send_資料可用後回到前景_要求補讀失敗的內容`、`AppSessionTests.changeScenePhase_主內容可以出現_回到前景才要求比對` |
| `scenePhaseChanged_驗證理由_依系統語言傳入` | 接手 | `AppSessionStoreFactoryTests.send_啟用保護後回到前景_以系統語言的理由驗證` |
| `scenePhaseChanged_回到前景且鎖定中驗證失敗_維持鎖定並標示失敗` | 接手 | Kotlin `AppSessionLockTest.send_解鎖驗證失敗_維持鎖定並記下失敗`、Kotlin `AppSessionLockTest.send_解鎖驗證取消_維持鎖定並記下失敗`、`AppSessionStoreFactoryTests.send_驗證沒有通過_維持鎖定並可以再試` |
| `scenePhaseChanged_回到前景且未鎖定_只更新辨識類型並送出回前景委派` | 接手 | Kotlin `AppSessionLockTest.send_回到前景_更新生物辨識種類`、Kotlin `AppSessionLaunchTest.send_資料可用後回到前景_要求補讀失敗的內容`；畫面值由 `AppSessionViewStateTests.init_生物辨識種類_逐一對映` 驗證 |
| `scenePhaseChanged_轉為非作用中_狀態不變也不送委派` | 沒有接手 (部分) | 已解鎖時不上鎖：Kotlin `AppSessionLockTest.send_解鎖後暫時不能操作_不上鎖`；鎖定中暫時不能操作時不驗證沒有測試，見「缺口的處理」第 7 項；不要求比對由 `AppSessionTests.changeScenePhase_主內容可以出現_回到前景才要求比對` 驗證，不補讀由 Kotlin `AppSessionLaunchTest.send_資料可用後回到前景_要求補讀失敗的內容` 驗證 (使用中以外的階段走同一個分支) |
| `retryUnlockTapped_先前驗證失敗_解除鎖定` | 接手 | Kotlin `AppSessionLockTest.send_失敗後重試_清掉失敗並解鎖` |
| `retryUnlockTapped_保護未啟用_維持原狀` | 接手 | Kotlin `AppSessionLockTest.send_沒有鎖住時要求解鎖_不驗證` |

### `CampaignLoadFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `loadRequested_重複要求且有過期開團_只讀一次且不寫入` | 接手 | 只讀一次：Kotlin `LedgerQueryTest.results_兩個訂閱者_只讀一次而且都收到新訂單`；不寫入改由型別保證，其他畫面拿到的是唯讀的查詢，自動結單只在開團清單：Kotlin `CampaignListStoreTest.results_第一次讀取_只停止結單日已過的開團` |
| `loadRequested_讀取失敗後再次要求_保留內容並再讀一次` | 接手 | Kotlin `CampaignListStoreTest.results_讀到過之後開團讀取失敗_保留原本的內容並可重新讀取` |
| `loadRequested_已載入_不讀取` | 接手 | Kotlin `LedgerQueryTest.results_已有訂閱者時加入_立刻收到最新的結果` |
| `refreshRequested_第一次讀取途中收到變更_讀完後再讀一次` | 接手 | Kotlin `LedgerQueryTest.results_讀取途中多次變更_合併成下一次讀取`；第一次讀取失敗時由 Kotlin `LedgerQueryTest.results_讀取回傳失敗_來源繼續並在變更後重讀` 驗證 |
| `refreshRequested_從未載入_不讀取且首次載入包含變更` | 接手 | Kotlin `LedgerQueryTest.results_訂閱者離開後新增訂單再訂閱_第一份結果含有新訂單` |
| `refreshRequested_載入後收到變更_重新讀取` | 接手 | Kotlin `LedgerQueryTest.results_兩個訂閱者_只讀一次而且都收到新訂單`；重讀失敗保留內容由 Kotlin `CampaignListStoreTest.results_讀到過之後開團讀取失敗_保留原本的內容並可重新讀取` 驗證 |

### `LaunchBlockFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `resolutionTapped_重試或還原_直接交給上層` | 接手 | Kotlin `AppSessionResolutionTest.send_選擇不需確認的處置_立刻交給平台執行`、`LaunchSelectionTests.code_每一件事_還原成同一件事並帶著條件`、`MigrationLaunchPreparerTests.resolve_交給引擎的動作_帶著原因並等到做完` |
| `resolutionTapped_可能看不到部分資料_確認後才交給上層` | 接手 | `AppSessionStoreFactoryTests.send_可能看不到部分資料_同意之後才執行`、Kotlin `AppSessionResolutionTest.send_選擇需要確認的處置_只顯示確認訊息`、Kotlin `AppSessionResolutionTest.send_關閉確認訊息_停在處置畫面且不執行`；說明文字由 `LaunchBlockReasonTests.confirmationMessage_可能看不到部分資料的動作_依原因說明後果` 驗證 |
| `resolutionTapped_復原SwiftData_只有打不開時才交給上層` | 接手 | `LaunchBlockTests.resolutions_兩個資料庫都打不開_先復原SwiftData`、`LaunchBlockTests.resolutions_SwiftData正常_由原因決定`、Kotlin `AppSessionResolutionTest.send_選擇沒有列出的處置_不執行` |
| `resolutionTapped_上次沒有通過驗證_清除說明` | 接手 | Kotlin `AppSessionResolutionTest.send_沒通過後再次選擇_清掉提示` |
| `resolutionTapped_這個原因沒有的動作_不執行` | 接手 | Kotlin `AppSessionResolutionTest.send_選擇沒有列出的處置_不執行` |
| `migrationStatusButtonTapped_沒有切換_先交給上層解鎖` | 接手 | Kotlin `AppSessionResolutionTest.send_鎖定時開啟狀態頁_解鎖成功後開啟` |
| `migrationStatusUnlocked_打開狀態頁_關閉或進背景時收起` | 接手 | `AppSessionStoreFactoryTests.send_打開狀態頁_解鎖後打開並在進入背景時收起`、Kotlin `AppSessionResolutionTest.send_鎖定時開啟狀態頁_解鎖成功後開啟` (含關閉)、Kotlin `AppSessionResolutionTest.send_狀態頁開著時進入背景_關閉狀態頁`；狀態頁帶著阻擋原因：`AppSessionTests.makeMigrationStatusModel_由阻擋畫面打開_帶著原因與相同的操作` |
| `sceneEnteredBackground_確認視窗_保留` | 接手 | Kotlin `AppSessionResolutionTest.send_確認訊息開著時進入背景_保留確認訊息` |
| `migrationStatus_其他阻擋原因_不打開` | 接手 | Kotlin `AppSessionResolutionTest.send_沒有狀態頁入口時要求開啟_不開啟也不驗證`、`LaunchExplanationTests.selections_各種說明_決定可以選的事與狀態頁入口` |

### `PersistenceFailureFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `recoveryTapped_尚未確認復原_只呈現確認視窗` | 沒有接手 (部分) | 只詢問而不執行：Kotlin `AppSessionResolutionTest.send_選擇需要確認的處置_只顯示確認訊息`、`AppSessionViewStateTests.init_要由使用者決定_選擇阻擋或失敗畫面`；確認視窗的文字與按鈕沒有斷言，見「缺口的處理」第 5 項 |
| `destination_取消確認視窗_維持阻斷且不搬移檔案` | 沒有接手 (部分) | 取消後不執行：Kotlin `AppSessionResolutionTest.send_關閉確認訊息_停在處置畫面且不執行`、`AppSessionStoreFactoryTests.send_選擇復原後取消_回到阻擋畫面`；畫面的取消按鈕送出哪些意圖沒有斷言，見「缺口的處理」第 5 項 |
| `destination_確認復原且隔離完成_要求重新啟動` | 接手 | `MigrationLaunchPreparerTests.resolve_復原SwiftData_搬移一次後要求重新啟動`、`AppSessionStoreFactoryTests.send_確認復原_停在失敗畫面直到要求重新啟動` |
| `destination_確認復原但隔離目錄建立或解析失敗_顯示原因並維持阻斷` | 接手 | `MigrationLaunchPreparerTests.resolve_搬移失敗_說明原因並可以再試`、`AppSessionStoreFactoryTests.send_復原失敗後放棄_說明原因再回到阻擋畫面` |

### `RootFeatureAISummaryProjectionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `orders_初始偏好啟用摘要_第一個摘要使用初始模型`、`orders_偏好改動後重新開啟摘要_使用新模型` | 沒有接手 (部分) | 提示與開啟摘要：Kotlin `OrderListStoreTest.send_摘要已啟用_送出提示`、Kotlin `OrderListSummaryPromptTest.summaryPrompt_沒有訂單與類別篩選_完整提示帶空明細`、`OrdersCoordinatorPromptTests.receive_要求AI摘要_呈現摘要`、`AISummaryStoreFactoryTests.make_串流送出兩段文字_請求內容正確且文字到達畫面`；使用設定選的供應商與模型沒有測試，見「缺口的處理」第 2 項 |
| `more_偏好改動時已開啟的摘要_保留原本的Store` | 行為不再存在 | 摘要的 Store 只在建立時收到供應商與模型，不訂閱偏好，設定改變不會走到已開啟的摘要 |
| `orders_點摘要的關閉_收起sheet並關閉Store一次` | 平台測試 | 導覽：`AISummaryStoreFactoryTests.send_點關閉_交出關閉要求`、`OrdersCoordinatorPromptTests.receive_AI摘要晚到的關閉要求_不影響表單`、`OrdersCoordinatorPromptTests.dismissSheet_AI摘要_移除並關閉一次` |
| `orders_滑掉摘要時還有輸出_補送相同的事件並關閉Store` | 平台測試 | 導覽：`OrdersCoordinatorPromptTests.dismissSheet_AI摘要_移除並關閉一次` |

### `RootFeatureAppShellTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `more_設定改語言_殼層偏好同步` | 平台測試 | 語言套用在畫面的環境值：`AppCoordinatorTests.receive_設定頁改變語言_所有視窗都更新`、`AppLanguageSettingTests.preferencesChanged_語言改變_換成新的語言` |
| `more_設定關閉App鎖定_鎖定投影同步為關閉` | 接手 | Kotlin `AppSessionLockTest.send_關閉鎖定設定_解鎖且之後不上鎖` |
| `more_設定啟用App鎖定_鎖定投影啟用而且不鎖定` | 接手 | Kotlin `AppSessionLockTest.send_啟用鎖定設定_進入背景才鎖定` |

### `RootFeatureCampaignLoadingTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `orders_啟動與訂單分頁同時載入_開團只讀一次且不寫入` | 接手 | Kotlin `LedgerQueryTest.results_兩個訂閱者_只讀一次而且都收到新訂單`；不寫入改由唯讀的查詢保證，自動結單只在開團清單：Kotlin `CampaignListStoreTest.results_第一次讀取_只停止結單日已過的開團` |
| `refresh_開團第一次讀取失敗後_再讀一次並同步訂單頁` | 接手 | Kotlin `DashboardStoreTest.results_開團讀取失敗_統計照常顯示而且再次出現時重新讀取`、Kotlin `InsightsStoreTest.results_開團讀取失敗_統計照常顯示而且再次出現時重新讀取`；其他畫面同時收到：Kotlin `LedgerQueryTest.results_兩個訂閱者_只讀一次而且都收到新訂單` |

### `RootFeatureCampaignStoreTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `gateChanged_離開就緒再回來_關閉全部並建立新的清單` | 平台測試 | 導覽與 Store 的生命週期：`AppCoordinatorSessionTests.dataAvailabilityChanged_變成不能使用再恢復_關閉後重新建立`、`CampaignsCoordinatorTests.close_有詳情與表單_全部關閉` |
| `campaigns_換詳情與返回清單_只關閉離開的詳情` | 平台測試 | 導覽：`CampaignsCoordinatorTests.showDetail_另一個開團_取代目前的詳情`、`CampaignsCoordinatorTests.selectCampaign_返回清單_關閉詳情並處理等待中的輸出`、`CampaignsCoordinatorTests.receive_詳情要求關閉_只關閉送出的那一個` |
| `campaigns_刪除開團_兩條路徑得到同一個事件` | 行為不再存在 | 畫面不再通知訂單同步，開團與訂單在同一個資料庫交易更新。更新的結果由 Kotlin `CampaignLedgerTest.removeCampaign_有提醒與沒有提醒_回傳事件識別碼或null` 驗證 |
| `campaigns_表單改名_兩條路徑得到同一個事件` | 行為不再存在 | 同上。更新的結果由 Kotlin `CampaignLedgerTest.renameCampaign_訂單屬於這個開團_開團與訂單一起改名` 驗證 |

### `RootFeatureCampaignsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `campaigns_根功能更新開團_既有清單引用讀到新值` | 接手 | Kotlin `LedgerQueryTest.results_兩個訂閱者_只讀一次而且都收到新訂單`、Kotlin `LedgerQueriesTest.makeLedgerQueries_各有一筆資料_各自讀到自己的內容`；訂單清單用讀到的開團分組：`OrderListViewStateTests.send_開啟篩選面板_帶入條件與類別分組` (從共用資料庫讀開團)；開團內容改變後重新分組由 Kotlin `OrderListFilterTest.receivingData_面板開著_分組更新暫存保留` 驗證 |
| `campaigns_表單儲存改名_同步更新多開團訂單` | 接手 | Kotlin `CampaignLedgerTest.renameCampaign_訂單屬於這個開團_開團與訂單一起改名`、`SharedCampaignLedgerTests.renameCampaign_訂單使用舊名稱_一起更新`；兩邊都不更新的失敗情境由 Kotlin `CampaignRepositoryTest.renameCampaign_改寫訂單失敗_開團與訂單都是舊名稱` 驗證。名稱前後的空白改成儲存前去掉：Kotlin `CampaignEditFormStoreTest.send_改名_改用改名寫入並通知改名`；舊名稱先去空白再比對是記憶體同步才有的步驟，現在照開團保存的名稱比對 |
| `campaigns_刪除開團_清除目標訂單的歸屬` | 接手 | Kotlin `CampaignLedgerTest.removeCampaign_有提醒與沒有提醒_回傳事件識別碼或null`、`SharedCampaignLedgerTests.removeCampaign_有提醒的開團_交回行事曆事件並清理訂單` |
| `campaigns_詳情切換收款_寫入目標訂單並更新訂單來源` | 接手 | 寫入：Kotlin `CampaignDetailStoreTest.send_切換收款_寫入相反狀態`；其他畫面更新：Kotlin `LedgerQueryTest.results_兩個訂閱者_只讀一次而且都收到新訂單` |
| `tabSelected_由訂單切回開團_詳情與未收款篩選維持原樣` | 平台測試 | 導覽：`AppCoordinatorTests.select_切換所有分頁再回來_保留每個分頁的堆疊`、`CampaignsCoordinatorTests.receive_切換只看未收款_之後開啟的詳情沿用`、`RootNavigationContinuityUITests.testTabSelected_開團詳情已套用未收款篩選_往返分頁後篩選保留` |

### `RootFeatureCascadeTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `campaigns_收到開團刪除或改名委派_轉送請求後由寫入子層同步` | 接手 | 不再轉送，在資料庫交易裡一起更新；同一筆訂單的其他開團保留：Kotlin `CampaignLedgerTest.renameCampaign_訂單屬於這個開團_開團與訂單一起改名`、Kotlin `CampaignLedgerTest.removeCampaign_有提醒與沒有提醒_回傳事件識別碼或null` |

### `RootFeatureCurrencyCodesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `task_快取包含三種幣別_共用清單更新為快取內容` | 接手 | 沒有共用清單，各畫面自己讀快取：Kotlin `OrderEditStoreOpenTest.results_主檔訂單與幣別_組成選項`、Kotlin `SettingsStoreTest.send_讀到幣別清單_排序並補上預設幣別`、Kotlin `FxStoreTest.results_讀到幣別清單_補上來源幣別並排序` |
| `task_幣別快取讀取失敗_共用清單維持原值` | 接手 | Kotlin `SettingsStoreTest.send_讀取幣別清單失敗_保留原本的清單`、Kotlin `FxStoreTest.results_讀取幣別清單失敗_保留原本的清單`、Kotlin `QuoteStoreTest.results_讀取幣別清單失敗_保留原本的清單`、Kotlin `CurrencyCatalogProviderTest.cachedCodesOrEmpty_平台丟出錯誤_回傳空清單` |
| `task_幣別快取回傳空清單_共用清單維持原值` | 接手 | Kotlin `SettingsStoreTest.send_讀到空的幣別清單_保留原本的清單` |
| `task_幣別刷新失敗_仍讀取既有快取並更新共用清單` | 接手 | 快取保留而且讀得到：`CurrencyMetadataServiceRefreshTests.refreshIfStale_API傳輸失敗_保留錯誤與既有快取`；不影響主內容：`AppSessionTests.viewState_更新幣別失敗_主內容不受影響` |

### `RootFeatureDeepLinksTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `dashboardOutput_點選總覽開團_切至開團頁並推入該團詳情` | 平台測試 | 導覽：`AppCoordinatorTests.navigate_開團詳情_切到開團分頁並推入詳情`、`DashboardCoordinatorTests.receive_總覽的輸出_目的地交給根Coordinator`；送出的目的地由 Kotlin `DashboardStoreTest.send_點選開團_輸出前往該開團的詳情` 驗證 |
| `dashboardOutput_點選的開團已不存在_只切至開團頁` | 平台測試 | 導覽：`AppCoordinatorTests.navigate_全部開團_只切換分頁`；判斷由 Kotlin `DashboardStoreTest.send_點選已不存在的開團_輸出前往開團清單` 驗證 |
| `more_前往開團詳情_切至開團頁並推入該團詳情` | 平台測試 | 導覽：`AppCoordinatorTests.navigate_開團詳情_切到開團分頁並推入詳情`、`MoreCoordinatorTests.select_客戶頁離開時有等待中的輸出_送達一次` |
| `dashboardOutput_點選新增訂單_切至訂單頁並開啟表單` | 平台測試 | 導覽：`AppCoordinatorTests.receive_總覽要新增訂單_切到訂單分頁並呈現表單` |
| `dashboardOutput_點選檢視全部訂單_切至訂單頁` | 平台測試 | 導覽：`AppCoordinatorTests.receive_總覽前往全部訂單_只切換分頁` |
| `dashboardOutput_總覽要求重新整理_經主檔目錄後請求訂單且不重讀設定` | 接手 | Kotlin `DashboardStoreTest.send_讀取失敗後隔天重試_重新讀取並以當時的日期計算` (含不重讀設定)；先主檔再訂單的順序不再存在，兩個查詢各自讀取 |
| `insightsOutput_點選洞察開團_切至開團頁並推入該團詳情` | 平台測試 | 導覽：`AppCoordinatorTests.navigate_開團詳情_切到開團分頁並推入詳情`、`InsightsCoordinatorTests.receive_分析的輸出_目的地交給根Coordinator` |
| `insightsOutput_點選洞察分類_切至訂單頁並篩選分類` | 沒有接手 (部分) | 切換分頁：`AppCoordinatorTests.receive_分析頁選擇類別_列出該類別的訂單`；套用新類別：Kotlin `OrderListFilterTest.categoryOrdersRequested_有搜尋_改成只看該類別`；原本已選其他類別時要換掉沒有測試，見「缺口的處理」第 1 項 |
| `more_前往資料遷移狀態_切至更多頁並推入設定頁` | 平台測試 | 導覽：`AppCoordinatorTests.navigate_資料遷移狀態頁_在設定頁之上推入` |
| `orders_更多頁為空時前往開啟人工智慧設定_推入唯一設定頁` | 平台測試 | 導覽：`AppCoordinatorTests.receive_前往AI設定_停在設定頁`、`MoreCoordinatorTests.select_設定頁_以App提供的內容建立一次`；提示與前往設定由 Kotlin `OrderListStoreTest.send_摘要未啟用_提示並可前往設定` 驗證 |
| `orders_更多頁已有頁面時前往開啟人工智慧設定_只留設定頁` | 平台測試 | 導覽：`AppCoordinatorTests.receive_前往AI設定_停在設定頁`、`MoreCoordinatorTests.select_改選另一個工具_取代並關閉前一個` |
| `orders_更多頁已開啟設定時前往人工智慧設定_保留既有設定頁` | 平台測試 | 導覽：`AppCoordinatorTests.receive_前往AI設定_停在設定頁`、`MoreCoordinatorTests.select_重選同一個工具_保留原本的Store` |

### `RootFeatureDefaultCurrencyTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `orders_預設日圓開新訂單_草稿為日圓且未修改`、`dashboardOutput_預設日圓開新訂單_草稿為日圓且未修改`、`orders_預設改為日圓後開新訂單_只影響之後的新草稿` | 接手 | Kotlin `OrderEditStoreOpenTest.send_新增訂單_以現在時間與預設幣別建立空白表單` (開啟時讀取當時的偏好)；兩個入口用同樣的內容：`AppCoordinatorTests.receive_總覽與訂單分頁新增訂單_以同樣的內容建立表單` |
| `orders_預設日圓編輯既有韓圓訂單_保留韓圓` | 接手 | Kotlin `OrderEditStoreOpenTest.send_編輯既有訂單而有預設幣別_保留訂單幣別` |
| `orders_預設日圓合併確認韓圓訂單_保留韓圓` | 接手 | Kotlin `OrderEditStoreOpenTest.send_合併兩筆訂單_依合併規則算出表單` |
| `more_改預設幣別時已開草稿_維持原幣別` | 行為不再存在 | 表單只在開啟時讀一次預設幣別，不訂閱偏好，設定改變不會走到已開啟的表單 |

### `RootFeatureDetailNavigationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `insightsOutput_詳情已有訂單時開類別深連結_清空路徑而不改開其他訂單`、`insightsOutput_類別導覽排除仍存在詳情_清空路徑` | 平台測試 | 導覽：`OrdersCoordinatorDetailTests.showOrders_類別的訂單不包含詳情_立刻收合` |
| `insightsOutput_類別導覽命中目前詳情_保留路徑識別值` | 平台測試 | 導覽：`OrdersCoordinatorDetailTests.showOrders_客戶的訂單仍包含詳情_保留詳情` (類別與客戶走同一段判斷)、`OrdersCoordinatorDetailTests.receive_篩選後仍列出_保留詳情` |

### `RootFeatureForegroundTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `appLock_回到前景_辨識類型同步而且設定頁不重建` | 接手 | 辨識類型：Kotlin `AppSessionLockTest.send_回到前景_更新生物辨識種類`；設定頁不重建：回到前景不經過更多頁，離開頁面才關閉由 `MoreCoordinatorTests.select_開啟再返回_只建立與關閉自己的Store` 驗證 |
| `appLock_跨午夜後回到前景_訂單日期脈絡改為新的一天` | 沒有接手 (部分) | 收到前景事件後更新日期：Kotlin `OrderListDataTest.receivingData_跨午夜_今天改為昨天`、Kotlin `OrderListStoreTest.events_跨月回到前景_送出排除的訂單`、`SharedAppEnvironmentEventsTests.observe_兩種來源_送出對應的事件`；App 進入前景時送出事件沒有測試，見「缺口的處理」第 4 項 |
| `appLock_訂單重讀失敗後回到前景_補讀一次並顯示新內容`、`didBecomeActive_開團第一次讀取失敗過_再讀一次` | 沒有接手 (部分) | 回到前景時要求補讀：Kotlin `AppSessionLaunchTest.send_資料可用後回到前景_要求補讀失敗的內容`；單一查詢失敗過才再讀：Kotlin `LedgerQueryTest.reloadAfterFailure_重讀失敗後_補讀一次而且之後不再讀取`；兩段之間的接線沒有測試，見「缺口的處理」第 3 項 |
| `task_停在前景跨日_訂單日期脈絡改為新的一天` | 接手 | `SharedAppEnvironmentEventsTests.observe_兩種來源_送出對應的事件`、Kotlin `AppEnvironmentEventBusTest.events_兩個收集者_只訂閱一次且都收到`、Kotlin `OrderListDataTest.receivingData_跨午夜_今天改為昨天` |
| `appLock_跨月後回到前景_清空被本月篩選排除的訂單詳情` | 沒有接手 (部分) | Kotlin `OrderListStoreTest.events_跨月回到前景_送出排除的訂單`、`OrdersCoordinatorDetailTests.receive_跨日後日期區間多排除訂單_只收合這次排除的`；App 進入前景時送出事件沒有測試，見「缺口的處理」第 4 項 |
| `launch_系統時間變更跨月_清空被本月篩選排除的訂單詳情` | 平台測試 | 導覽：`OrdersCoordinatorDetailTests.receive_跨日後日期區間多排除訂單_只收合這次排除的`；時間變更的事件與排除的判斷由 `SharedAppEnvironmentEventsTests.observe_兩種來源_送出對應的事件`、Kotlin `OrderListStoreTest.events_跨月回到前景_送出排除的訂單` 驗證 (兩種事件走同一段處理) |

### `RootFeatureLateWriteFailureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `lateWriteFailures_沒有呈現任何畫面_顯示通知` | 平台測試 | 通知的時機由畫面呈現決定，留在 Coordinator：`AppCoordinatorLateFailureTests.updateLateFailureNotice_沒有其他呈現_顯示一次` |
| `lateWriteFailures_sheet呈現中兩次失敗_關閉後顯示一個通知` | 平台測試 | 同上：`AppCoordinatorLateFailureTests.updateLateFailureNotice_表單開著時兩次失敗_關閉後通知一次` |
| `lateWriteFailures_共用Store的畫面呈現中_關閉後顯示通知` | 平台測試 | 同上：`AppCoordinatorLateFailureTests.updateLateFailureNotice_表單開著時兩次失敗_關閉後通知一次`、`AppCoordinatorTests.isPresentingModal_其他分頁有表單_回報呈現中` |
| `lateWriteFailures_等待期間又開啟畫面_關閉後顯示通知` | 平台測試 | 同上：`AppCoordinatorLateFailureTests.updateLateFailureNotice_等待期間又開啟畫面_關閉後才顯示` |

### `RootFeatureLaunchBlockTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_狀態檔較新_只呈現需要較新版本` | 接手 | `AppSessionStoreFactoryTests.make_狀態檔較新_第一個畫面就阻擋` |
| `gateChanged_準備之後才知道要復原SwiftData_呈現持久層失敗畫面` | 接手 | `AppSessionStoreFactoryTests.make_準備之後SwiftData打不開_顯示失敗畫面` |
| `recoverLegacyStore_選擇復原後取消_回到阻擋畫面` | 接手 | `AppSessionStoreFactoryTests.send_選擇復原後取消_回到阻擋畫面` |
| `recoverLegacyStore_確認復原_搬移檔案後要求重新啟動` | 接手 | `AppSessionStoreFactoryTests.send_確認復原_停在失敗畫面直到要求重新啟動`、`MigrationLaunchPreparerTests.resolve_復原SwiftData_搬移一次後要求重新啟動` |
| `task_主內容還不能出現_不載入資料`、`task_SwiftData打不開_不載入資料` | 接手 | `AppCoordinatorSessionTests.dataAvailabilityChanged_資料還不能使用_不建立Store` (讀取由各畫面的 Store 開始，沒有 Store 就不讀取)、`AppSessionTests.changeScenePhase_主內容不能出現_不要求比對`、`AppSessionTests.viewState_主內容可以出現_依序要求啟動工作` |
| `unlockRequired_已經解鎖_直接交給引擎` | 接手 | Kotlin `AppSessionResolutionTest.send_已經解鎖時選擇要解鎖的處置_直接執行` |
| `unlockRequired_App鎖定_通過驗證才交給引擎` | 接手 | Kotlin `AppSessionResolutionTest.send_鎖定時解鎖成功_執行一次後顯示主內容`、Kotlin `AppSessionResolutionTest.send_鎖定時驗證失敗_不執行並提示`、Kotlin `AppSessionResolutionTest.send_鎖定時取消驗證_不執行並提示` |
| `migrationStatusButtonTapped_App鎖定_通過驗證才打開` | 接手 | Kotlin `AppSessionResolutionTest.send_鎖定時開啟狀態頁_解鎖成功後開啟`、Kotlin `AppSessionResolutionTest.send_開啟狀態頁時驗證失敗_不開啟並提示` |
| `unlockRequired_已經在驗證_等那一次的結果` | 接手 | Kotlin `AppSessionResolutionTest.send_驗證中選擇要解鎖的處置_不再要求並在成功後執行` |
| `unlockResponse_沒有通過之後自動驗證成功_清除說明而不執行動作` | 接手 | Kotlin `AppSessionResolutionTest.send_沒通過後自動驗證成功_清掉提示且不執行` |

### `RootFeatureLoadCancellationTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `orders_發起讀取的工作被取消_載入旗標卡住且之後請求不再讀取` | 行為不再存在 | 讀取不再由畫面發起的工作持有，也沒有載入旗標，畫面離開不會卡住下一次讀取。離開後再訂閱會重新讀取由 Kotlin `LedgerQueryTest.results_讀取途中離開又立刻訂閱_不送出過時的結果` 驗證 |

### `RootFeatureLoadRequestsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `task_啟動根功能_送訂單與開團載入請求各一次` | 接手 | 各畫面共用同一個查詢，只讀一次：Kotlin `LedgerQueryTest.results_兩個訂閱者_只讀一次而且都收到新訂單`；預設分頁由 `AppCoordinatorTests.select_選擇其他分頁_換到該分頁` 驗證 |
| `dashboardOutput_首次載入失敗後重試_轉送一次載入並同步訂單` | 接手 | Kotlin `DashboardStoreTest.send_讀取失敗後隔天重試_重新讀取並以當時的日期計算`；其他畫面同時收到：Kotlin `LedgerQueryTest.results_兩個訂閱者_只讀一次而且都收到新訂單`；整段流程由 `DashboardLaunchLoadingUITests.testRetryTapped_首次訂單讀取失敗_重試後顯示訂單資料` 驗證 |
| `insightsOutput_首次載入失敗後重試_轉送一次載入並同步訂單` | 接手 | Kotlin `InsightsStoreTest.send_讀取失敗後隔天重試_重新讀取並以當時的日期計算`；其他畫面同時收到：Kotlin `LedgerQueryTest.results_兩個訂閱者_只讀一次而且都收到新訂單` |

### `RootFeatureLookupCatalogAdditionFormsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `orders_新增完成前關閉來源表單_只更新目錄不重開表單`、`orders_新增完成前重開另一張表單_只更新目錄並保留新表單` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_關閉後才寫入完成_另一個表單只更新選項` |
| `orders_合併表單新增類別成功_保留既有類別並追加選取` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_合併訂單新增類別_加入選取` |

### `RootFeatureLookupCatalogAdditionsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `orders_四種選項新增成功_先落盤再更新目錄與來源表單` | 接手 | `OrderEditOptionDraftTests.submissionIntents_名稱主檔_寫入並選起` (類別、訂單來源與對帳狀態，寫入真實的共用資料庫)、`OrderEditOptionDraftTests.submissionIntents_無卡付款方式_選起並連到訂單來源`、Kotlin `OrderEditStoreDialogTest.addOption_新增付款方式_來源接受並選取`；寫入完成前不改選項與表單：Kotlin `OrderEditStoreDialogTest.addOption_寫入途中_不能關閉也不能儲存` |
| `orders_四種選項新增失敗_保留資料並排入失敗提示` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_寫入失敗_保留輸入`；四種主檔的說明由 `OrderEditViewStateTests.addOption_每一種主檔_雙向對映並各有說明` 驗證 |
| `orders_失敗提示排隊中關閉表單_關閉動畫結束後呈現提示` | 行為不再存在 | 寫入途中表單不能關閉，失敗的說明留在新增選項的輸入畫面，不再排到表單關閉之後：Kotlin `OrderEditStoreDialogTest.addOption_寫入途中_不能關閉也不能儲存`；關閉後才失敗時改用 App 層級的通知：Kotlin `OrderEditStoreDialogTest.close_新增選項在關閉後失敗_記入次數` |

### `RootFeatureLookupCatalogFailuresTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `insightsOutput_上次付款方式讀取失敗後重新整理_重新單次讀取並保留空付款方式` | 沒有接手 (部分) | 內容不完整時再讀一次：Kotlin `LedgerQueryTest.reloadAfterFailure_內容不完整_再讀一次` (判斷方式由測試自己給，正式的主檔查詢把部分失敗當成不完整沒有測試，見「缺口的處理」第 3 項)；畫面再次出現時重讀：Kotlin `OrderListStoreTest.results_類別主檔讀取失敗_保留類別並重讀`；付款方式讀不到時不開啟表單：Kotlin `OrderEditStoreOpenTest.send_付款方式主檔讀不到_不開啟表單` |
| `dashboardOutput_重新整理時部分主檔失敗_只更新成功來源並獨立處理訂單` | 接手 | Kotlin `OrderEditStoreOpenTest.results_主檔更新_替換成功的種類`、Kotlin `OrderListStoreTest.results_類別主檔讀取失敗_保留類別並重讀` (訂單照常列出) |

### `RootFeatureLookupCatalogRequestsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `dashboardOutput_重新整理時主檔已載入_略過主檔讀取並保留原目錄` | 接手 | Kotlin `OrderListStoreTest.send_第一次讀取失敗後重試_重新讀取` (主檔沒有讀取失敗時不重讀) |
| `orders_分頁要求載入_完成主檔後才讀取訂單` | 行為不再存在 | 訂單與主檔是各自獨立的查詢，不再依序讀取 |
| `orders_新增街口支付成功_寫入與表單保留無卡旗標` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_新增無卡付款方式_保留分類`、`OrderEditOptionDraftTests.submissionIntents_無卡付款方式_選起並連到訂單來源` |
| `orders_新增選項名稱為空白_略過且表單維持可操作` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_取消_有輸入時先確認` (送出空白名稱不寫入，之後仍可操作) |

### `RootFeatureLookupCatalogTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `task_主檔尚未完成_等待單次讀取後才載入訂單` | 行為不再存在 | 訂單不再等主檔。主檔還沒讀到時清單照常顯示由 Kotlin `OrderListStoreTest.send_開始後資料到齊_顯示內容` 驗證 (主檔一直沒有回應) |
| `dashboardOutput_主檔與訂單載入後首次新增_表單含兩個主檔類別` | 接手 | Kotlin `OrderEditStoreOpenTest.results_主檔訂單與幣別_組成選項`、`OrderEditCreateUITests.testCategoryPickerTapped_預設幣別日圓_首頁建單後類別選擇器保留主檔選項` |

### `RootFeatureLookupSyncTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `orders_訂單編輯中新增分類_寫入成功後同步到目錄與表單` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_一般訂單新增類別_取代選取`、`OrderEditOptionDraftTests.submissionIntents_名稱主檔_寫入並選起`；寫入完成前不改選項與表單：Kotlin `OrderEditStoreDialogTest.addOption_寫入途中_不能關閉也不能儲存` |
| `launch_類別改名後變更通知到達_訂單與選項都只剩新名稱` | 接手 | 主檔與訂單一起改名：`SharedLookupLedgerTests.renameItem_使用中的主檔_訂單一起改寫`；變更後畫面重讀：Kotlin `LedgerQueryTest.results_兩個訂閱者_只讀一次而且都收到新訂單`；清單的類別選項：Kotlin `OrderListDataTest.mergedCategories_主檔與訂單_合併去重`；整段流程：`OrderEditRenamedCategoryUITests.testCategoryPickerTapped_商品類別改名後_新訂單選擇器只顯示新名稱` |
| `launch_帳本變更通知到達_重新讀取目錄並更新訂單編輯選項` | 接手 | Kotlin `OrderEditStoreOpenTest.results_主檔更新_替換成功的種類` |

### `RootFeatureNewOrderOptionsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `dashboardOutput_總覽新增訂單_帶入相同主檔與進行中開團`、`orders_訂單分頁新增訂單_帶入相同主檔與進行中開團` | 接手 | 兩個入口建立同樣的表單：`AppCoordinatorTests.receive_總覽與訂單分頁新增訂單_以同樣的內容建立表單`；選項：Kotlin `OrderEditStoreOpenTest.results_主檔訂單與幣別_組成選項`、Kotlin `OrderEditStoreOpenTest.results_開團清單_只列收單中的開團`；刷卡手續費：Kotlin `OrderEditStoreOpenTest.send_新增訂單_以現在時間與預設幣別建立空白表單`。付款方式改成只列訂單來源接受的，由 Kotlin `OrderEditStoreInputTest.send_選訂單來源與付款方式_帶入費用`、Kotlin `OrderEditStoreOpenTest.results_來源不在主檔_沒有付款方式選項` 驗證 |
| `orders_共用幣別清單非空或為空_帶入快取或常用幣別` | 接手 | Kotlin `OrderEditStoreOpenTest.results_主檔訂單與幣別_組成選項` (先斷言沒有快取的常用幣別，再斷言讀到快取後的清單) |
| `dashboardOutput_總覽新增訂單且結單日已過_排除過期開團`、`orders_訂單分頁新增訂單且結單日已過_排除過期開團` | 接手 | Kotlin `OrderEditStoreOpenTest.results_開團清單_只列收單中的開團`、`AppCoordinatorTests.receive_總覽與訂單分頁新增訂單_以同樣的內容建立表單` |

### `RootFeatureOrderFiltersTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `more_客戶頁點選不同客戶_沿用搜尋並清空不命中路徑`、`more_客戶導覽排除仍存在詳情_清空路徑` | 沒有接手 (部分) | 切換分頁並保留客戶頁：`AppCoordinatorTests.receive_客戶頁選擇客戶_列出該客戶的訂單並保留客戶頁`；搜尋文字：Kotlin `OrderListFilterTest.customerOrdersRequested_有篩選_改成只看該客戶`；詳情不在清單裡時收合：`OrdersCoordinatorDetailTests.showOrders_類別的訂單不包含詳情_立刻收合` (類別與客戶走同一段判斷)；清掉原本已選的類別沒有測試，見「缺口的處理」第 1 項 |
| `more_客戶搜尋仍命中非首筆_保留原詳情路徑` | 平台測試 | 導覽：`OrdersCoordinatorDetailTests.showOrders_客戶的訂單仍包含詳情_保留詳情`；搜尋文字由 Kotlin `OrderListFilterTest.customerOrdersRequested_有篩選_改成只看該客戶` 驗證 |
| `more_客戶導覽命中目前詳情_保留路徑識別值` | 沒有接手 (部分) | 保留詳情：`OrdersCoordinatorDetailTests.showOrders_客戶的訂單仍包含詳情_保留詳情`；搜尋文字：Kotlin `OrderListFilterTest.customerOrdersRequested_有篩選_改成只看該客戶`；清掉原本已選的類別沒有測試，見「缺口的處理」第 1 項 |
| `insightsOutput_點選分類且有殘留其他篩選_重設篩選並保留符合路徑` | 沒有接手 (部分) | 清掉搜尋：Kotlin `OrderListFilterTest.categoryOrdersRequested_有搜尋_改成只看該類別`；狀態與日期改回全部：Kotlin `OrderListFilterTest.customerOrdersRequested_有篩選_改成只看該客戶` (類別與客戶共用同一個函式)；保留詳情：`OrdersCoordinatorDetailTests.showOrders_客戶的訂單仍包含詳情_保留詳情`；換掉原本已選的類別沒有測試，見「缺口的處理」第 1 項 |
| `insightsOutput_點選分類_只篩分類且不自動開啟詳情` | 接手 | 只看類別、不比對客戶姓名：Kotlin `OrderListFilterTest.categoryOrdersRequested_有搜尋_改成只看該類別`、Kotlin `OrderListDataTest.refiltered_類別與付款方式_大小寫不同不符合`；不開啟詳情：`OrdersCoordinatorDetailTests.showOrders_沒有開啟詳情_不自動開啟` |
| `more_客戶頁點選客戶_無詳情路徑且不自動開啟詳情` | 平台測試 | 導覽：`OrdersCoordinatorDetailTests.showOrders_沒有開啟詳情_不自動開啟`、`AppCoordinatorTests.receive_客戶頁選擇客戶_列出該客戶的訂單並保留客戶頁`；搜尋文字由 Kotlin `OrderListFilterTest.customerOrdersRequested_有篩選_改成只看該客戶` 驗證 |

### `RootFeatureSharedOrdersTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `orders_收到載入回應_同次更新訂單與載入狀態` | 接手 | Kotlin `OrderListStoreTest.send_開始後資料到齊_顯示內容` |
| `orders_收到載入失敗_同次更新載入狀態` | 接手 | Kotlin `OrderListStoreTest.send_第一次讀取失敗後重試_重新讀取`；畫面的說明由 `OrderListValueMappingTests.loadState_每種進度_失敗時帶著訊息` 驗證 |
| `orders_收到儲存成功回應_同次更新訂單` | 接手 | 儲存：Kotlin `OrderEditStoreSaveTest.save_必填齊全_寫入一次並回報新增`；清單更新：`OrderListViewStateTests.observe_訂單改變_顯示新的內容` |

### `RootFeatureSidebarBadgeTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `activeOrderCount_十個訂單狀態各一筆_回傳五筆進行中訂單` | 接手 | 對照表 `dashboard-stats.json` 的案例 `every order status` (十種狀態各一筆，進行中五筆)；徽章取總覽的筆數：`DashboardCoordinatorTests.activeOrderCount_讀到訂單前後_由總覽的狀態決定`、`DashboardCoordinatorTests.observe_總覽不在畫面上_更新徽章並處理輸出`；畫面由 `RootNavigationContinuityUITests.testTabSelected_側邊欄展開後切分頁與轉向_樣式目的地與徽章正確` 驗證 |
| `activeOrderCount_沒有進行中狀態的訂單_回傳零` | 接手 | 同一個案例裡五種不算進行中的狀態都沒有計入；沒有內容時為零由 `DashboardCoordinatorTests.activeOrderCount_讀到訂單前後_由總覽的狀態決定` 驗證 |

### `RootFeatureTabSelectionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `tabSelected_設定頁非空時切到訂單_保留更多路徑與設定頁Store` | 平台測試 | 導覽：`AppCoordinatorTests.select_切換所有分頁再回來_保留每個分頁的堆疊`、`RootNavigationContinuityUITests.testTabSelected_更多設定頁在前景時往返分頁_設定頁保留` |
| `tabSelected_主檔頁非空時切到訂單_保留更多路徑與共用Store` | 平台測試 | 導覽：`AppCoordinatorTests.select_切換所有分頁再回來_保留每個分頁的堆疊` |
| `tabSelected_選取目前分頁_狀態不變` | 平台測試 | 導覽：`AppCoordinatorTests.select_有等待中的sheet_離開訂單分頁才放棄` (再選一次目前的分頁，等待中的內容不變) |

### `RootFeatureTabStoresTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `selectedTabSharedStores_開團通知等待中_只有開團分頁算呈現中` | 平台測試 | 導覽：開團清單有確認框時算呈現中由 `CampaignListViewStateTests.init_篩選與確認與通知_逐一對映` 驗證；現在每個分頁的呈現都算，不只選取的分頁，由 `AppCoordinatorTests.isPresentingModal_其他分頁有表單_回報呈現中` 驗證 |
| `gateChanged_還沒有就緒_不建立Store` | 平台測試 | Store 的生命週期留在 Coordinator：`AppCoordinatorSessionTests.dataAvailabilityChanged_資料還不能使用_不建立Store` |
| `gateChanged_重複就緒_三個Store各建立一次`、`task_一開始就是就緒_三個Store各建立一次` | 平台測試 | 同上：`AppCoordinatorSessionTests.dataAvailabilityChanged_重複通知可以使用_各建立一個Store`、`AppCoordinatorSessionTests.init_第二個視窗_沿用啟動狀態` |
| `sharedStores_常駐元素都已放入_全部列出` | 平台測試 | 同上：`AppCoordinatorSessionTests.deinit_表單有還沒取走的輸出_關閉所有Store並刪除照片`、`AppCoordinatorSessionTests.dataAvailabilityChanged_變成不能使用再恢復_關閉後重新建立` |
| `gateChanged_離開就緒再回來_關閉舊的並建立新的Store` | 平台測試 | 同上：`AppCoordinatorSessionTests.dataAvailabilityChanged_變成不能使用再恢復_關閉後重新建立` |
| `dashboard_前往全部訂單_兩條路徑得到同一個根層事件` | 平台測試 | 導覽：`AppCoordinatorTests.receive_總覽前往全部訂單_只切換分頁`、`DashboardCoordinatorTests.receive_總覽的輸出_目的地交給根Coordinator`；資料不能使用時不前往由 `AppCoordinatorSessionTests.navigate_資料不能使用_不前往任何畫面` 驗證 |
| `insights_前往全部訂單_兩條路徑得到同一個根層事件` | 平台測試 | 導覽：`InsightsCoordinatorTests.receive_分析的輸出_目的地交給根Coordinator`、`AppCoordinatorTests.receive_總覽前往全部訂單_只切換分頁` |
| `dashboard_重新整理_兩條路徑得到同一個根層事件` | 行為不再存在 | 重新整理不再由父層轉送，Store 自己重讀：Kotlin `DashboardStoreTest.send_讀取失敗後畫面再次出現_重新讀取而且沒有輸出` |
| `insights_重新整理_兩條路徑得到同一個根層事件` | 行為不再存在 | 同上：Kotlin `InsightsStoreTest.send_讀取失敗後畫面再次出現_重新讀取而且沒有輸出` |

### `RootFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `init_SwiftData打不開_呈現阻擋畫面` | 接手 | `MigrationLaunchPreparerTests.currentReadiness_各種關卡_對應第一個畫面`、`AppSessionViewStateTests.init_要由使用者決定_選擇阻擋或失敗畫面` |
| `init_SwiftData正常_不呈現阻擋畫面`、`launchGateAppeared_空白畫面出現_準備資料遷移後放行` | 接手 | `AppSessionStoreFactoryTests.make_準備到完成_依序改變階段`；放行後各畫面的 Store 建立一次：`AppCoordinatorSessionTests.dataAvailabilityChanged_重複通知可以使用_各建立一個Store` |
| `init_建立根狀態_任何共用Store都沒有建立` | 平台測試 | Store 的生命週期留在 Coordinator：`AppCoordinatorSessionTests.dataAvailabilityChanged_資料還不能使用_不建立Store` |
| `init_生物辨識解鎖設定_鎖定狀態與設定一致` | 接手 | Kotlin `AppSessionLockTest.makeAppSessionStore_啟用鎖定_第一個狀態就蓋鎖定畫面`、Kotlin `AppSessionLaunchTest.makeAppSessionStore_平台還在判斷_第一個狀態是判斷中` (沒有啟用) |
| `init_注入已保存設定_殼層持有偏好而且更多頁持有版本` | 接手 | 保存的設定：Kotlin `SettingsStoreTest.makeSettingsStore_已有保存的設定_第一個狀態就是保存的內容`；版本：`MoreCoordinatorTests.select_設定頁_以App提供的內容建立一次` |
| `init_預設參數_選取總覽分頁` | 平台測試 | 導覽：`AppCoordinatorTests.select_選擇其他分頁_換到該分頁` (先斷言一開始是總覽) |
| `task_啟動根功能_以七天期限刷新幣別快取` | 接手 | `AppSessionTests.viewState_主內容可以出現_依序要求啟動工作`、`CurrencyMetadataServiceRefreshTests.refreshIfStale_快取年齡在七天門檻前後_依門檻決定是否刷新` |
| `tabSelected_更多路徑非空_保留路徑` | 平台測試 | 導覽：`AppCoordinatorTests.select_切換所有分頁再回來_保留每個分頁的堆疊` |

### `RootLaunchFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `preparationRequested_準備資料遷移_完成後才放行主內容` | 接手 | `AppSessionStoreFactoryTests.make_準備到完成_依序改變階段` |
| `gateChanged_主內容出現與離開_訂閱一次並在離開時取消` | 接手 | Kotlin `LedgerQueryTest.results_兩個訂閱者_只讀一次而且都收到新訂單`、Kotlin `LedgerQueryTest.results_範圍取消後_不再讀取`、Kotlin `SharedEntryPointsTest.close_帳本查詢有訂閱者_讀取停止` |
| `gateChanged_主內容出現與離開_訂閱寫入失敗次數並在離開時取消` | 接手 | Kotlin `AppSessionLateFailureTest.send_失敗次數改變_記在狀態裡`；App 層級的 Store 和 App 同壽命，不再有離開時取消訂閱的步驟 |
| `gateChanged_經共用模組寫入_訂單清單與詳情更新` | 接手 | `OrderListViewStateTests.observe_訂單改變_顯示新的內容`、Kotlin `OrderDetailStoreTest.results_訂單改變_換成新的內容`、Kotlin `OrderDetailStoreTest.results_訂單已經不在_只要求關閉一次` |
| `gateChanged_阻擋後重試仍然阻擋_換成新的原因` | 接手 | `MigrationLaunchPreparerTests.observe_重試後仍然阻擋_換成新的原因`、Kotlin `AppSessionLaunchTest.send_換成另一個原因_換掉整個處置畫面` |
| `resolutionRequested_重試_直接交給引擎` | 接手 | `AppSessionStoreFactoryTests.send_鎖定中重試_直接交給引擎` |
| `resolutionRequested_復原SwiftData_交給根功能` | 接手 | `AppSessionStoreFactoryTests.send_確認復原_停在失敗畫面直到要求重新啟動` |
| `unlockFinished_改變主要來源的動作_解鎖後才交給引擎` | 接手 | `AppSessionStoreFactoryTests.send_改變主要來源而且通過驗證_交給引擎一次`、`AppSessionStoreFactoryTests.send_改變主要來源但沒有通過驗證_不執行並說明` |
| `unlockFinished_打開狀態頁_解鎖後才打開` | 接手 | Kotlin `AppSessionResolutionTest.send_鎖定時開啟狀態頁_解鎖成功後開啟`、Kotlin `AppSessionResolutionTest.send_開啟狀態頁時驗證失敗_不開啟並提示`；狀態頁帶著阻擋原因：`AppSessionTests.makeMigrationStatusModel_由阻擋畫面打開_帶著原因與相同的操作` |
| `loadRequested_主內容出現後_要求匯入再比對` | 接手 | `AppSessionTests.viewState_主內容可以出現_依序要求啟動工作`、`AppSessionTests.viewState_主內容出現後狀態再改變_不重複要求` |
| `dailyComparisonRequested_依主內容是否出現_決定要不要比對` | 接手 | `AppSessionTests.changeScenePhase_主內容可以出現_回到前景才要求比對`、`AppSessionTests.changeScenePhase_主內容不能出現_不要求比對` |
| `loadRequested_啟動載入_以七天期限刷新後讀取快取` | 接手 | 七天期限：`AppSessionTests.viewState_主內容可以出現_依序要求啟動工作`；讀取快取改由各畫面開啟時進行：Kotlin `OrderEditStoreOpenTest.results_主檔訂單與幣別_組成選項`、Kotlin `SettingsStoreTest.send_畫面再次出現_重新讀取幣別清單` |
| `loadRequested_收到重大時間變更_送出時間變更委派` | 接手 | `SharedAppEnvironmentEventsTests.observe_兩種來源_送出對應的事件` |
| `loadRequested_連續送出兩次_只保留最後一次時間監聽` | 接手 | Kotlin `AppEnvironmentEventBusTest.events_兩個收集者_只訂閱一次且都收到` |
| `currencyCodesResponse_成功且非空_寫入共用幣別清單` | 接手 | 沒有共用清單，各畫面自己讀快取：Kotlin `SettingsStoreTest.send_讀到幣別清單_排序並補上預設幣別`、Kotlin `FxStoreTest.results_讀到幣別清單_補上來源幣別並排序` |
| `currencyCodesResponse_成功但為空_保留原共用清單` | 接手 | Kotlin `SettingsStoreTest.send_讀到空的幣別清單_保留原本的清單` |
| `currencyCodesResponse_讀取失敗_保留原共用清單` | 接手 | Kotlin `SettingsStoreTest.send_讀取幣別清單失敗_保留原本的清單`、Kotlin `FxStoreTest.results_讀取幣別清單失敗_保留原本的清單` |

### `SignificantTimeChangeServiceTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `liveValue_系統發出重大時間變更通知_串流收到元素` | 改名 | `SignificantTimeChangeServiceTests.changes_系統發出重大時間變更通知_串流收到元素` |

### 缺口的處理

| 項次 | 行為 | 處理 | 測試或理由 |
| --- | --- | --- | --- |
| 1 | 從客戶頁或分析頁前往訂單時清掉原本的類別 | 補測試 | 加進 Kotlin `OrderListFilterTest` 的 `customerOrdersRequested_有篩選_改成只看該客戶` 與 `categoryOrdersRequested_有搜尋_改成只看該類別` |
| 2 | AI 摘要使用設定選的供應商與模型 | 補測試 | Kotlin `OrderListStoreTest.send_選了其他模型_摘要使用該模型` |
| 3 | 回到前景時補讀失敗過的查詢 | 補測試 | Kotlin `StoreBindingsTest.buildAppSessionStore_讀取失敗後回到前景_查詢再讀一次`、Kotlin `LedgerQueriesTest.reloadAfterFailures_四種查詢都失敗過_各補讀一次`、Kotlin `LedgerQueriesTest.reloadAfterFailures_付款方式讀取失敗_只補讀主檔` |
| 4 | App 進入前景時通知共用模組 | 補測試 | 送出的動作移進 `AppSession`，由 `AppSessionTests.changeScenePhase_主內容可以出現_回到前景才要求比對` 與 `AppSessionTests.changeScenePhase_主內容不能出現_不要求比對` 保護 |
| 5 | 復原確認視窗的文字與取消按鈕 | 接受 | 兩個資料庫都打不開時才會看到，搬移前仍要按下確認 |
| 6 | 訂單清單的列金額讀不懂時顯示替代文字 | 接受 | 共用模組的列只能由模組自己建立，測試造不出讀不懂的列；讀取字串金額的 `SharedFieldReader` 有測試 |
| 7 | 鎖定中 App 暫時不能操作時不驗證 | 補測試 | Kotlin `AppSessionLockTest.send_鎖定中暫時不能操作_不驗證` |

## 第 5 組：開團導覽、主檔、守門與共用模組

### `CampaignDetailStoreFactoryTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `send_切換收款與編輯_交出輸出而且不寫入訂單` | 接手 | `CampaignDetailStoreFactoryTests.send_切換收款與編輯_寫入收款狀態並交出目的地`、Kotlin `CampaignDetailStoreTest.send_切換收款_寫入相反狀態`、Kotlin `CampaignDetailStoreTest.send_編輯_送出表單目的地`。詳情改由自己的 Store 寫入訂單，「不寫入、只交出輸出」的部分不再存在 |

### `CampaignPresentationFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `form_儲存後_委派改名與提醒並移除表單` | 接手 | 移除：`CampaignsCoordinatorFormTests.receive_表單儲存或放棄_移除後可以再開啟`。提醒：`CampaignsCoordinatorFormTests.receive_表單移除時有等待中的提醒要求_送達一次`。改名不再往上委派，訂單上的名稱在同一次寫入更新：`CampaignsCoordinatorFormTests.receive_開團改名或刪除_不改變導覽`、`SharedCampaignLedgerTests.renameCampaign_訂單使用舊名稱_一起更新` |
| `form_要求關閉_移除表單後可以再開啟` | 接手 | `CampaignsCoordinatorFormTests.receive_表單儲存或放棄_移除後可以再開啟` |
| `formCloseRequested_前一個表單的識別值_目前的表單留著` | 接手 | `CampaignsCoordinatorFormTests.receive_前一個表單的關閉要求_目前的表單留著` |
| `finishFormClosing_關閉動畫結束_不再佔用畫面` | 接手 | `CampaignsCoordinatorFormTests.alertPlan_表單開著時有通知_動畫結束後才出現` |

### `CampaignRouterTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `navigationRequested_同一個開團_只推入一個詳情` | 接手 | `CampaignsCoordinatorTests.showDetail_已經開著同一個_保留原本的詳情`、`AppCoordinatorTests.navigate_開團詳情_切到開團分頁並推入詳情` |
| `navigationRequested_另一個開團_取代目前的詳情` | 接手 | `CampaignsCoordinatorTests.showDetail_另一個開團_取代目前的詳情` |
| `navigationRequested_沒有清單_不建立詳情與表單` | 接手 | `CampaignsCoordinatorTests.showDetail_沒有清單_不建立詳情與表單` |
| `unpaidOnlyChanged_之後開啟詳情_沿用設定` | 接手 | `CampaignsCoordinatorTests.receive_切換只看未收款_之後開啟的詳情沿用` |
| `path_開團在別處刪除_關閉詳情`、`detailCloseRequested_前一個詳情的識別值_目前的詳情留著` | 接手 | 導覽：`CampaignsCoordinatorTests.receive_詳情要求關閉_只關閉送出的那一個`。發現開團已刪除：Kotlin `CampaignDetailStoreTest.results_開團不存在_要求關閉一次`、`CampaignDetailStoreFactoryTests.make_開團在別處刪除_交出關閉的要求` |
| `navigationRequested_前往表單_只開啟一個表單` | 接手 | `CampaignsCoordinatorFormTests.showForm_表單已經開著_不開第二張`、`AppCoordinatorTests.navigate_開團表單_切到開團分頁並呈現表單` |
| `formOutputReceived_要求關閉_動畫結束後不再佔用畫面` | 接手 | `CampaignsCoordinatorFormTests.dismissSheet_表單可以關閉_移除並關閉一次`、`CampaignsCoordinatorFormTests.alertPlan_表單開著時有通知_動畫結束後才出現` |
| `formOutputReceived_沒有表單_不處理` | 接手 | `CampaignsCoordinatorFormTests.receive_前一個表單的關閉要求_目前的表單留著`。沒有表單與表單已換掉由同一個識別值比對略過 |
| `reminderRequested_清單不在畫面上_各送到清單一次` | 接手 | `CampaignsCoordinatorFormTests.receive_詳情蓋住清單時要求提醒_各送到清單一次` |
| `delegate_刪除與改名與收款切換_委派給根功能` | 行為不再存在 | 根功能不再替開團更新訂單，開團的 Store 自己寫入。寫入的結果由 Kotlin `CampaignLedgerTest.renameCampaign_訂單屬於這個開團_開團與訂單一起改名`、`SharedCampaignLedgerTests.removeCampaign_有提醒的開團_交回行事曆事件並清理訂單`、Kotlin `CampaignDetailStoreTest.send_切換收款_寫入相反狀態` 保護，導覽不受影響由 `CampaignsCoordinatorFormTests.receive_開團改名或刪除_不改變導覽` 保護 |
| `navigationRequested_其他分頁的目的地_委派給根功能` | 接手 | `CampaignsCoordinatorTests.selectCampaign_返回清單_關閉詳情並處理等待中的輸出` 斷言目的地交給根 Coordinator，`AppCoordinatorTests.navigate_訂單詳情_由訂單分頁推入` 斷言由目標分頁推入 |
| `removeStores_清單詳情與表單_都移除` | 接手 | 移除：`CampaignsCoordinatorTests.close_有詳情與表單_全部關閉`。篩選保留：`CampaignsCoordinatorTests.receive_切換只看未收款_之後開啟的詳情沿用` |

### `SharedCampaignAdapterTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `saveCampaign_日期換算少一毫秒_原樣存回後日期不變` | 行為不再存在 | 1 毫秒的容許已經移除：存檔的基底由共用程式讀取並保存，不再換算成 `Date` 再換回來。現在日期差 1 毫秒就是衝突，由 Kotlin `CampaignLedgerTest.saveCampaign與renameCampaign_日期差1毫秒_視為已經改過` 保護 |

### `LookupCatalogFeatureAdditionsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `additionRequested_寫入成功_更新目錄並回報已儲存` | 接手 | 採用寫入後的主檔：Kotlin `OrderEditStoreDialogTest.addOption_新增付款方式_來源接受並選取`、Kotlin `OrderEditStoreDialogTest.addOption_新增無卡付款方式_保留分類`。選起新選項並關閉表單：Kotlin `OrderEditStoreDialogTest.addOption_一般訂單新增類別_取代選取`，類別選項會併入目前選取的名稱，這個測試單獨不能證明採用了新主檔 |
| `additionRequested_寫入失敗_目錄不變並回報未儲存`、`additionRequested_帶訂單來源的付款方式寫入失敗_目錄不變並回報未儲存` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_寫入失敗_保留輸入`。測試用類別，兩種寫入在 `addLookupOption` 共用同一段失敗處理 |
| `additionRequested_名稱為空白_略過不寫入` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_取消_有輸入時先確認`，送出空白名稱時沒有寫入 |
| `additionRequested_新增付款方式成功_保留付款方式旗標` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_新增無卡付款方式_保留分類`、Kotlin `LookupLedgerTest.addAcceptedPaymentMethod_兩者都不存在_一起新增` |
| `additionRequested_帶訂單來源的付款方式_只呼叫一次接受清單寫入` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_新增付款方式_來源接受並選取`，斷言最後一次呼叫是接受清單的寫入。送出一次只有一個寫入的 Effect，主檔與接受清單在同一次交易 |
| `additionRequested_付款方式名稱已存在且旗標不同_目錄維持主檔旗標` | 接手 | Kotlin `OrderEditStoreDialogTest.addOption_付款方式已存在_分類以主檔為準`、Kotlin `LookupRepositoryTest.addAcceptedPaymentMethod_兩個名稱都已有另一種寫法_不變更資料` |
| `additionRequested_付款方式沒有訂單來源_沿用逐項新增` | 沒有接手 | 沒有訂單來源時逐項新增的分支還在，見「缺口的處理」第 4 項。畫面走不到這裡：要先選訂單來源才能開啟付款方式選擇器，由 Kotlin `OrderEditStoreInputTest.send_選訂單來源與付款方式_帶入費用` 保護 |

### `LookupCatalogFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `loadRequested_五種主檔都讀取成功_設定已載入並回報完成` | 接手 | Kotlin `LedgerQueriesTest.makeLedgerQueries_各有一筆資料_各自讀到自己的內容`、Kotlin `OrderEditStoreOpenTest.results_主檔訂單與幣別_組成選項`、Kotlin `LookupManagementStoreTest.results_讀到主檔_列出自己這一種的名稱`。「主檔先於訂單讀取」與回報完成不再存在，畫面各自訂閱主檔 |
| `loadRequested_付款方式讀取失敗_其他種類照常替換且不設為已載入` | 接手 | Kotlin `OrderEditStoreOpenTest.results_主檔更新_替換成功的種類`、Kotlin `PaymentMethodManagementStoreTest.results_其他種類讀取失敗_自己的種類照常載入`。開啟表單時就讀不到付款方式則不開啟：Kotlin `OrderEditStoreOpenTest.send_付款方式主檔讀不到_不開啟表單` |
| `loadRequested_付款方式讀取失敗_保留原有付款方式` | 沒有接手 | 只有付款方式管理頁有測試 (Kotlin `PaymentMethodManagementStoreTest.results_讀過之後讀取失敗_保留項目並標示失敗`)，訂單表單與訂單清單的付款方式沒有，見「缺口的處理」第 1、3 項 |
| `loadRequested_尚未全部讀取成功_重新單次讀取` | 接手 | 畫面出現時重讀：Kotlin `OrderListStoreTest.results_類別主檔讀取失敗_保留類別並重讀`。在表單重試：Kotlin `OrderEditStoreOpenTest.send_類別主檔讀不到_仍開啟表單並可重試`。回到前景時的補讀少一段保護，見「缺口的處理」第 2 項 |
| `loadRequested_已全部讀取過_不讀取並立即回報完成` | 行為不再存在 | 沒有「載入主檔」這個請求，也不用回報完成。畫面訂閱主檔就會收到最新的結果：Kotlin `LedgerQueryTest.results_已有訂閱者時加入_立刻收到最新的結果` |
| `loadRequested_讀取進行中_略過不重讀` | 接手 | Kotlin `LedgerQueryTest.results_兩個訂閱者_只讀一次而且都收到新訂單`、Kotlin `LedgerQueryTest.results_第一次讀取途中有人加入後讀取失敗_兩邊都收到失敗`，都斷言只讀一次 |
| `refreshRequested_第一次讀取途中收到變更_讀完後再讀一次` | 接手 | Kotlin `LedgerQueryTest.results_讀取途中多次變更_合併成下一次讀取` |
| `refreshRequested_部分種類讀取失敗_只更新讀到的種類且下次變更再讀` | 接手 | 只更新讀到的種類：Kotlin `OrderEditStoreOpenTest.results_主檔更新_替換成功的種類`、Kotlin `OrderListStoreTest.results_類別主檔讀取失敗_保留類別並重讀`。下次變更再讀：Kotlin `LedgerQueryTest.results_讀取回傳失敗_來源繼續並在變更後重讀`。這個案例失敗的是付款方式，保留付款方式的部分見「缺口的處理」第 1 項 |

### `MoreFeatureEntrySelectionTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `entrySelected_已開啟其他工具_替換根目的地` | 接手 | `MoreCoordinatorTests.select_改選另一個工具_取代並關閉前一個` |
| `entrySelected_匯率頁已開啟_保留既有狀態不重建`、`entrySelected_設定頁已開啟_保留既有設定頁不重建` | 接手 | `MoreCoordinatorTests.select_重選同一個工具_保留原本的Store`，涵蓋每一個入口 |
| `entrySelected_已開啟其他主檔_替換為新種類` | 接手 | `MoreCoordinatorTests.select_類別換到對帳狀態_重新建立` |
| `entrySelected_傳入nil_清空根目的地`、`currentEntry_路徑推入設定頁_回傳設定`、`currentEntry_路徑推入主檔頁_回傳對應入口`、`currentEntry_路徑推入類別或對帳狀態頁_回傳各自的入口`、`currentEntry_路徑推入訂單來源頁_回傳訂單來源入口`、`currentEntry_路徑推入費用項目頁_回傳費用項目入口` | 接手 | `MoreCoordinatorTests.select_開啟再返回_只建立與關閉自己的Store`，每一個入口都斷言目前的入口，返回後路徑是空的 |
| `currentEntry_未選取_路徑為空且無目前入口` | 接手 | `MoreCoordinatorTests.init_建立_沒有開啟工具` |

### `MoreFeatureMigrationStatusTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `path_設定頁要求開啟狀態頁_推入狀態頁` | 接手 | `MoreCoordinatorMigrationStatusTests.requestMigrationStatus_設定頁的Store同意_交給根Coordinator`、`AppCoordinatorTests.requestMigrationStatus_設定頁同意_推入狀態頁` |
| `migrationStatusRequested_開啟的是其他工具_狀態不變` | 接手 | `MoreCoordinatorMigrationStatusTests.receive_目前是其他工具_不要求狀態頁` |
| `migrationStatusDismissed_返回設定頁_保留已讀出的內容` | 接手 | `MoreCoordinatorMigrationStatusTests.dismissMigrationStatus_返回後再推入_沿用同一份內容` |
| `entrySelected_狀態頁開啟時離開設定頁_收起並清空內容` | 接手 | `MoreCoordinatorMigrationStatusTests.select_狀態頁開著時離開設定頁_收起並清空` |
| `action_設定頁的各種輸出_轉成對應事件` | 接手 | 目的地：`MoreCoordinatorMigrationStatusTests.requestMigrationStatus_設定頁的Store同意_交給根Coordinator`。設定變更：`MoreCoordinatorTests.select_設定頁離開時有等待中的設定變更_送達一次`。狀態頁和其他目的地現在都交給根 Coordinator |

### `MoreFeatureRelaysTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `path_客戶頁前往客戶訂單_保留來源路徑並轉送委派` | 接手 | `AppCoordinatorTests.receive_客戶頁選擇客戶_列出該客戶的訂單並保留客戶頁`。畫面到 Coordinator 的接線由 `RootNavigationCustomerOrdersUITests.testCustomerTapped_有客戶排行資料_切到訂單清單` 保護 |
| `path_客戶頁關閉前的輸出_送達父層` | 接手 | `MoreCoordinatorTests.select_客戶頁離開時有等待中的輸出_送達一次` |
| `path_設定變更_轉送偏好委派` | 接手 | `AppCoordinatorTests.receive_設定頁改變語言_所有視窗都更新`。畫面到 Coordinator 的接線由 `SettingsLanguageUITests.testOpenLanguagePicker_切換語言後返回再進設定_標籤為目前語言的更多` 保護 |
| `path_設定頁關閉前的輸出_送達父層` | 接手 | 設定變更：`MoreCoordinatorTests.select_設定頁離開時有等待中的設定變更_送達一次`。補送的開啟要求不推入狀態頁：`MoreCoordinatorMigrationStatusTests.receive_目前是其他工具_不要求狀態頁`。訂單功能的預設幣別投影不再存在，表單開啟時自己讀偏好：Kotlin `OrderEditStoreOpenTest.send_新增訂單_以現在時間與預設幣別建立空白表單` |
| `catalogLoadRequested_目錄已載入_轉送載入與完成通知`、`catalog_目錄載入完成_轉送完成委派` | 行為不再存在 | 更多頁不再持有主檔目錄，也不替根功能載入；畫面各自訂閱主檔 |
| `optionAdditionRequested_寫入成功_轉送請求與原表單的結果`、`catalog_新增選項已完成_原樣轉送結果` | 行為不再存在 | 訂單表單自己新增主檔，不再經過更多頁轉送。結果只回到原本的表單由 Kotlin `OrderEditStoreDialogTest.addOption_關閉後才寫入完成_另一個表單只更新選項` 保護 |

### `MoreFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `entrySelected_返回後再進入匯率頁_建立新的Store`、`entrySelected_返回後再進入報價頁_建立新的Store` | 接手 | `MoreCoordinatorTests.select_返回後再開啟_重新建立`。測試用匯率頁，每個工具都由同一個 `select` 建立 |
| `entrySelected_推入客戶頁_工廠建立Store一次` | 接手 | `MoreCoordinatorTests.select_開啟再返回_只建立與關閉自己的Store`、`MoreCoordinatorTests.select_重選同一個工具_保留原本的Store` |
| `toolSelected_換工具與返回_客戶頁Store各關閉一次`、`toolSelected_匯率改選報價再返回_兩個Store各關閉一次`、`toolSelected_訂單來源換到費用項目再返回_各建立與關閉一次` | 接手 | `MoreCoordinatorTests.select_改選另一個工具_取代並關閉前一個`、`MoreCoordinatorTests.select_開啟再返回_只建立與關閉自己的Store` |
| `toolSelected_類別換到對帳狀態與付款方式再返回_各建立與關閉一次` | 接手 | `MoreCoordinatorTests.select_類別換到對帳狀態_重新建立`、`MoreCoordinatorTests.select_開啟再返回_只建立與關閉自己的Store` |
| `entrySelected_推入設定頁_以App版本建立Store一次` | 接手 | `MoreCoordinatorTests.select_設定頁_以App提供的內容建立一次` |

### `MigrationStatusFeatureTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `statusReceived_雙重儲存滿十五天_顯示天數與次數` | 接手 | `MigrationStatusViewStateTests.receive_雙重儲存滿十五天_顯示天數與次數` |
| `statusReceived_阻擋中_帶出阻擋原因且不能比對` | 接手 | `MigrationStatusViewStateTests.receive_阻擋中_帶出阻擋原因且不能比對` |
| `recheckButtonTapped_阻擋中_只重試一次` | 接手 | `MigrationStatusModelTests.recheck_阻擋中_只重試一次` |
| `recheckButtonTapped_阻擋中_送出目前原因的重試` | 接手 | `MigrationStatusModelTests.按鈕_按下_只送出對應的工作` |
| `task_引擎的狀態改變_要求內容並顯示每個狀態` | 接手 | `MigrationStatusModelTests.observe_引擎的狀態改變_要求內容並顯示每個狀態` |
| `task_兩個視窗關掉其中一個_另一個繼續收到狀態` | 接手 | `MigrationStatusModelTests.observe_兩個視窗關掉其中一個_另一個繼續收到狀態` |
| `recheckButtonTapped_連續失敗三次之後_失敗次數歸零並再匯入` | 接手 | `MigrationStatusModelTests.recheck_連續失敗三次之後_失敗次數歸零並再匯入` |
| `recheckButtonTapped_連按兩次_只匯入一次` | 接手 | `MigrationStatusModelTests.recheck_連按兩次_只匯入一次` |
| `compareButtonTapped_匯入完成之後_更新最後比對的時間與結果` | 接手 | `MigrationStatusModelTests.compareStores_匯入完成之後_更新最後比對的時間與結果` |
| `compareButtonTapped_比對途中連按兩次_只再比對一次` | 接手 | `MigrationStatusModelTests.compareStores_比對途中連按兩次_只再比對一次` |
| `checkFormulasButtonTapped_匯入完成之後_只對照公式` | 接手 | `MigrationStatusModelTests.checkFormulas_匯入完成之後_只對照公式` |

### `ActionGroupingScanTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `storeSend_已遷移View_只送出ViewAction`、`reducerChildViewViolations_Features原始碼_不包裝子層ViewAction`、`scanStoreSendContents_送出點片段_判斷與預期一致`、`reducerChildViewViolations_子層片段_判斷與預期一致`、`scanStoreSendContents_符合allowlist的送出點_標記為已使用`、`unusedAllowlistViolations_allowlist沒有對應送出點_回報未使用條目` | 行為不再存在 | TCA 的 action 分組與 reducer 都已移除。畫面只拿得到送出意圖的函式，不能送出其他事件；引用邊界改由 `AppCoordinatorReferenceTests.scan_正式原始碼_引用檔案與允許清單完全一致` 與 `FeatureCoordinatorReferenceTests.scan_正式原始碼_沒有引用其他Feature的Coordinator` 保護 |

### `DependencyConventionScanTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `scanTree_每條規則掃描App與單元測試程式碼_沒有違規` | 接手 | `DependencyConventionScanTests.scanTree_每條規則掃描現行程式碼_沒有違規`。規則內容不同，不只是改名：功能之間的界線與共用容器的規則保留；針對 `@Dependency` 與 `testValue` 的規則隨套件移除，改成不得使用已移除的套件；畫面不讀系統時間改由讀取系統值的規則檢查。掃描範圍多了 UI 測試 |

### `LayerBoundaryTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `composableArchitectureImportViolations_設計系統目錄_不匯入狀態管理套件` | 接手 | `DependencyConventionScanTests.scanTree_每條規則掃描現行程式碼_沒有違規` 的已移除套件規則，掃描整個 App 而不只是設計系統 |
| `filesDeclaringRootStore_功能目錄_僅由兩個根導覽宿主持有` | 接手 | `AppCoordinatorReferenceTests.scan_正式原始碼_引用檔案與允許清單完全一致`。根功能的 Store 換成 `AppCoordinator`，一樣只有清單內的檔案可以引用 |

### `LocalizationCatalogAppLanguageTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `navigationTitleKey_各選取狀態_依所選語言解析` | 接手 | `OrderListViewStateDisplayTextTests.navigationTitle_各種多選狀態_依語言顯示` |

### `MigrationOwnershipScanTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `swiftDataServices_App原始碼_只在Service與鏡像和寫回建立` | 接手 | `MigrationOwnershipScanTests.swiftDataServices_App原始碼_只在鏡像和寫回建立`。三個 Service 檔不再能建立 SwiftData 的版本，允許的檔案變少 |

### `OrderListSnapshotSourceScanTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `listSnapshot_建立清單快照_僅呼叫一次篩選`、`listSnapshot_兩種版面路徑_各取一次快照且重用工具列值`、`dateSections_日期分組_不再次篩選` | 行為不再存在 | Swift 不再篩選與分組訂單，`listSnapshot` 與 `dateSections` 都已刪除，清單內容由共用程式算好。輸入搜尋文字不重建列由 Kotlin `OrderListDataTest.refiltered_輸入搜尋文字前後_同一列是同一個物件` 與 `OrderListStoreBridgeTests.send_搜尋文字_沿用同一個列物件` 保護 |

### `ProjectionWriteBoundaryGuardsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `projectionOwners_檢查主檔路徑_全部存在`、`hasStructDeclaration_正式原始碼_找到所有擁有者`、`findViolations_掃描正式原始碼_只有根功能寫入投影`、`sharedProjectionViolations_掃描正式原始碼_沒有投影寫入`、`sharedProjectionViolations_套用路徑與原始碼_符合預期違規筆數`、`projectionViolations_直接賦值與初始化_符合預期違規筆數` | 行為不再存在 | `@Shared` 投影與它的寫入規則都已移除，訂單、開團與主檔只由共用資料庫的查詢送到畫面 |

### `ProjectionWriteBoundaryOrdersTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `projectionViolations_訂單投影正反片段_符合預期違規筆數`、`projectionViolations_共享開團正反片段_符合預期違規筆數` | 行為不再存在 | `@Shared` 投影與它的寫入規則都已移除，訂單、開團與主檔只由共用資料庫的查詢送到畫面 |

### `ProjectionWriteBoundaryRootProjectionsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `rootProjectionViolations_套用根子層投影片段_符合預期違規筆數` | 行為不再存在 | `@Shared` 投影與它的寫入規則都已移除，訂單、開團與主檔只由共用資料庫的查詢送到畫面 |

### `ProjectionWriteBoundarySharedCampaignsTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `projectionViolations_唯讀開團宣告檔_禁止寫入並允許讀取與傳遞` | 行為不再存在 | `@Shared` 投影與它的寫入規則都已移除，訂單、開團與主檔只由共用資料庫的查詢送到畫面 |

### `ServiceOwnershipScanLookupCatalogCasesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `scan_非主檔功能取得主檔目錄的各種形式_回傳可寫入的檔案與行號` | 行為不再存在 | Swift 沒有可寫入的共用主檔目錄，各功能無從取得 |

### `ServiceOwnershipScanReferenceCasesTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `scan_各種服務引用形式_回傳精確檔案行號與鍵值` | 接手 | `ServiceOwnershipScanReferenceCasesTests.scan_各種服務引用形式_回傳精確檔案行號與服務`。依賴改由 init 傳入，案例從 `@Dependency` 的鍵值換成使用服務型別的寫法 |

### `ServiceOwnershipScanTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `scanTree_正式原始碼_主檔功能以外只讀主檔目錄` | 行為不再存在 | Swift 沒有可寫入的共用主檔目錄。跨功能取得主檔服務仍由 `ServiceOwnershipScanTests.scanTree_正式原始碼_不跨功能取得專屬服務` 檢查 |

### `ServiceTestValueStrictnessTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `rootRequest_載入未覆寫訂單讀取_回報未實作問題` | 接手 | `UnsetOperationTests.unset_呼叫訂單Service沒有指定的操作_測試失敗並指名操作` |
| `presentation_確認刪除_刪除仍回報未實作問題` | 接手 | `UnsetOperationTests.unset_只指定存檔而呼叫刪除_測試失敗並指名刪除` |
| `loadRequested_未覆寫主檔讀取_回報未實作問題` | 行為不再存在 | 畫面不再經由 Swift 的主檔服務讀取，測試沒有這個服務的替身。其他替身沒有指定的操作由 `UnsetOperationTests.unset_呼叫沒有指定的操作_測試失敗並指名操作` 檢查 |

### `TaskFinishConventionScanTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `taskFinish_缺少豁免標記_判定違規`、`taskFinish_豁免理由空白_判定違規`、`taskFinish_同一行有理由_判定合法`、`taskFinish_上一行有理由_判定合法`、`taskClosure_只送出事件_判定合法`、`taskFinish_比較式中的列舉值_不判定違規`、`taskFinish_註解與字串中的文字_不判定違規`、`taskFinish_上一行字串含豁免標記_判定違規`、`taskFinish_區塊註解含豁免標記_判定違規`、`taskFinish_帶識別參數_判定違規`、`taskFinish_功能目錄_沒有未豁免命中` | 行為不再存在 | 守的是 TCA 的 `store.send(…).finish()`，畫面不再有這種寫法 |

### `TestSuiteIntegrityTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `exhaustivityOffUpperBound_窮舉檢查關閉處_不超過記錄上限` | 行為不再存在 | `TestStore` 已移除，沒有可以關閉的窮舉檢查 |
| `defaultNoneBranches_生產碼預設分支回傳無效果_不存在` | 行為不再存在 | `default: return .none` 是 TCA reducer 的寫法，App 已沒有 reducer |
| `storeConstructions_快照測試以外建立Store_不存在`、`storeConstructionFindings_合成樣本_命中位置與預期一致`、`findingsOutsideAllowlist_列出的檔案旁另有建立Store_只回報沒列出的`、`findingsOutsideAllowlist_清單中的檔案沒有建立Store_回報沒用到`、`storeScanFailures_沒有可掃描的檔案_回報失敗` | 行為不再存在 | 守的是測試直接建立 TCA 的 `Store`，套件已移除。重新匯入套件會被 `DependencyConventionScanTests.scanTree_每條規則掃描現行程式碼_沒有違規` 擋下 |

### `VisualTokenScanTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `findViolations_沒有列為例外的畫面_沒有寫死的視覺數值` | 接手 | `VisualTokenScanTests.findViolations_所有畫面_沒有寫死的視覺數值`，不再有例外 |
| `makePendingAdoptions_使用LeoKit的檔案_都不在清單` | 接手 | `VisualTokenScanTests.findViolations_客戶頁_使用LeoKit且沒有違規`、`VisualTokenScanTests.findViolations_所有畫面_沒有寫死的視覺數值` |
| `makePendingAdoptions_每個例外_檔案存在且仍有寫死的數值` | 行為不再存在 | 例外清單已刪除，所有畫面都要符合 |

### `SharedStoreLifetimeTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `remove_移除元素_Store關閉一次` | 接手 | `SharedStoreOwnerTests.update_清空路徑_每個Store各關閉一次`、`SharedStoreListTests.finish_沒有輸出的Store_關閉一次而且沒有事件` |
| `remove_有還沒取走的輸出_送達父層一次` | 接手 | `SharedStoreOwnerTests.update_移除有輸出的Store_輸出送達一次並關閉一次` |
| `remove_收尾前畫面的訂閱醒來_輸出仍送達父層` | 接手 | `SharedStoreOwnerTests.update_移除後畫面才取走輸出_畫面拿不到` |
| `deliverOutputs_第一個輸出移除元素_第二個由收尾補送` | 接手 | `SharedStoreOwnerTests.deliverOutputs_第一個輸出移除元素_第二個仍送達一次` |
| `delegate_畫面還在時送出輸出_和移除時補送的是同一個父層事件` | 接手 | `SharedStoreListTests.finish_有等待中的輸出_關閉並回傳轉換後的事件`、`MoreCoordinatorTests.select_客戶頁離開時有等待中的輸出_送達一次`，後者對兩種時機斷言相同的目的地 |
| `replace_直接換成另一個元素_舊的關閉一次` | 接手 | `SharedStoreOwnerTests.update_換成另一個Store_只關閉舊的` |
| `toolSelected_重選同一個工具_不重建` | 接手 | `MoreCoordinatorTests.select_重選同一個工具_保留原本的Store` |
| `tabSelected_切到別的分頁再切回_沿用同一個實例` | 接手 | `AppCoordinatorTests.select_切換所有分頁再回來_保留每個分頁的堆疊` |
| `gateChanged_重複收到ready_常駐Store只建立一次` | 接手 | `AppCoordinatorSessionTests.dataAvailabilityChanged_重複通知可以使用_各建立一個Store`、`AppCoordinatorSessionTests.dataAvailabilityChanged_資料還不能使用_不建立Store` |
| `toolsCleared_畫面還沒出現_關閉一次` | 接手 | `SharedStoreOwnerTests.update_清空路徑_每個Store各關閉一次`、`AppCoordinatorSessionTests.dataAvailabilityChanged_變成不能使用再恢復_關閉後重新建立` |
| `popFrom_系統返回_關閉一次且保留內容` | 接手 | 關閉一次：`MoreCoordinatorTests.select_開啟再返回_只建立與關閉自己的Store`。關閉後內容不變、意圖沒有作用：`InsightsStoreBridgeTests.close_關閉後_沒有輸出而且送出意圖沒有作用` |
| `remove_沒有最外層的比對_Store不會關閉` | 行為不再存在 | 這是 TCA 要在最外層比對前後狀態的反例。現在移除與收尾在同一個 `update` 裡，沒有會漏掉的外層比對 |
| `body_元素view收到輸出_送成delegate給父層` | 接手 | `SharedStoreContainerViewTests.body_同一個handle的兩個view_輸出只交給父層一次`、`SharedStoreContainerViewTests.send_意圖發出兩個輸出_依序各交出一次` |

### `InsightsStoreBridgeTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `send_畫面出現_取得一次重新載入的輸出` | 接手 | `InsightsStoreBridgeTests.send_畫面出現後點類別_只取得一次導覽輸出`，輸出仍只能取走一次。重新載入的輸出已移除，畫面出現時斷言沒有輸出 |

### `LateFailureCountBridgeTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `lateFailureCount_沒有失敗_先送出零` | 行為不再存在 | 環境不再單獨提供這個次數，Swift 端訂閱它的 client 也已移除；次數改放在啟動狀態裡。由 Kotlin `AppSessionLateFailureTest.send_失敗次數改變_記在狀態裡` 與 Kotlin `AppSessionLateFailureTest.makeAppSessionStore_建立前已經有失敗_仍然告知` 保護，畫面由 `AppCoordinatorLateFailureTests.updateLateFailureNotice_沒有其他呈現_顯示一次` 保護 |

### `LedgerChangeFeedBridgeTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `ledgerChangeFeed_寫入一筆_送出較大的序號` | 行為不再存在 | 變更序號不再匯出給 Swift，共用 Store 自己訂閱。寫入後序號前進由 Kotlin `LedgerWriterTest.write_已接上掛勾_寫回排好之後變更序號才前進` 保護 |

### `PlatformBindingsAssemblyTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `makeBindings_沒有覆寫依賴_建立成功` | 改名 | `PlatformBindingsAssemblyTests.makeBindings_沒有指定系統功能_建立成功` |
| `makeNetworkCapabilities_覆寫依賴_呼叫覆寫的服務` | 改名 | `PlatformBindingsAssemblyTests.makeNetworkCapabilities_指定服務_呼叫指定的服務` |
| `makeAiCapabilities_覆寫依賴_呼叫覆寫的服務` | 改名 | `PlatformBindingsAssemblyTests.makeAiCapabilities_指定服務_呼叫指定的服務` |
| `makePreferenceStorage_覆寫依賴_讀寫覆寫的儲存` | 改名 | `PlatformBindingsAssemblyTests.makePreferenceStorage_指定儲存_讀寫指定的儲存` |
| `makeDeviceCapabilities_覆寫依賴_呼叫覆寫的依賴` | 改名 | `PlatformBindingsAssemblyTests.makeDeviceCapabilities_指定服務與曆法_使用指定的內容`，另外斷言驗證理由使用系統語言 |
| `makeCalendarCapabilities_覆寫依賴_呼叫覆寫的服務` | 改名 | `PlatformBindingsAssemblyTests.makeCalendarCapabilities_指定服務_呼叫指定的服務` |
| `makeEnvironmentEvents_覆寫依賴_回報兩種事件` | 改名 | `PlatformBindingsAssemblyTests.makeEnvironmentEvents_指定服務_回報兩種事件` |

### `SharedWriteThenTCAEditTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `saveRequested_重新載入之後存檔_保留改寫後的值` | 接手 | 改名與更正會改寫訂單：`SharedLookupLedgerTests.renameItem_使用中的主檔_訂單一起改寫`、Kotlin `LookupLedgerTest.countOrders與applyPaymentMethodEdit_訂單使用這個付款方式_回傳依編號排序的改寫訂單`。選項換成新名稱：Kotlin `OrderEditStoreOpenTest.results_主檔更新_替換成功的種類`、`OrderEditRenamedCategoryUITests.testCategoryPickerTapped_商品類別改名後_新訂單選擇器只顯示新名稱`。之後只存自己改的欄位：`OrderEditStoreFactoryTests.send_編輯既有訂單後儲存_寫入並交出更新`。兩個資料庫相同：`LookupWriteBackTests.replay_每一種寫入_SwiftData和共用資料庫相同`、`OrderWriteBackTests.replay_每一種寫入_SwiftData和共用資料庫相同`。TCA 功能和共用 Store 同時存在的情況不再存在 |
| `saveRequested_重新載入之前存檔_回報衝突並保留改寫後的值` | 接手 | 類別改名：`SharedOrderLedgerTests.saveOrder_基底的類別已經改名_丟出衝突並帶目前內容`，斷言不寫入也不寫回。付款方式與對帳狀態：Kotlin `OrderBaseCheckTest.saveOrder_基底有一個欄位不同_回報衝突且不寫入`。表單的說明與繼續：`OrderEditStoreFactoryConflictTests.conflict_別處改了類別後繼續_保留備註並採用新類別` |

### `SnapshotOrderEditTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `task_訂單編輯快照出現_不啟動服務`、`photos_訂單編輯快照照片區段出現_不啟動服務` | 行為不再存在 | 快照測試 (例如 `SnapshotOrderEditSectionsTests.orderEditStatusSection_一般既有訂單_符合基準圖`) 直接以固定的畫面狀態建立區段，不建立 Store，沒有服務可以啟動 |

### `SyntheticOrderListUITests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `testFocusNoteFromLeft_尾端逐鍵注音組字_保留原文並接在尾端` | 平台測試 | `OrderEditZhuyinInputUITests.testFocusFromLeft_備註尾端逐鍵注音組字_存檔重開保留原文與候選字`。注音組字與文字選取只能在 UI 測試驗證；合成的測試畫面已刪除，改在正式的訂單表單驗證 |
| `testFocusNoteFromLeft_游標不在尾端時注音組字_插入在游標處` | 平台測試 | `OrderEditZhuyinInputUITests.testFocusCustomerFromLeft_游標不在尾端時注音組字_插入在游標處`。游標位置只能在 UI 測試驗證 |
| `testFocusSearchFromLeft_逐鍵注音組字_顯示候選字並接續輸入` | 平台測試 | `OrdersSearchInputFocusUITests.testTapLeftToFocus_訂單搜尋逐鍵注音組字_顯示候選字並接續輸入`。注音組字只能在 UI 測試驗證 |
| `testFocusAmountFromLeft_輸入小數點再輸入數字_依序顯示輸入的內容` | 平台測試 | `OrderEditInputFocusUITests.testFocusFromLeft_固定金額輸入小數點再輸入數字_依序顯示輸入的內容`。數字欄還沒解析的文字由平台保存 |
| `testFocusAmountFromLeft_未輸入即離開_還原原本的金額` | 平台測試 | `OrderEditInputFocusUITests.testFocusChargedAmountFromLeft_未輸入即失焦_還原原值且直接取消`。焦點由平台管理 |
| `testFocusAmountFromLeft_輸入後全部刪除_還原原本的金額` | 平台測試 | `OrderEditInputFocusUITests.testFocusChargedAmountFromLeft_輸入後全部刪除_還原原值且直接取消`。焦點與還沒解析的文字由平台管理 |

### `DataMigrationStatusUITests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `testOpenDataMigration_預設啟動_顯示已切換到共用資料庫` | 平台測試 | 導覽與狀態頁的內容：`DataMigrationStatusUITests.testOpenDataMigration_匯入並切換的啟動_顯示已切換到共用資料庫`，斷言相同。預設啟動的種子改成只寫入共用資料庫：`DataMigrationStatusUITests.testOpenDataMigration_預設啟動_種子只在共用資料庫` |

### `ModuleLayersTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `violations_組裝根以外的模組依賴互通驗證模組_列為違規` | 接手 | Kotlin `ModuleLayersTest.violations_組裝根以外的模組依賴只給Debug使用的模組_列為違規`，同一個斷言，另外加上 `:debug-support` |

### `CampaignBaseCheckTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `saveCampaign與renameCampaign_日期差一毫秒且容許一毫秒_寫入並保留資料庫的日期` | 行為不再存在 | 1 毫秒的容許已經移除：存檔的基底由共用程式讀取並保存，不再換算成 `Date` 再換回來。現在日期差 1 毫秒就是衝突，由 Kotlin `CampaignBaseCheckTest.saveCampaign與renameCampaign_基底有一個欄位不同_回報衝突且不寫入` 保護 |
| `saveCampaign與renameCampaign_日期差兩毫秒且容許一毫秒_回報衝突` | 接手 | Kotlin `CampaignBaseCheckTest.saveCampaign與renameCampaign_基底有一個欄位不同_回報衝突且不寫入`，三個日期各差 1 毫秒就回報衝突 |

### `CampaignLedgerTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `saveCampaign與renameCampaign_日期差1毫秒_存回後內容不變` | 行為不再存在 | 1 毫秒的容許已經移除：存檔的基底由共用程式讀取並保存，不再換算成 `Date` 再換回來。現在日期差 1 毫秒就是衝突，由 Kotlin `CampaignLedgerTest.saveCampaign與renameCampaign_日期差1毫秒_視為已經改過` 保護 |
| `saveCampaign與renameCampaign_日期差2毫秒_視為已經改過` | 接手 | Kotlin `CampaignLedgerTest.saveCampaign與renameCampaign_日期差1毫秒_視為已經改過`，標準變嚴 |

### `OrderLedgerTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `saveOrder_日期差1毫秒而商品識別碼大小寫不同_存回後內容不變` | 接手 | 商品識別碼的大小寫：Kotlin `OrderLedgerTest.saveOrder_商品識別碼大小寫不同_存回後內容不變`、`SharedOrderLedgerTests.saveOrder_讀出後原樣存回_成功且日期與識別碼不變`。日期 1 毫秒的容許已經移除 |
| `帶基底的寫入_日期差2毫秒_視為已經改過` | 接手 | Kotlin `OrderLedgerTest.帶基底的寫入_日期差1毫秒_視為已經改過`，儲存、換照片、合併與改日期的斷言相同，標準變嚴 |

### `CampaignDetailStoreTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `send_切換收款_送出相反狀態` | 接手 | Kotlin `CampaignDetailStoreTest.send_切換收款_寫入相反狀態`，由送出輸出改為直接寫入 |

### `CampaignListStoreTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `results_已有內容後訂單讀取失敗_更新開團並可重新讀取` | 接手 | Kotlin `CampaignListStoreTest.results_讀到過之後訂單讀取失敗_更新開團並保留彙總`、Kotlin `CampaignListStoreTest.results_訂單讀取失敗後重試成功_顯示彙總`。讀取失敗時改為保留原本的彙總 |
| `results_提醒讀取失敗_沿用提醒且不顯示通知` | 行為不再存在 | 清單不再訂閱提醒，處理提醒時才讀取。讀不到時由 Kotlin `CampaignReminderReconcilerTest.reconcile_讀不到目前的提醒_回報建立失敗且不建立事件` 保護 |
| `reminder_等待中的改名要求被取代_仍依改名重建` | 接手 | Kotlin `CampaignListStoreTest.reminder_處理中先改名再存一次_依改名重建一次` |

### `DashboardStoreTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `send_讀取失敗後畫面再次出現_重新讀取` | 接手 | Kotlin `DashboardStoreTest.send_讀取失敗後畫面再次出現_重新讀取而且沒有輸出`。通知父層重新載入的輸出已移除 |
| `send_第一次讀取中畫面出現_只通知父層` | 接手 | Kotlin `DashboardStoreTest.send_第一次讀取中畫面出現_不重複讀取也沒有輸出`。通知父層重新載入的輸出已移除 |

### `InsightsStoreTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `send_讀取失敗後畫面再次出現_重新讀取` | 接手 | Kotlin `InsightsStoreTest.send_讀取失敗後畫面再次出現_重新讀取而且沒有輸出`。通知父層重新載入的輸出已移除 |

### `SettingsStoreTest`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `send_沒有資料遷移狀態的入口_不送出目的地` | 接手 | Kotlin `SettingsStoreTest.send_沒有舊版資料_不送出資料遷移狀態頁`。入口改由舊版資料的狀態決定 |

### 缺口的處理

| 項次 | 行為 | 處理 | 測試或理由 |
| --- | --- | --- | --- |
| 1 | 表單開著時，讀取失敗的主檔種類保留原本的內容 | 補測試 | Kotlin `OrderEditStoreOpenTest` 的 `results_其他種類讀取失敗_保留原本的內容` 與 `results_類別讀取失敗_保留原本的類別` |
| 2 | 主檔只有部分種類讀取失敗時，回到前景再讀一次 | 補測試 | Kotlin `LedgerQueriesTest.reloadAfterFailures_付款方式讀取失敗_只補讀主檔` |
| 3 | 付款方式篩選在讀取失敗時保留選項 | 補測試 | 加進 Kotlin `OrderListStoreTest.results_類別主檔讀取失敗_保留類別並重讀` |
| 4 | 沒有選訂單來源時新增付款方式 | 接受 | 付款方式的選擇器要先選訂單來源才能打開，畫面走不到 |

## 移除選取列的底色 (D84)

### `ContrastComplianceTests`

| 被刪的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `text_疊在選取的列_對比達文字下限` | 行為不再存在 | 選取的列不再有底色，沒有需要驗證的顏色組合 |

### `SnapshotCampaignsTests`

| 原本的測試 | 處理 | 接手的測試或理由 |
| --- | --- | --- |
| `campaignListView_選取其中一筆開團_符合基準圖` | 改名 | `campaignListView_選取其中一筆開團_選取的列沒有底色`，基準圖重新錄製 |
