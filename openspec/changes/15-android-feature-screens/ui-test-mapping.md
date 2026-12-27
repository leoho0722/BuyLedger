# iOS UI 測試的對照

iOS 的每個 UI 測試一列，寫出驗證同一個行為的 Android 測試。

- 說明欄空白：Android 測試驗證相同的行為。
- 說明欄有內容：行為或驗證方式有差異，寫出差在哪裡。
- 不適用：Android 沒有這個行為，寫出理由。

由子代理逐一對照原始碼並核對測試名稱；當時沒有對應的 33 個由主對話與兩個子代理補上測試，已併入表中。

## 開團客戶總覽分析 (Campaigns、Customers、Dashboard、Insights)

### `CampaignEditDateRowUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testNewCampaignTapped_新增開團_顯示開團與結單日期列且無提醒時間列` | `CampaignEditFlowTest.open_新增開團_顯示兩個日期列而且沒有提醒時間列` |  |
| `testToggleReminder_開啟訂購提醒_出現提醒時間列` | `CampaignEditFlowTest.toggleReminder_開啟訂購提醒_出現提醒時間列` |  |

### `CampaignsUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testTask_空資料_顯示空狀態` | `CampaignListFlowTest.launch_沒有開團_顯示空狀態` |  |
| `testRetryTapped_每次載入皆失敗_仍顯示失敗畫面與重試鍵` | `CampaignListFlowTest.retry_每次讀取都失敗_仍顯示失敗畫面與重試鍵` |  |
| `testConfirmDelete_長按選單刪除先取消再確認_確認後才移除` | `CampaignListFlowTest.confirmDelete_長按選單先取消再確認_確認後才移除` |  |
| `testDetailSelectionChanged_收合版返回後轉橫向_清空選取並顯示空詳情提示` | `CampaignListFlowTest.goBack_看過詳情後返回並旋轉_停在開團列表` | 已驗證返回並旋轉後停在清單、不再顯示詳情；並排版面的空詳情提示不適用，因為 design 的 Non-Goals 與 decisions「只有 iOS 有的畫面」寫明第一版不做雙欄。 |
| `testDetailSelectionChanged_從總覽點開團_推入詳情且返回後可再開啟` | `DashboardFlowTest.openCampaign_點擊開團卡的一列_顯示開團詳情` | 返回後再開啟同一筆只驗在 iOS：那是清單選取狀態的行為，Android 的清單沒有選取狀態 |

### `CampaignDetailUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testCancelDelete_刪除確認選取消_停留在開團詳情` | `CampaignDetailFlowTest.cancelDelete_刪除確認選取消_停留在開團詳情` |  |
| `testCancelSettle_結團確認選取消_停留詳情且未結團` | `CampaignDetailFlowTest.cancelSettle_結團確認選取消_停留詳情且未結團` |  |
| `testDeleteTapped_刪除失敗提示關閉後再刪除_確認框仍可開啟` | `CampaignDetailFlowTest.confirmDelete_寫入失敗_關閉通知後可以再刪除` |  |
| `testConfirmDelete_詳情確認刪除_返回列表並移除該列` | `CampaignDetailFlowTest.confirmDelete_確認刪除_返回列表並移除該列` |  |
| `testReceiptToggleTapped_未收款訂單標記收款_已收更新且應收不變` | `CampaignDetailFlowTest.toggleReceipt_未收款訂單_已收更新而且應收不變` |  |
| `testReceiptToggleTapped_已收款再切換_已收還原` | `CampaignDetailFlowTest.toggleReceipt_切換兩次_已收還原`<br>`CampaignDetailFlowTest.toggleReceipt_未收款訂單_已收更新而且應收不變` | iOS 另外斷言應收維持 $16,780，切換兩次的測試沒有檢查應收，應收不受收款狀態影響由第二個測試在標記收款時驗證；要完全相同可在切換兩次的測試結尾再檢查一次應收。 |
| `testUnpaidOnlyToggled_開啟_隱藏已收款客戶列` | `CampaignDetailFlowTest.toggleUnpaidOnly_開啟_隱藏已收款客戶列` |  |
| `testDetailSelectionChanged_返回後再進入_保留未收款篩選` | `CampaignDetailFlowTest.reopen_返回後再進入_保留未收款篩選` |  |

### `CampaignsProgressAccessibilityUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testCampaignRow_正體中文_進度標題後接目前值` | `CampaignListFlowTest.semantics_正體中文_進度標題後接目前值` |  |
| `testCampaignRow_英文_進度標題為英文且後接目前值` | `CampaignListFlowTest.semantics_英文_進度標題後接目前值` |  |

### `RootNavigationCampaignLoadFailureUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testTabSelected_開團每次載入皆失敗_返回清單仍穩定顯示失敗畫面` | `CampaignListFlowTest.selectTab_讀取失敗後往返分頁_仍顯示失敗畫面與重試鍵` |  |
| `testTabSelected_開團重試後_分頁仍可切換` | `CampaignListFlowTest.retry_每次讀取都失敗_仍顯示失敗畫面與重試鍵` |  |

### `CampaignEditUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testSaveButtonTapped_新增開團並輸入名稱_列表出現開團` | `CampaignEditFlowTest.save_輸入名稱_列表出現開團` |  |
| `testSaveButtonTapped_開團寫入失敗_表單保留輸入並顯示原因` | `CampaignEditFlowTest.save_寫入失敗_表單保留輸入並顯示原因` |  |
| `testSaveButtonTapped_輔助字級寫入失敗_原因捲到畫面內` | `BLFormProblemTest.show_原因在畫面外出現_捲到原因並朗讀`<br>`CampaignEditFlowTest.save_寫入失敗_表單保留輸入並顯示原因` | 字級兩倍時的自動捲動以開團表單使用的共用元件 BLFormProblem 在測試用長表單驗證，開團表單本身只驗證原因會出現，沒有在大字級下走完整流程。 |
| `testDiscardChanges_開團寫入失敗後捨棄_回到空列表且不含失敗開團` | `CampaignEditFlowTest.discard_寫入失敗後捨棄_回到空列表` |  |
| `testSaveButtonTapped_開啟提醒但行事曆權限被拒_表單關閉後顯示通知` | `CampaignEditFlowTest.save_行事曆權限被拒_表單關閉後顯示通知` |  |
| `testDraftName_輸入草稿後轉向往返_名稱與焦點保留且可續打` | `CampaignEditFlowTest.rotate_輸入草稿_名稱與焦點保留而且可以續打` |  |

### `CustomersUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testTask_空資料_顯示空狀態` | `CustomersFlowTest.launch_沒有訂單_顯示空狀態` |  |

### `RootNavigationCustomerOrdersUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testCustomerTapped_有客戶排行資料_切到訂單清單` | `CustomersFlowTest.click_點選客戶_切到訂單並只看該客戶` |  |
| `testCustomerTapped_AX5字級_列仍可點選切到訂單` | `CustomersFlowTest.click_字級兩倍_仍可捲動並點選客戶` | 以 Android 系統設定的最大字級 (兩倍) 驗證。 |

### `CustomersLoadStateUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testTask_訂單每次讀取皆失敗_顯示失敗訊息與重試鍵而非空狀態` | `CustomersLoadStateTest.launch_訂單讀取失敗_顯示失敗與重試鍵而不是空狀態` |  |
| `testTask_訂單延遲讀取失敗_讀取中顯示載入中且完成後顯示失敗訊息與重試鍵` | `CustomersLoadStateTest.launch_讀取還沒結束_先顯示載入中再顯示失敗` |  |
| `testRetryTapped_訂單延遲讀取失敗後重試_重新顯示載入中且再次失敗` | `CustomersLoadStateTest.retry_再次失敗_回到載入中後仍顯示失敗` |  |
| `testRetryTapped_訂單第一次讀取失敗後重試_顯示客戶` | `CustomersLoadStateTest.retry_只有第一次失敗_顯示客戶` |  |

### `DashboardLayoutUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testPrepareLayoutSnapshot_標準字級_四項KPI兩欄且內容順序固定` | `DashboardFlowTest.layout_標準字級_KPI兩欄而且區塊順序固定` |  |
| `testPrepareLayoutSnapshot_最大輔助字級_四項KPI單欄且數值可由輔助功能讀取` | `DashboardFlowTest.layout_字級兩倍_KPI單欄而且數值可以讀出` |  |

### `DashboardLaunchLoadingUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testTask_冷啟動停在首頁_開團卡列出進行中開團` | `DashboardFlowTest.launch_有進行中開團_開團卡列出開團`<br>`DashboardFlowTest.openCampaign_點擊開團卡的一列_顯示開團詳情` | 第一個測試驗證列出開團，第二個測試捲到那一列並點擊，對應 iOS 確認能捲入可見範圍的部分。 |
| `testRetryTapped_首次訂單讀取失敗_重試後顯示訂單資料` | `DashboardFlowTest.retry_第一次讀取失敗_重試後顯示近期訂單` |  |

### `DashboardMonthlyGoalUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testLaunch_改過月目標後以重設的參數啟動_總覽顯示預設月目標` | `DashboardFlowTest.monthlyGoal_在設定頁修改_總覽顯示新目標` | 使用者看得到的部分 (設定頁改月目標後總覽跟著改) 已驗證；重新啟動後回到預設值是 iOS 測試啟動參數的重設行為，不適用，Android 測試各自使用隔離的安裝與偏好設定。 |

### `InsightsLayoutUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testPrepareLayoutSnapshot_沒有開團資料_卡片固定順序且隱藏開團` | `InsightsFlowTest.layout_沒有開團_卡片順序固定而且沒有開團卡` |  |
| `testPrepareLayoutSnapshot_有開團資料_開團卡位於成本與熱力圖之間` | `InsightsFlowTest.layout_有開團_開團卡在成本與熱度圖之間` |  |

### `InsightsLaunchLoadingUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testTask_冷啟動先開分析頁_每團毛利排行列出開團` | `InsightsFlowTest.launch_直接開分析_毛利排行列出開團` |  |

### `InsightsUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testSelectRange_依序切換三個期間_畫面就緒且分段選取` | `InsightsFlowTest.selectRange_依序切換三個期間_選項是選取狀態` |  |
| `testTask_合併訂單_總覽趨勢類別與開團獲利一致` | `InsightsFlowTest.profit_合併後的訂單_總覽趨勢類別與開團的獲利一致` |  |
| `testTask_空資料_顯示空狀態` | `InsightsFlowTest.launch_沒有訂單_顯示空狀態` |  |

### `DashboardAccessibilityUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testOpen_本月獲利達月目標一半_進度指示器朗讀百分之五十` | `DashboardFlowTest.open_本月獲利達月目標一半_文字顯示百分之五十` | Android 的進度條是裝飾，達成比例由旁邊的文字朗讀 |
| `testTask_淨獲利走勢圖_朗讀整體摘要` | `ChartAccessibilityTest.sparkline_有沒有說明_讀得到或完全隱藏`<br>`ChartAccessibilityTest.sparkline_三個資料點_先讀趨勢再依序讀每一點`<br>`DashboardScreenTest.hero_三個月的走勢_先讀趨勢再依序讀每個月的金額` |  |

### `InsightsChartAccessibilityUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testSelectRange_六個月的長條圖與圈狀圖_朗讀摘要與逐點名稱數值` | `ChartAccessibilityTest.barChart_有正值與負值_逐條朗讀而且摘要指出最高與最低`<br>`ChartAccessibilityTest.donutChart_有多個區段_逐段朗讀而且摘要指出占比最高的一段` | Android 在元件層級驗證朗讀的內容 |

## 表單輸入 (Forms)

### `OrderEditInputFocusUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testFocusChargedAmountFromLeft_零值輸入_即時取代且失焦保留` | `BLNumberFieldTest.type_聚焦後輸入_取代原值而且失焦後保留` | 規則在共用元件 BLNumberField，案例包含整數金額 0 輸入 1000；訂單的實付欄使用同一個元件 |
| `testFocusCustomerFromLeft_既有名稱接續輸入_新增文字接在尾端` | `BLTextFieldTest.focus_從左側點選有文字的欄位_游標在尾端`<br>`OrderEditInputTest.rotate_編輯訂單改客戶名稱_草稿與焦點保留而且可以續打` |  |
| `testFocusChargedAmountFromLeft_未輸入即失焦_還原原值且直接取消` | `OrderEditDiscardTest.cancel_金額只聚焦沒有輸入_直接關閉表單` |  |
| `testFocusChargedAmountFromLeft_輸入後全部刪除_還原原值且直接取消` | `OrderEditDiscardTest.cancel_金額輸入後刪空_還原原值並直接關閉`<br>`BLNumberFieldTest.type_輸入後全部刪除_還原取得焦點時的值` |  |
| `testFocusCustomerFromLeft_再次點左側_原文保留且新字不在尾端` | `BLTextFieldTest.tap_已經聚焦再點左側_游標移到點選的位置` | 規則在共用元件 BLTextField，訂單的客戶名稱欄使用同一個元件 |
| `testTapLeftToFocus_費用比例再次點左側_保留已輸入文字` | `BLNumberFieldTest.tap_已經輸入後再點一次_保留輸入的文字` | 規則在共用元件 BLNumberField，測試的欄位和訂單的比例費用一樣固定兩位小數 |
| `testFocusFromLeft_從品項名稱直接點單價_輸入取代原值` | `BLNumberFieldTest.focus_由另一個數字欄位直接移過來_輸入取代原值` | 同一個測試的後半段由文字欄 (商品名稱) 直接點到數字欄並輸入 95 |
| `testFocusNotesFromFirstLine_多行備註_新增文字接在尾端` | `BLTextFieldTest.focus_點多行文字的第一行_游標在最後一行尾端` | 規則在共用元件 BLTextField，訂單備註使用同一個元件的多行設定 |
| `testFocusFromLeft_固定金額輸入小數點再輸入數字_依序顯示輸入的內容` | `BLNumberFieldTest.type_輸入到小數點_保留小數點而且可以接著輸入`<br>`BLNumberFieldTest.blur_輸入小數_失焦後保留小數`<br>`OrderEditStoreInputTest.send_固定金額費用_原樣保存` | 元件測試驗證輸入中與收鍵盤後的顯示，共用測試驗證固定金額費用的小數照原樣保存 |
| `testDismissNumericKeyboard_零值費用比例輸入小數_依格式捨入` | `BLNumberFieldTest.blur_輸入三位小數_依欄位的小數位數捨入`<br>`OrderEditStoreInputTest.send_輸入百分比_捨入兩位後存成小數` | 元件測試的捨入由測試自己計算，訂單費用真正的捨入由共用測試驗證 |
| `testFocusFromLeft_無卡折抵超過實付金額_保留輸入並提示調整` | `OrderEditInputTest.cardlessDeduction_超過實付金額_保留輸入並提示而且不能儲存` |  |
| `testFocusFromLeft_無卡折抵改回實付以內_提示消失且可儲存` | `OrderEditInputTest.cardlessDeduction_改回實付以內_提示消失而且可以儲存` |  |
| `testFocusChargedAmountFromLeft_已有折抵時提高實付_存檔重開保留折抵` | `OrderEditInputTest.save_已有折抵時提高實付_重開後折抵不變` |  |
| `testFocusChargedAmountFromLeft_已有折抵時輸入再刪空_還原折抵且直接取消` | `OrderEditDiscardTest.cancel_已有折抵時實付刪空_折抵還原並直接關閉` |  |
| `testFocusFromLeft_零值費用比例輸入_即時取代` | `BLNumberFieldTest.type_聚焦後輸入_取代原值而且失焦後保留` | 案例包含固定兩位小數的比例欄輸入 5，離開後顯示 5.00 |
| `testFocusFromLeft_零值費用比例未輸入即失焦_還原原值` | `BLNumberFieldTest.focus_沒有輸入就失焦_先清空再還原原值` | 案例包含固定兩位小數的 0.00 |

### `OrderEditZhuyinInputUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testFocusFromLeft_備註尾端逐鍵注音組字_存檔重開保留原文與候選字` | `OrderEditInputTest.compose_備註尾端逐鍵組字_儲存重開後文字相同` | 以 InputConnection 逐步組字，不經過真的注音鍵盤；tasks 2.3 另要求以真的注音輸入法手動輸入一次 |
| `testFocusCustomerFromLeft_游標不在尾端時注音組字_插入在游標處` | `BLTextFieldTest.compose_游標不在尾端時組字_插入在游標處` | 以 InputConnection 逐步組字，不經過真的注音鍵盤 |
| `testFocusCustomerFromLeft_逐鍵注音組字_保留原文並追加候選字` | `BLTextFieldTest.compose_游標在尾端時組字_保留原文並接上選定的字` | 以 InputConnection 逐步組字，不經過真的注音鍵盤 |

### `QuoteInputFocusUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testFocusFieldFromLeft_既有本金重新輸入_取代原值並更新售價` | `QuoteFlowTest.type_重新輸入本金_取代原值並更新建議售價` |  |
| `testFocusFieldFromLeft_本金直接換到運費_運費清空後輸入且本金不變` | `BLNumberFieldTest.focus_由另一個數字欄位直接移過來_輸入取代原值` | 規則在共用元件 BLNumberField，以相同的 2500 與 30 驗證，報價的兩個欄位使用同一個元件 |
| `testFocusFieldFromLeft_本金未輸入即失焦_聚焦清空且恢復原值` | `BLNumberFieldTest.focus_沒有輸入就失焦_先清空再還原原值` | 案例包含最多兩位小數的本金 2500；空欄的提示「0」不提供給朗讀，所以沒有斷言 |
| `testFocusFieldFromLeft_零值本金輸入中_未失焦即更新建議售價` | `QuoteFlowTest.type_輸入本金還沒失焦_建議售價已經更新` |  |
| `testFocusFieldFromLeft_零值費用比例輸入_取代原值並恢復兩位小數` | `BLNumberFieldTest.type_聚焦後輸入_取代原值而且失焦後保留` | 案例包含固定兩位小數的比例欄輸入 5，離開後顯示 5.00；報價的比例費用使用相同的小數位數 |
| `testFocusFieldFromLeft_本金輸入小數_失焦後保留小數值` | `BLNumberFieldTest.blur_輸入小數_失焦後保留小數`<br>`NumberFieldDraftTest.edit_整數小數與讀不懂的文字_送出數值並在離開後套用格式` | 元件測試的欄位和報價本金一樣最多兩位小數，JVM 案例包含 22.8 |

### `FxInputFocusUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testFocusAmountFromLeft_輸入5_取代預設金額` | `FxFlowTest.rotate_收起鍵盤後_鍵盤保持收起而且內容保留`<br>`FxFlowTest.type_輸入兩次相同金額_結果只算一次`<br>`BLNumberFieldTest.type_聚焦後輸入_取代原值而且失焦後保留` |  |
| `testFocusAmountFromLeft_只聚焦不輸入_收鍵盤後還原預設金額` | `BLNumberFieldTest.focus_沒有輸入就失焦_先清空再還原原值` | 規則在共用元件 BLNumberField，匯率金額使用同一個元件；提示「輸入金額」不提供給朗讀，所以沒有斷言 |
| `testQuickAmountTapped_未聚焦時點按鈕_金額欄顯示該金額` | `FxFlowTest.click_快捷金額_欄位顯示該金額` |  |

### `SettingsInputFocusUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testFocusMonthlyGoalFromLeft_輸入1_取代原值` | `SettingsInputTest.rotate_收起鍵盤後_鍵盤保持收起而且內容保留`<br>`BLNumberFieldTest.type_聚焦後輸入_取代原值而且失焦後保留` | 設定頁的測試輸入 9 並收起鍵盤後只剩 9，代表取代原本的 80000 |
| `testFocusMonthlyGoalFromLeft_只聚焦不輸入_收鍵盤後還原80000` | `BLNumberFieldTest.focus_沒有輸入就失焦_先清空再還原原值`<br>`NumberFieldDraftTest.edit_整數小數與讀不懂的文字_送出數值並在離開後套用格式` | 規則在共用元件 BLNumberField，JVM 案例包含 80000 沒有輸入就離開；Android 空欄的提示是「0」，「目標金額」是列的名稱 |
| `testFocusMonthlyGoalFromLeft_輸入後全部刪除_返回再進仍為80000` | `SettingsInputTest.monthlyGoal_輸入後刪空_還原而且再進設定頁仍相同` |  |

### `OrdersSearchInputFocusUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testTapLeftToFocus_類別搜尋既有保養輸入品_接續在尾端` | `BLSearchFieldTest.focus_從左側點選有文字的搜尋欄_游標在尾端` | 規則在共用元件 BLSearchField，以相同的「保養」與「品」驗證，篩選面板的類別搜尋使用同一個元件 |
| `testTapLeftToFocus_訂單搜尋既有林輸入書_接續在尾端` | `BLSearchFieldTest.focus_從左側點選有文字的搜尋欄_游標在尾端` | 規則在共用元件 BLSearchField，收起鍵盤後再點左側；訂單清單的搜尋使用同一個元件 |
| `testTapLeftToFocus_訂單搜尋逐鍵注音組字_顯示候選字並接續輸入` | `BLSearchFieldTest.compose_逐鍵組字_游標在選定的字之後` | 以 InputConnection 逐步組字，不經過真的注音鍵盤 |
| `testTapLeftToFocus_訂單搜尋深連結取代既有文字_接續在新文字尾端` | `OrderListFlowTest.search_文字由客戶取代後再輸入_接在新文字尾端` |  |

### `CampaignEditInputFocusUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testFocusFromLeft_既有開團名稱接續輸入_新增文字接在尾端` | `BLTextFieldTest.focus_從左側點選有文字的欄位_游標在尾端` | 規則在共用元件 BLTextField，開團名稱使用同一個元件 |
| `testFocusNotesFromFirstLine_開團多行備註接續輸入_新增文字接在尾端` | `BLTextFieldTest.focus_點多行文字的第一行_游標在最後一行尾端` | 規則在共用元件 BLTextField，開團備註使用同一個元件的多行設定 |

### `LookupManagementInputFocusUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testTapLeftToFocus_既有主檔名稱接續輸入_新增文字接在尾端` | `BLTextFieldTest.focus_從左側點選有文字的欄位_游標在尾端` | 規則在共用元件 BLTextField，主檔名稱使用同一個元件 |
| `testTapLeftToFocus_既有付款方式接續輸入_新增文字接在尾端` | `BLTextFieldTest.focus_從左側點選有文字的欄位_游標在尾端` | 規則在共用元件 BLTextField，付款方式名稱使用同一個元件 |

### `MergeFlowInputFocusUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testTapLeftToFocus_合併候選搜尋既有林書宇輸入小_接續在尾端` | `BLSearchFieldTest.focus_從左側點選有文字的搜尋欄_游標在尾端` | 規則在共用元件 BLSearchField，合併候選的搜尋使用同一個元件 |

### `OptionPickerInputFocusUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testTapLeftToFocus_選項搜尋既有新台輸入幣_接續在尾端` | `BLSearchFieldTest.focus_從左側點選有文字的搜尋欄_游標在尾端` | 規則在共用元件 BLSearchField，選項選擇器的搜尋使用同一個元件 |
| `testOrderSourcePickerTapped_訂單來源選擇器_不呈現搜尋欄` | `OrderEditCreateTest.openSourcePicker_訂單來源_沒有搜尋欄` |  |

## 更多與主檔 (More)

### `FeeItemEditUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testSaveButtonTapped_新增比例費用項目_清單顯示算法與數值` | `FeeItemFlowTest.save_新增比例費用_清單顯示算法與數值` |  |
| `testEditButtonTapped_重新開啟剛新增的費用項目_帶出儲存的設定` | `FeeItemFlowTest.open_重新開啟剛新增的項目_帶出儲存的設定` |  |
| `testCancelButtonTapped_比例輸入三位小數後重新開啟_顯示兩位且直接關閉` | `FeeItemFlowTest.open_比例輸入三位小數_重開顯示兩位而且直接關閉` |  |
| `testSaveButtonTapped_比例超出範圍_表單保持開啟並說明範圍` | `FeeItemFlowTest.save_比例超出範圍_表單保持開啟並說明範圍` |  |
| `testSaveButtonTapped_輔助字級寫入失敗_原因捲到畫面內` | `FeeItemFlowTest.save_字級兩倍而且寫入失敗_捲到失敗的原因` |  |
| `testSaveButtonTapped_費用項目改名撞名_呈現單一確認框與三個動作` | `FeeItemFlowTest.save_改名撞名_只出現一個確認框與三個動作` |  |
| `testTapAlertButton_合併確認選取消_兩筆費用項目都保留` | `FeeItemFlowTest.save_撞名確認選取消_表單與兩筆項目都保留` |  |
| `testTapAlertButton_合併並保留既有設定_只剩一筆且預設值不變` | `FeeItemFlowTest.merge_保留既有設定_只剩一筆而且預設值不變` |  |
| `testTapAlertButton_合併並改用新設定_只剩一筆且採用輸入的預設值` | `FeeItemFlowTest.merge_改用新設定_只剩一筆而且採用輸入的值` |  |

### `OrderSourceEditUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testSaveButtonTapped_設定自身與付款費用_重新進入仍顯示設定` | `OrderSourceFlowTest.save_設定來源費用與付款費用_重新開啟仍是相同設定` |  |
| `testEditButtonTapped_編輯有設定的訂單來源_表單帶出既有費用與付款方式` | `OrderSourceFlowTest.open_有設定的訂單來源_帶出費用與付款方式` |  |
| `testSaveButtonTapped_訂單來源改名撞名_確認後才合併` | `OrderSourceFlowTest.save_改名撞名_確認後才合併` |  |
| `testCancelButtonTapped_訂單來源有未儲存變更_確認後才捨棄` | `OrderSourceFlowTest.cancel_有未儲存的變更_確認後才捨棄` |  |

### `DataMigrationStatusUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testOpenDataMigration_預設啟動_種子只在共用資料庫` | 不適用 | Android 沒有 SwiftData 舊資料，也不提供資料遷移狀態頁 (design 的不做項目、decisions「只有 iOS 有的畫面」、android-app 規格「No migration entry on Android」)；沒有入口另由 SettingsFlowTest.launch_顯示設定頁_沒有資料遷移的入口 驗證。 |
| `testOpenDataMigration_匯入並切換的啟動_顯示匯入切換與停用的時間` | 不適用 | 匯入、切換與停用舊資料庫都是 SwiftData 遷移的流程，Android 固定回報 LegacyDataState.ABSENT，沒有這些階段與狀態頁 (design 的啟動與導覽兩節)。 |
| `testLaunch_要求切換中止_顯示阻擋畫面且狀態頁打得開` | 不適用 | 這是舊資料切換中止的阻擋頁，design 列為沒有對應畫面的 iOS 功能；Android 自己的帳本開啟失敗畫面是另一個行為，由 LedgerFailureFlowTest 驗證。 |
| `testLaunch_新增訂單後以相同種子重新啟動_不保留上次的遷移檔案` | 不適用 | 驗證 iOS UI 測試啟動參數要清掉遷移檔案 (ui-test-launch-harness「Migration files do not survive a relaunch」)，Android 沒有遷移檔案，測試改以 TestInstallation 隔離每次安裝。 |

### `LaunchRecoveryUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testConfirm_移開共用資料庫後以空白帳本開始_重新啟動仍是空的` | `LedgerFailureFlowTest.confirmMove_檔頭毀損_整份移開並以空白帳本開始` | Android 沒有舊資料可以匯入，移開後直接是空白帳本，不必再選；重新啟動由同一類別的 `launch_移開做完但紀錄還在_開啟新的帳本` 驗證 |
| `testConfirm_移開共用資料庫後從舊資料重新匯入_看得到訂單` | 不適用 | Android 沒有舊版資料庫，移開之後不能重新匯入 (design 的啟動一節)。 |

### `OrderEditRenamedCategoryUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testCategoryPickerTapped_商品類別改名後_新訂單選擇器只顯示新名稱` | `OrderEditCreateTest.openCategoryPicker_商品類別改名後_只列出新名稱`<br>`LookupManagementFlowTest.rename_商品類別改名_清單只顯示新名稱` | 選擇器的測試以共用 Store 改名，從管理畫面改名的操作由第二個測試驗證。 |

### `RootNavigationMoreUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testEntrySelected_寬版同工具重開保留_不同工具替換` | 不適用 | 只適用 iPad 入口與工具並排的寬版 (窄版會略過)，Android 第一版不做雙欄 (design 的不做項目、decisions「只有 iOS 有的畫面」)，工具開著時看不到入口列。 |
| `testEntrySelected_收合版原生返回_清空目前工具` | `AppNavigationFlowTest.backButton_分頁裡開著工具_回到第一個畫面`<br>`AppNavigationFlowTest.goBack_分頁裡開著工具_先回到第一個畫面再離開App`<br>`SettingsFlowTest.toggleAiSummary_離開設定頁再回來_保留新的值` | 前兩個驗證返回後堆疊只剩更多的入口清單，第三個在返回後再從入口清單點進設定。 |

### `SettingsPreferenceUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testAiSummaryToggled_切換後離開再返回_保留新的值` | `SettingsFlowTest.toggleAiSummary_離開設定頁再回來_保留新的值` |  |
| `testOpenPrivacyPolicy_正體中文與英文_開到對應的段落` | `SettingsFlowTest.openPrivacyPolicy_正體中文與英文_開到對應的段落` |  |
| `testAiKeySaveTapped_輸入後儲存_顯示使用自己的而且不顯示內容` | `AiKeySheetTest.save_輸入金鑰後儲存_改用自己的金鑰而且不再顯示內容`<br>`AiKeySheetTest.type_只有空白_不能儲存` |  |
| `testAiKeyClearConfirmed_取消後再確認_改回BuyLedger提供` | `AiKeySheetTest.clear_確認清除_金鑰移除而且改用提供的服務` | Android 確認詢問當下金鑰還在，沒有操作取消 |

### `SettingsAIModelUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testOpenAIModelPicker_有選單_列出三個模型的名稱` | `AiModelFlowTest.selectModel_選擇Haiku_重新開啟後保留而且摘要使用它`<br>`AiModelPickerTest.open_不能自行輸入_只有選單的模型` |  |
| `testAiSummaryModelSelected_選擇Haiku_重新進入仍保留且摘要使用它` | `AiModelFlowTest.selectModel_選擇Haiku_重新開啟後保留而且摘要使用它` |  |
| `testOpenAIModelPicker_從未取得選單_顯示目前的模型且不列出選項` | `AiModelFlowTest.retry_從未取得選單_取得之後可以選擇`<br>`AiModelPickerTest.open_沒有模型而且不能自行輸入_說明無法取得` | Android 沒有取得選單時，模型那一列不能點，在同一頁說明無法取得並提供重試，不進入選擇畫面 |
| `testAiModelMenuRetryTapped_第二次取得選單_改以選單的名稱顯示` | `AiModelFlowTest.retry_從未取得選單_取得之後可以選擇` |  |

### `LookupManagementUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testSaveButtonTapped_新增商品類別_清單出現新名稱` | `LookupManagementFlowTest.save_新增商品類別_清單出現新名稱` |  |
| `testSaveButtonTapped_商品類別改名_管理清單只顯示新名稱` | `LookupManagementFlowTest.rename_商品類別改名_清單只顯示新名稱` |  |
| `testConfirmDelete_確認刪除商品類別_清單移除該名稱` | `LookupManagementFlowTest.confirmDelete_商品類別_清單移除而且筆數減少` | 滑動刪除改成列尾的選單 (decisions D17)。 |
| `testConfirmDelete_確認刪除費用項目_清單移除該名稱` | `FeeItemFlowTest.confirmDelete_沒有被引用的費用項目_清單移除而且筆數減少` | 滑動刪除改成列尾的選單 (decisions D17)。 |
| `testConfirmDelete_確認刪除訂單來源_清單移除該名稱` | `OrderSourceFlowTest.confirmDelete_沒有設定的訂單來源_清單移除而且筆數減少` | 滑動刪除改成列尾的選單 (decisions D17)。 |
| `testConfirmDelete_刪除付款方式先取消再確認_確認後才移除` | `PaymentMethodFlowTest.confirmDelete_先取消再確認_確認後才移除` |  |
| `testConfirmDelete_刪除寫入失敗_顯示操作失敗提示` | `LookupWriteFailureTest.confirmDelete_寫入失敗_顯示通知而且項目與筆數不變` |  |
| `testTapAlertButton_刪除失敗提示按知道了_保留項目且筆數不變` | `LookupWriteFailureTest.confirmDelete_寫入失敗_顯示通知而且項目與筆數不變` |  |
| `testConfirmDelete_長按選單刪除寫入失敗_顯示操作失敗提示` | `LookupWriteFailureTest.confirmDelete_寫入失敗_顯示通知而且項目與筆數不變` | Android 的主檔列沒有長按選單，對應的入口是列尾的選單與朗讀的動作 (decisions D17)，測試兩種都走過。 |
| `testTapAlertButton_長按選單刪除失敗提示按知道了_保留項目且筆數不變` | `LookupWriteFailureTest.confirmDelete_寫入失敗_顯示通知而且項目與筆數不變` | Android 的主檔列沒有長按選單，對應的入口是列尾的選單與朗讀的動作 (decisions D17)，測試兩種都走過。 |
| `testDeleteButtonTapped_刪除失敗提示關閉後再刪除_重新呈現確認框` | `LookupWriteFailureTest.confirmDelete_失敗通知關閉後_可以再開啟刪除確認` |  |
| `testDiscardChangesButtonTapped_新增表單開著時刪除失敗_表單關閉後才顯示通知` | `LookupWriteFailureTest.confirmDelete_新增表單開著時失敗_表單關閉後顯示一次通知` |  |
| `testTapAlertButton_刪除確認按取消_項目保留且筆數不變` | `LookupManagementFlowTest.cancelDelete_刪除確認選取消_保留項目而且沒有寫入` |  |
| `testSaveButtonTapped_新增寫入失敗_表單保留輸入並顯示原因` | `LookupWriteFailureTest.save_新增寫入失敗_表單保留輸入並顯示原因` |  |
| `testDiscardChangesButtonTapped_新增寫入失敗後捨棄_清單不出現新名稱` | `LookupWriteFailureTest.discard_新增寫入失敗後捨棄_清單沒有新名稱也沒有載入錯誤` |  |
| `testTask_首次載入失敗_顯示載入錯誤文字` | `LookupWriteFailureTest.launch_主檔第一次讀取失敗_顯示載入錯誤` |  |
| `testDraftName_改名表單轉向後續輸入_草稿保留且單層sheet` | `LookupManagementFlowTest.rotate_改名表單輸入後_草稿保留而且只有一層表單` |  |
| `testCancelButtonTapped_新增表單有未儲存內容_顯示捨棄確認` | `LookupManagementFlowTest.cancel_新增表單有輸入_下滑不做事而取消與返回先確認` |  |
| `testTapAlertButton_捨棄確認選繼續編輯_保留草稿且單層sheet` | `LookupManagementFlowTest.cancel_新增表單有輸入_下滑不做事而取消與返回先確認` |  |
| `testDiscardChangesButtonTapped_確認捨棄_關閉表單不新增項目` | `LookupManagementFlowTest.discard_新增表單有輸入_關閉表單而且不新增` |  |
| `testSaveButtonTapped_信用卡開啟銀行匯款旗標_列的分類值為銀行匯款` | `PaymentMethodFlowTest.save_信用卡開啟銀行匯款_列顯示銀行匯款` |  |

## 工具 (Tools)

### `RootNavigationToolLoadUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testTabSelected_匯率延遲讀取中切分頁後切回_讀取完成後顯示失敗訊息且可重試` | `FxFlowTest.selectTab_讀取中切走再切回_顯示失敗而且可以重試` |  |
| `testTabSelected_報價延遲讀取中切分頁後切回_讀取完成後顯示失敗訊息且可重試` | `QuoteFlowTest.selectTab_讀取中切走再切回_顯示失敗而且可以重試` |  |

### `QuoteUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testTypePrincipal_輸入商品本金_顯示建議售價` | `QuoteFlowTest.type_輸入本金還沒失焦_建議售價已經更新` |  |
| `testCurrencySelected_選取非預設幣別_報價頁套用來源幣別` | `QuoteFlowTest.selectCurrency_選美元_關閉選擇器而且來源幣別是美元` |  |
| `testItemPrice_轉向後續輸入_本金寫回同一欄` | `QuoteFlowTest.rotate_輸入本金後_焦點與內容保留而且可以續打` |  |
| `testRotateToLandscape_收鍵盤後轉向_鍵盤保持收起` | `QuoteFlowTest.rotate_收起鍵盤後_鍵盤保持收起而且內容保留` |  |
| `testDismissSheetBySwipe_幣別選擇器不選就關閉_還能開啟其他選擇器` | `QuoteFlowTest.openPicker_幣別沒有選取就關閉_幣別不變而且可以開其他選擇器` |  |

### `FxUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testTypeAmount_選美元後輸入金額_依固定匯率換算` | `FxFlowTest.type_選美元後輸入金額_依固定匯率換算` |  |
| `testTypeAmount_重複輸入相同金額_換算結果只計一次` | `FxFlowTest.type_輸入兩次相同金額_結果只算一次` |  |
| `testAmount_轉向後續輸入_金額寫回同一欄` | `FxFlowTest.rotate_輸入金額後_焦點與內容保留而且可以續打` |  |
| `testRotateToLandscape_收鍵盤後轉向_鍵盤保持收起` | `FxFlowTest.rotate_收起鍵盤後_鍵盤保持收起而且內容保留` |  |
| `testDismissSheetBySwipe_幣別選擇器不選就關閉_還能再開啟` | `FxFlowTest.openCurrencyPicker_沒有選取就關閉_可以再開啟` |  |

### `SettingsGoalInputUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testMonthlyProfitGoalTWD_轉向後續輸入_目標金額寫回同一欄` | `SettingsInputTest.rotate_輸入月目標後_焦點與內容保留而且可以續打` |  |
| `testRotateToLandscape_收鍵盤後轉向_鍵盤保持收起` | `SettingsInputTest.rotate_收起鍵盤後_鍵盤保持收起而且內容保留` |  |

### `OptionPickerCurrencyUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testOpenDefaultCurrency_設定頁開啟預設幣別_推入畫面並以返回鍵回到設定頁` | `SettingsFlowTest.selectCurrency_搜尋後選取_預設幣別改變`<br>`CurrencyPickerTest.dismiss_按返回鍵_只回報關閉` | iOS 推入畫面，Android 開啟選擇器的 sheet；都能以返回回到設定頁而不改變幣別 |
| `testOptionLabel_設定頁正體中文_顯示名稱` | `BLOptionPickerTest.optionLabel_幣別選項_中文顯示名稱而且英文顯示代碼`<br>`SettingsFlowTest.selectCurrency_搜尋後選取_預設幣別改變` | 四個入口共用同一個 CurrencyPicker：列標題的文字由元件測試驗證，設定頁的測試確認入口開啟它並列出依語言命名的幣別。 |
| `testSearch_設定頁正體中文輸入代碼_只保留新台幣列` | `BLOptionPickerTest.search_輸入幣別代碼或名稱_只留下符合的列`<br>`CurrencySearchTermsTest.currencySearchTerms_正體中文_包含代碼與中文名稱`<br>`SettingsFlowTest.selectCurrency_搜尋後選取_預設幣別改變` | 代碼搜尋由元件測試驗證，設定頁的測試在畫面上以名稱搜尋。 |
| `testSearch_設定頁正體中文輸入名稱_只保留新台幣列` | `BLOptionPickerTest.search_輸入幣別代碼或名稱_只留下符合的列`<br>`CurrencyPickerTest.search_輸入部分名稱_只列出符合的幣別`<br>`CurrencySearchTermsTest.currencySearchTerms_正體中文_包含代碼與中文名稱`<br>`SettingsFlowTest.selectCurrency_搜尋後選取_預設幣別改變` |  |
| `testOptionLabel_設定頁英文_顯示代碼` | `BLOptionPickerTest.optionLabel_幣別選項_中文顯示名稱而且英文顯示代碼`<br>`SettingsFlowTest.selectCurrency_搜尋後選取_預設幣別改變` | 英文的列標題由元件測試驗證；沒有測試在 App 語言切成英文後開啟正式的 CurrencyPicker，入口測試使用裝置的語言。 |
| `testSearch_設定頁英文輸入代碼_只保留新台幣列` | `BLOptionPickerTest.search_輸入幣別代碼或名稱_只留下符合的列`<br>`SettingsFlowTest.selectCurrency_搜尋後選取_預設幣別改變` | 英文的代碼搜尋由元件測試驗證，入口測試使用裝置的語言。 |
| `testSearch_設定頁英文輸入名稱_只保留新台幣列` | `BLOptionPickerTest.search_輸入幣別代碼或名稱_只留下符合的列`<br>`CurrencySearchTermsTest.currencySearchTerms_英文_包含完整的名稱`<br>`CurrencyPickerTest.search_輸入部分名稱_只列出符合的幣別`<br>`SettingsFlowTest.selectCurrency_搜尋後選取_預設幣別改變` | 英文的名稱搜尋由元件測試與 JVM 測試驗證，入口測試使用裝置的語言。 |
| `testOptionLabel_報價頁正體中文_顯示名稱` | `BLOptionPickerTest.optionLabel_幣別選項_中文顯示名稱而且英文顯示代碼`<br>`QuoteFlowTest.selectCurrency_選美元_關閉選擇器而且來源幣別是美元` | 列標題的文字由元件測試驗證，報價頁的測試確認入口開啟共用的 CurrencyPicker 並列出依語言命名的幣別。 |
| `testSearch_報價頁正體中文輸入代碼_只保留新台幣列` | `BLOptionPickerTest.search_輸入幣別代碼或名稱_只留下符合的列`<br>`CurrencySearchTermsTest.currencySearchTerms_正體中文_包含代碼與中文名稱`<br>`QuoteFlowTest.selectCurrency_選美元_關閉選擇器而且來源幣別是美元` | 報價頁的測試沒有在畫面上搜尋；搜尋由四個入口共用的 CurrencyPicker 提供，呼叫端不能關閉，由元件測試驗證。 |
| `testSearch_報價頁正體中文輸入名稱_只保留新台幣列` | `BLOptionPickerTest.search_輸入幣別代碼或名稱_只留下符合的列`<br>`CurrencyPickerTest.search_輸入部分名稱_只列出符合的幣別`<br>`CurrencySearchTermsTest.currencySearchTerms_正體中文_包含代碼與中文名稱`<br>`QuoteFlowTest.selectCurrency_選美元_關閉選擇器而且來源幣別是美元` | 報價頁的測試沒有在畫面上搜尋；搜尋由共用的 CurrencyPicker 提供，由元件測試驗證。 |
| `testOptionLabel_報價頁英文_顯示代碼` | `BLOptionPickerTest.optionLabel_幣別選項_中文顯示名稱而且英文顯示代碼`<br>`QuoteFlowTest.selectCurrency_選美元_關閉選擇器而且來源幣別是美元` | 英文的列標題由元件測試驗證；沒有測試在 App 語言切成英文後開啟正式的 CurrencyPicker，入口測試使用裝置的語言。 |
| `testSearch_報價頁英文輸入代碼_只保留新台幣列` | `BLOptionPickerTest.search_輸入幣別代碼或名稱_只留下符合的列`<br>`QuoteFlowTest.selectCurrency_選美元_關閉選擇器而且來源幣別是美元` | 報價頁的測試沒有在畫面上搜尋；英文的代碼搜尋由元件測試驗證。 |
| `testSearch_報價頁英文輸入名稱_只保留新台幣列` | `BLOptionPickerTest.search_輸入幣別代碼或名稱_只留下符合的列`<br>`CurrencySearchTermsTest.currencySearchTerms_英文_包含完整的名稱`<br>`CurrencyPickerTest.search_輸入部分名稱_只列出符合的幣別`<br>`QuoteFlowTest.selectCurrency_選美元_關閉選擇器而且來源幣別是美元` | 報價頁的測試沒有在畫面上搜尋；英文的名稱搜尋由元件測試與 JVM 測試驗證。 |
| `testOptionLabel_匯率頁正體中文_顯示名稱` | `BLOptionPickerTest.optionLabel_幣別選項_中文顯示名稱而且英文顯示代碼`<br>`FxFlowTest.type_選美元後輸入金額_依固定匯率換算` | 列標題的文字由元件測試驗證，匯率頁的測試確認入口開啟共用的 CurrencyPicker 並列出依語言命名的幣別。 |
| `testSearch_匯率頁正體中文輸入代碼_只保留新台幣列` | `BLOptionPickerTest.search_輸入幣別代碼或名稱_只留下符合的列`<br>`CurrencySearchTermsTest.currencySearchTerms_正體中文_包含代碼與中文名稱`<br>`FxFlowTest.type_選美元後輸入金額_依固定匯率換算` | 匯率頁的測試沒有在畫面上搜尋；搜尋由四個入口共用的 CurrencyPicker 提供，呼叫端不能關閉，由元件測試驗證。 |
| `testSearch_匯率頁正體中文輸入名稱_只保留新台幣列` | `BLOptionPickerTest.search_輸入幣別代碼或名稱_只留下符合的列`<br>`CurrencyPickerTest.search_輸入部分名稱_只列出符合的幣別`<br>`CurrencySearchTermsTest.currencySearchTerms_正體中文_包含代碼與中文名稱`<br>`FxFlowTest.type_選美元後輸入金額_依固定匯率換算` | 匯率頁的測試沒有在畫面上搜尋；搜尋由共用的 CurrencyPicker 提供，由元件測試驗證。 |
| `testOptionLabel_匯率頁英文_顯示代碼` | `BLOptionPickerTest.optionLabel_幣別選項_中文顯示名稱而且英文顯示代碼`<br>`FxFlowTest.type_選美元後輸入金額_依固定匯率換算` | 英文的列標題由元件測試驗證；沒有測試在 App 語言切成英文後開啟正式的 CurrencyPicker，入口測試使用裝置的語言。 |
| `testSearch_匯率頁英文輸入代碼_只保留新台幣列` | `BLOptionPickerTest.search_輸入幣別代碼或名稱_只留下符合的列`<br>`FxFlowTest.type_選美元後輸入金額_依固定匯率換算` | 匯率頁的測試沒有在畫面上搜尋；英文的代碼搜尋由元件測試驗證。 |
| `testSearch_匯率頁英文輸入名稱_只保留新台幣列` | `BLOptionPickerTest.search_輸入幣別代碼或名稱_只留下符合的列`<br>`CurrencySearchTermsTest.currencySearchTerms_英文_包含完整的名稱`<br>`CurrencyPickerTest.search_輸入部分名稱_只列出符合的幣別`<br>`FxFlowTest.type_選美元後輸入金額_依固定匯率換算` | 匯率頁的測試沒有在畫面上搜尋；英文的名稱搜尋由元件測試與 JVM 測試驗證。 |
| `testOptionLabel_訂單編輯正體中文_顯示名稱` | `BLOptionPickerTest.optionLabel_幣別選項_中文顯示名稱而且英文顯示代碼`<br>`OrderEditCreateTest.selectCurrency_搜尋後選取_訂單幣別改變` | 列標題的文字由元件測試驗證，訂單表單的測試確認入口開啟共用的 CurrencyPicker 並列出依語言命名的幣別。 |
| `testSearch_訂單編輯正體中文輸入代碼_只保留新台幣列` | `BLOptionPickerTest.search_輸入幣別代碼或名稱_只留下符合的列`<br>`CurrencySearchTermsTest.currencySearchTerms_正體中文_包含代碼與中文名稱`<br>`OrderEditCreateTest.selectCurrency_搜尋後選取_訂單幣別改變` | 代碼搜尋由元件測試驗證，訂單表單的測試在畫面上以名稱搜尋。 |
| `testSearch_訂單編輯正體中文輸入名稱_只保留新台幣列` | `BLOptionPickerTest.search_輸入幣別代碼或名稱_只留下符合的列`<br>`CurrencyPickerTest.search_輸入部分名稱_只列出符合的幣別`<br>`CurrencySearchTermsTest.currencySearchTerms_正體中文_包含代碼與中文名稱`<br>`OrderEditCreateTest.selectCurrency_搜尋後選取_訂單幣別改變` |  |
| `testOptionLabel_訂單編輯英文_顯示代碼` | `BLOptionPickerTest.optionLabel_幣別選項_中文顯示名稱而且英文顯示代碼`<br>`OrderEditCreateTest.selectCurrency_搜尋後選取_訂單幣別改變` | 英文的列標題由元件測試驗證；沒有測試在 App 語言切成英文後開啟正式的 CurrencyPicker，入口測試使用裝置的語言。 |
| `testSearch_訂單編輯英文輸入代碼_只保留新台幣列` | `BLOptionPickerTest.search_輸入幣別代碼或名稱_只留下符合的列`<br>`OrderEditCreateTest.selectCurrency_搜尋後選取_訂單幣別改變` | 英文的代碼搜尋由元件測試驗證，入口測試使用裝置的語言。 |
| `testSearch_訂單編輯英文輸入名稱_只保留新台幣列` | `BLOptionPickerTest.search_輸入幣別代碼或名稱_只留下符合的列`<br>`CurrencySearchTermsTest.currencySearchTerms_英文_包含完整的名稱`<br>`CurrencyPickerTest.search_輸入部分名稱_只列出符合的幣別`<br>`OrderEditCreateTest.selectCurrency_搜尋後選取_訂單幣別改變` | 英文的名稱搜尋由元件測試與 JVM 測試驗證，入口測試使用裝置的語言。 |

### `QuoteFeesUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testOrderSourceSelected_選蝦皮與信用卡_帶入費用並算出建議售價` | `QuoteFeesFlowTest.selectSource_選蝦皮與信用卡_帶入費用並算出建議售價` |  |
| `testTypeTargetMargin_達到上限後降回_先顯示說明再恢復數字` | `QuoteFeesFlowTest.type_目標毛利到上限再降回_先顯示說明再恢復售價` |  |

## 導覽與啟動 (Navigation、Smoke)

### `RootNavigationScenarioUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testEntrySelected_收合版設定頁左緣拖曳_返回入口清單` | `AppNavigationFlowTest.goBack_分頁裡開著工具_先回到第一個畫面再離開App` | 左緣拖曳在 Android 是系統的返回操作，測試以系統返回從設定回到更多的入口。 |
| `testSelectTab_App鎖定時根分頁不可用_記錄診斷失敗` | `AppLockFlowTest.launch_已啟用App鎖定_驗證通過後才顯示內容` | 對應的是鎖定時沒有分頁可以點；記錄診斷失敗是 iOS 測試工具 AppNavigator 自己的行為，Android 沒有。 |

### `SettingsLanguageUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testOpenLanguagePicker_切換語言後返回再進設定_標籤為目前語言的更多` | `SettingsFlowTest.selectLanguage_切換成英文_系統的App語言改變而且重新啟動後保留` | Android 的返回鍵朗讀固定的「返回」而不是上一頁標題，測試確認切換後再進設定時是英文的 Back。 |
| `testOpenLanguagePicker_英文改選正體中文_停在設定頁改為中文且返回鈕為更多` | `SettingsFlowTest.changeSystemAppLanguage_從英文改成正體中文_設定頁顯示正體中文`<br>`AppTabBarTest.setAppLanguage_英文與正體中文互換_分頁與標題跟著改變` | Android 由系統設定改變 App 語言；設定頁的選單切換由上一列的測試驗證 |

### `RootNavigationLoadFailureUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testTabSelected_訂單每次讀取皆失敗_三頁穩定顯示失敗畫面` | `OrderListLoadStateTest.selectTab_每次讀取都失敗_三頁都停在失敗與重試鍵` |  |
| `testTabSelected_訂單延遲讀取中離開分析頁_清單仍收到失敗結果` | `OrderListLoadStateTest.selectTab_讀取途中離開分析_清單由載入中變成失敗` |  |

### `OrderEditDraftRotationUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testDraft_新增訂單草稿轉向後續打_同欄且單一sheet` | `OrderEditInputTest.rotate_新增訂單輸入客戶名稱_草稿與焦點保留而且可以續打`<br>`OrderEditDiscardTest.cancel_有修改時選繼續編輯_留在表單` | Android 的訂單表單佔滿視窗而不是 sheet (E1)；旋轉後以唯一的欄位讀取內容，取消時的捨棄確認由第二個測試驗證。 |

### `OrdersSelectionUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testBatchStatusMenuButton_寬版多選已選取訂單_批次鈕與筆數位於視窗上半部` | 不適用 | 只驗證 iPad 並排時清單欄筆數與批次鈕的位置，design 的 Non-Goals 寫明第一版不做雙欄；單欄的批次鈕與筆數由 OrderSelectionFlowTest.select_選取一筆_批次操作與已選筆數都看得到 驗證。 |
| `testOrderSelectionToggled_收合版多選選取兩筆_筆數只在導覽列標題出現一次` | `OrderSelectionFlowTest.select_選取兩筆_已選筆數只顯示一次` |  |

### `OrdersAdaptiveLayoutUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testDetailSelectionChanged_並排選取後反覆轉向與改選_路徑與詳情同為當前訂單` | 不適用 | 驗證 iPad 在並排與收合之間切換及並排時改選，design 的 Non-Goals 寫明第一版不做雙欄；單欄旋轉後仍是同一筆由 OrderDetailFlowTest.rotate_顯示訂單詳情_仍是同一筆訂單 驗證。 |
| `testDetailSelectionChanged_首次進入訂單並轉向_點選前維持未選取` | `OrderListFlowTest.rotate_還沒點選訂單_停在清單而且不開啟詳情`<br>`OrderListFlowTest.rotate_橫向_有可以點的訂單列與篩選入口` | 第二個測試驗證橫向點選訂單後才開啟詳情；寬版的未選取提示屬於雙欄，不適用。 |
| `testSearchTextChanged_並排已選取後搜尋命中與排除_命中保留選取且排除後清空` | 不適用 | 要在詳情旁邊同時操作搜尋，只有 iPad 並排時成立，design 的 Non-Goals 寫明第一版不做雙欄。 |
| `testStatusFilterSelected_iPhone收合版_膠囊可捲動點選且不進入系統列` | `OrderListFlowTest.selectStatus_捲到後面的狀態_可以點選而且不被分頁列遮住` |  |
| `testRotateToLandscape_訂單已選取轉向往返_路徑保留且並排框線不重疊` | `OrderDetailFlowTest.rotate_顯示訂單詳情_仍是同一筆訂單` | 對應單欄時旋轉後保留詳情的部分；並排框線不重疊屬於雙欄，不適用。 |

### `DashboardAdaptiveLayoutUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testKpiValue_標準與輔助字級_四項數值一致且成本存在` | `DashboardFlowTest.kpi_標準與兩倍字級_四項數值相同` |  |
| `testKpiTile_寬版總覽_內容未佔滿且左右等距` | `DashboardFlowTest.rotate_橫向比內容寬_KPI限制寬度並置中` | Android 以手機橫向的寬度驗證，內容寬度的上限是 720 dp。 |

### `AppLockLoadFailureUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testScenePhaseChanged_冷啟動解鎖時訂單延遲讀取失敗_總覽收到失敗結果` | `AppLockLoadFailureTest.launch_鎖定期間讀取訂單_解鎖後顯示讀取失敗` |  |
| `testScenePhaseChanged_背景上鎖回前景解鎖_總覽收到失敗結果` | `AppLockLoadFailureTest.returnToForeground_讀取訂單時鎖定_解鎖後顯示讀取失敗` |  |

### `CampaignsAdaptiveLayoutUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testDetailSelectionChanged_並排選取開團_目前開團列帶選取特徵` | 不適用 | 選取列只在 iPad 清單與詳情並排時看得到，design 的 Non-Goals 寫明第一版不做雙欄。 |

### `RootNavigationContinuityUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testTabSelected_側邊欄展開後切分頁與轉向_樣式目的地與徽章正確` | `DashboardFlowTest.activeOrders_有進行中的訂單_訂單分頁顯示徽章`<br>`AppTabBarTest.activeOrderCount_筆數改變_徽章的數字跟著改變` | 只對照徽章；側邊欄不適用，第一版不做平板版面。徽章讀不到朗讀內容，以顯示的顏色與影像確認。 |
| `testRevealSidebarIfCollapsed_訂單已選取並套用篩選_選取與篩選不變` | 不適用 | 受測動作是展開 iPad 根側邊欄，Android 只有底部分頁列，沒有根樣式可以切換 (design 的 Non-Goals 不做平板版面)。 |
| `testTabSelected_首次進入更多_寬版顯示提示且收合版顯示入口列` | `MoreScreenTest.click_每一個入口_開啟對應的畫面`<br>`MoreScreenTest.show_字級兩倍_每一個入口都捲動得到` | 對應收合版顯示入口列的部分；寬版的未選取提示屬於雙欄，不適用。 |
| `testTabSelected_更多設定頁在前景時往返分頁_設定頁保留` | `AppNavigationFlowTest.selectTab_走過每個分頁再回來_保留開著的工具`<br>`AppNavigationFlowTest.backButton_分頁裡開著工具_回到第一個畫面` | 對應往返分頁保留設定與返回入口的部分；側邊欄樣式的切換不適用。 |
| `testTabSelected_更多客戶頁已選取客戶時往返分頁_客戶頁與搜尋保留` | `CustomersFlowTest.selectTab_點選客戶後往返更多與訂單_客戶名單與搜尋都保留` |  |
| `testTabSelected_開團詳情已套用未收款篩選_往返分頁後篩選保留` | `CampaignDetailFlowTest.selectTab_旋轉後往返分頁_保留詳情與未收款篩選` |  |
| `testRevealSidebarIfCollapsed_橫向訂單前景_膠囊與新增鈕在保留區外` | 不適用 | 驗證內容避開 iPad 側邊欄的保留區，Android 沒有側邊欄 (design 的 Non-Goals 不做平板版面)。 |
| `testRotateToLandscape_開團與更多已選取目的地轉向往返_目的地保留` | `CampaignDetailFlowTest.selectTab_旋轉後往返分頁_保留詳情與未收款篩選`<br>`SettingsInputTest.rotate_輸入月目標後_焦點與內容保留而且可以續打` |  |

### `RootNavigationReadableWidthUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testEntrySelected_寬版開啟商品類別_內容限寬並置中` | `LookupListScreenTest.list_橫向比內容寬_限制寬度並置中` | 以手機橫向的寬度驗證，內容寬度的上限是 720 dp。 |
| `testEntrySelected_寬版開啟設定_內容限寬並置中` | `SettingsFlowTest.rotate_橫向比內容寬_限制寬度並置中` | 以手機橫向的寬度驗證，內容寬度的上限是 720 dp。 |

### `AdaptiveLayoutCheckCounterexampleTests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testIdentifierCheck_錯ID_檢查失敗` | 不適用 | 驗證 iOS 測試工具 IdentifierCheck 的反例，不啟動 App，沒有使用者看得到的行為，Android 測試沒有這個工具。 |
| `testKPIPresenceCheck_成本缺失_檢查失敗` | 不適用 | 驗證 iOS 測試工具 KPIPresenceCheck 的反例，不啟動 App，沒有使用者看得到的行為，Android 測試沒有這個工具。 |
| `testBoundsCheck_越界frame_檢查失敗` | 不適用 | 驗證 iOS 測試工具 BoundsCheck 的反例，不啟動 App，沒有使用者看得到的行為，Android 測試沒有這個工具。 |
| `testPathCheck_More路徑丟失_檢查失敗` | 不適用 | 驗證 iOS 測試工具 PathCheck 的反例，不啟動 App，沒有使用者看得到的行為，Android 測試沒有這個工具。 |
| `testLayoutChecks_正常結果_全部通過` | 不適用 | 驗證上述四種 iOS 測試工具不會誤判正常結果，不啟動 App，Android 測試沒有這些工具。 |

### `OnboardingUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testDecline_第一次開啟_進入主內容而且不再詢問` | `OnboardingFlowTest.launch_還沒選擇而且不同意_顯示總覽而且不再詢問` |  |
| `testLaunch_第一次安裝_選擇之後從空白帳本開始而且沒有資料遷移入口` | `OnboardingFlowTest.launch_還沒選擇而且不同意_顯示總覽而且不再詢問` | Android 沒有舊資料要匯入，每個測試都從沒有資料的裝置開始，設定頁也沒有資料遷移的入口 |
| `testAllow_之後在設定關閉_重新啟動仍是關閉` | `OnboardingFlowTest.launch_還沒選擇而且同意_開始收集而且不再詢問`<br>`SettingsFlowTest.toggleTelemetry_關閉再開啟_立刻套用而且保存` | 同意與之後在設定關閉分成兩個測試；重新啟動後沿用由第一個驗證 |
| `testOpenPrivacyPolicyAndReturn_還沒選擇_開啟瀏覽器而且回來仍在詢問` | `OnboardingFlowTest.openPrivacyPolicy_還沒選擇_開啟網頁而且仍在詢問` | Android 測試攔下開啟瀏覽器的要求並核對網址，再把 App 移到背景與回來 |
| `testOpenPrivacyPolicy_正體中文與英文_開到對應的段落` | `OnboardingFlowTest.openPrivacyPolicy_還沒選擇_開啟網頁而且仍在詢問`<br>`SettingsFlowTest.openPrivacyPolicy_正體中文與英文_開到對應的段落` | Android 兩個畫面共用同一個開啟的動作，兩種語言由設定頁驗證 |
| `testLaunch_開啟App鎖定_解鎖之後才詢問` | `OnboardingFlowTest.launch_App鎖定而且還沒選擇_解鎖之後才詢問` |  |

### `BLUITestConfigurationUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testLaunchArguments_訂單延遲失敗預設秒數_帶延遲情境與8秒` | 不適用 | 驗證 iOS 專用的測試啟動參數 (-BLUITestLoadFailure、-BLUITestReadDelaySeconds)，Android 測試在行程內以 ScriptedQueryFault 與 TestGate 注入失敗與等待，沒有啟動參數。 |
| `testLaunchArguments_匯率延遲失敗指定12秒_帶延遲情境與12秒` | 不適用 | 驗證 iOS 專用的測試啟動參數，Android 測試直接注入匯率的替身與 TestGate，沒有啟動參數。 |
| `testLaunchArguments_沒有讀取失敗_不帶延遲秒數參數` | 不適用 | 驗證 iOS 專用的測試啟動參數，Android 測試沒有啟動參數。 |
| `testLaunch_有資料後改以空資料重啟_總覽顯示空狀態` | `DashboardFlowTest.launch_沒有訂單_顯示建立第一筆訂單` | 對應空帳本時總覽的空狀態；不殘留上一次的資料是測試隔離，Android 的每個測試由 TestInstallation 使用自己的目錄並在結束時刪除。 |
| `testLaunch_空資料種子_訂單清單顯示空狀態` | `OrderListFlowTest.launch_沒有訂單_顯示空狀態` |  |
| `testLaunch_有資料種子_總覽顯示內容且訂單清單列出三筆訂單` | `DashboardFlowTest.launch_沒有開團_不顯示開團卡`<br>`OrderListFlowTest.launch_三筆訂單_清單列出三筆` | 第一個測試使用同一組三筆訂單的種子，確認總覽顯示近期訂單。 |
| `testLaunch_英文啟動後不指定語言重啟_不沿用英文且顯示中文` | 不適用 | 驗證 iOS 以啟動參數指定的語言不會留到下一次啟動；Android 的語言存在系統的個別 App 語言，沒有指定時跟隨系統而不是固定中文 (decisions 的 D7)。 |
| `testLaunch_指定固定參考時間_日期副標題符合該時間且列出種子訂單` | `DashboardFlowTest.launch_指定現在的時間_日期副標題與最新訂單相符` |  |
| `testLaunch_指定固定參考時間_種子訂單依今天與昨天分區段` | `OrderListFlowTest.sections_今天與昨天的訂單_分在今天與昨天區段` |  |
| `testSaveButtonTapped_行事曆替身授予權限_不出現系統權限彈窗` | `CampaignEditFlowTest.save_行事曆已授權_建立提醒並回到詳情` | 使用行事曆的替身，儲存後回到詳情並顯示提醒時間；系統權限視窗若出現會擋住詳情，但測試沒有另外斷言它不存在。 |

### `RootNavigationOrientationUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testRotateToLandscape_含開團與訂單資料_根導覽與訂單篩選符合裝置版面` | `OrderListFlowTest.rotate_橫向_有可以點的訂單列與篩選入口`<br>`CampaignDetailFlowTest.selectTab_旋轉後往返分頁_保留詳情與未收款篩選` | 第一個測試驗證橫向的篩選入口，第二個在橫向以底部分頁列切換分頁；regular 版面不適用。 |

### `AppLockUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testRetryUnlockTapped_驗證替身失敗_重試後仍停在鎖定畫面` | `AppLockFlowTest.unlock_再試一次仍失敗_重新說明而且仍鎖著` |  |
| `testScenePhaseChanged_App鎖定啟用且驗證成功_冷啟動自動解鎖顯示一般內容` | `AppLockFlowTest.launch_已啟用App鎖定_驗證通過後才顯示內容` |  |
| `testScenePhaseChanged_未啟用App鎖定_冷啟動直接顯示一般內容` | `AppLaunchTest.launch_新安裝_建立空的帳本並顯示總覽`<br>`AppSessionLockTest.send_沒有啟用鎖定_不上鎖也不驗證` | 鎖定時不組成一般內容，看得到總覽就代表沒有鎖定；第二個是共用 Store 的測試。 |

### `OrdersOrientationUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testRotateToLandscape_含開團與訂單資料_訂單頁符合裝置版面` | `OrderListFlowTest.rotate_橫向_有可以點的訂單列與篩選入口` |  |

### `InsightsOrientationUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testRotateToLandscape_含開團與訂單資料_分析頁符合裝置版面` | `InsightsFlowTest.rotate_橫向_可以捲到類別排行與成本圖` |  |

### `DashboardOrientationUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testRotateToLandscape_含開團與訂單資料_首頁符合裝置版面` | `DashboardFlowTest.rotate_橫向_可以捲到營收KPI而且在視窗內` |  |

### `RootNavigationLaunchUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testVisibleRootTabCount_首次啟動_顯示五個原生分頁` | `AppTabBarTest.appTabBar_開啟_依序顯示五個分頁`<br>`AppNavigationFlowTest.selectTab_走過每個分頁再回來_保留開著的工具` | 第二個測試在正式的 App 裡點過全部五個分頁。 |
| `testTabSelected_原生More與側邊欄切換_顯示品牌標記及五個入口` | 不適用 | 側邊欄與品牌標記只存在 iPad 的 regular 版面，Android 只有底部分頁列 (design 的 Non-Goals 不做平板版面)。 |
| `testTabSelected_依序切過其他四個分頁後_總覽畫面就緒` | `AppNavigationFlowTest.selectTab_走過每個分頁再回來_保留開著的工具`<br>`DashboardFlowTest.monthlyGoal_在設定頁修改_總覽顯示新目標` | 第一個測試依序切過全部分頁，第二個驗證從更多切回總覽後內容出現。 |

### `RootNavigationEnglishResidueUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testOpen_英文介面走訪各分頁與可到達畫面_沒有中文固定文字` | `WrittenTextScanTest.writtenTexts_全部畫面_沒有寫死的中文`<br>`CrossPlatformTextTest.textDifferences_兩個平台的字串_只有允許清單的差異` | Android 不走訪畫面：掃描程式確認文字都來自字串資源，再比對英文資源與 iOS 相同 |
| `testOpen_英文介面的空資料畫面_沒有中文固定文字` | `WrittenTextScanTest.writtenTexts_全部畫面_沒有寫死的中文`<br>`CrossPlatformTextTest.textDifferences_兩個平台的字串_只有允許清單的差異` | 同上 |
| `testDateHeader_英文介面的今天與昨天訂單_區段標題為英文` | `OrderListFlowTest.sections_今天與昨天的訂單_分在今天與昨天區段` | 英文的文字由字串資源的比對驗證 |
| `testVerify_固定中文與沒有文字_檢查失敗` | 不適用 | 驗證 iOS 走訪測試使用的檢查工具，Android 沒有這個工具 |

### `RootNavigationTabRestorationUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testTabSelected_停在分析分頁後重新啟動_回到總覽分頁` | `OptimizedBuildTest.open_開著開團詳情時移除App_從總覽開始` |  |

## 訂單詳情與編輯 (Orders/Detail、Orders/Edit)

### `AISummaryUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testAiSummaryTapped_AI未開啟_顯示提示且可關閉` | `AiSummaryFlowTest.open_AI未開啟_顯示提示而且可以關閉` | 以 grep 計算，Orders/Detail 與 Orders/Edit 實際共 32 個 func test (任務寫約 37 個)，已全部列出 |
| `testAiSummaryTapped_AI已開啟_顯示摘要且可關閉` | `AiSummaryFlowTest.open_AI已開啟_顯示摘要而且可以關閉` |  |
| `testAiSummaryTapped_儲存再清除自己的金鑰_依序使用自己的與發放的憑證` | `AiSummaryFlowTest.open_清除自己的金鑰前後_依序使用自己的與發放的憑證` |  |

### `OrderDetailUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testDetailSelectionChanged_完整資料訂單_摘要卡顯示營收成本與獲利` | `OrderDetailFlowTest.open_完整資料的訂單_摘要顯示營收成本與獲利` |  |
| `testLaunch_清除無卡旗標後重啟_獲利持久化為五百二十三元` | `PaymentMethodFlowTest.clearCardless_確認更正後重新啟動_訂單獲利已重算並保存`<br>`PaymentMethodFlowTest.clearCardless_取消更正_說明筆數而且訂單與分類不變` | Android 由訂單清單的列讀取獲利 453 與 523，iOS 由詳情的摘要卡讀取 |

### `PhotoViewerUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testSwipeToNextPhoto_點第三張縮圖_從第三張開始並可換頁返回` | `PhotoViewerTest.open_點第三張縮圖_從第三張開始而且可以換頁返回`<br>`PhotoViewerTest.open_檔案不在的照片_說明原因而且返回後仍在表單` | 只看照片後關閉表單不會詢問，由第二個測試驗證 |
| `testTapPhotoThumbnail_點第二張縮圖_畫面顯示第二張` | `PhotoViewerTest.open_點第三張縮圖_從第三張開始而且可以換頁返回`<br>`BLPhotoViewerTest.swipe_由第二張開始左右滑動_依順序換頁而且停在兩端` | 訂單表單的測試點第三張；從第二張開始由元件測試驗證 |
| `testToggleZoom_放大後左滑_還原後才換頁` | `BLPhotoViewerTest.doubleTap_放大後拖曳再點兩下_還原之後才能換頁` |  |
| `testPhotoRemoved_點第一張縮圖的刪除鈕_照片移除且不開啟檢視器` | `OrderEditPhotosTest.deletePhoto_檔案不在的照片_儲存後只剩另一張` | Android 的測試刪除第二張 (檔案不在的照片)，同樣確認沒有開啟檢視 |

### `MergeFlowUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testDismissSheetBySwipe_合併確認未修改_關閉表單並回到詳情` | `OrderMergeFlowTest.dismiss_確認表單沒有修改_直接關閉並回到詳情` | Android 的長表單佔滿視窗、沒有下滑關閉 (decisions.md E1)，以系統的返回操作驗證同一個結果 |
| `testTapCandidate_照片合計超過上限_推入挑選步驟而返回後重新挑選` | `OrderMergeFlowTest.goBack_捲動清單後進照片步驟再返回_停在原位置`<br>`OrderMergeFlowTest.select_照片合計七張_最多保留五張而且可以更換`<br>`OrderMergeStoreTest.send_返回候選清單_清掉挑選` | 返回候選清單後重新挑選，由共用模組的測試驗證，兩個平台共用這條規則 |

### `OrderDetailMoreMenuUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testCancelTapped_由更多選單開啟編輯後取消_返回原訂單詳情` | `OrderDetailFlowTest.edit_從更多選單開啟後取消_回到同一筆訂單而且總收款不變` |  |
| `testCancelTapped_由更多選單開啟合併後取消_返回原訂單詳情` | `OrderDetailFlowTest.merge_從更多選單開啟後取消_回到同一筆訂單而且總收款不變` |  |
| `testCancelDelete_刪除確認選取消_保留原訂單詳情` | `OrderDetailFlowTest.cancelDelete_刪除確認選取消_留在原訂單` |  |
| `testDeleteTapped_刪除失敗提示關閉後再刪除_確認框仍可開啟` | `OrderDetailFlowTest.confirmDelete_寫入失敗_留在詳情而且可以再刪除` |  |

### `OrderEditDirtyUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testCancelTapped_進過選擇器返回且未修改_關閉表單` | `OrderEditDiscardTest.cancel_進過選擇器沒有修改_直接關閉`<br>`OrderEditDiscardTest.cancel_新增表單沒有修改_回到清單` |  |
| `testTapAlertButton_有變更後取消選繼續編輯_停留在表單` | `OrderEditDiscardTest.cancel_有修改時選繼續編輯_留在表單` |  |
| `testDiscard_有變更後取消選捨棄變更_關閉表單並回到清單` | `OrderEditDiscardTest.discard_有修改_關閉表單並回到清單` |  |

### `OrderEditDateRowUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testEditTapped_編輯既有訂單_顯示日期列與頁尾時間戳` | `OrderEditCreateTest.open_編輯既有訂單_顯示訂購日期與時間戳`<br>`OrderEditDateTest.pickOrderDate_先選日期再選時間_日期與時間都更新` | 第一個測試驗證頁尾時間戳，日期列由第二個測試實際點開 |

### `OrderEditPaymentMethodUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testPaymentMethodPickerTapped_未選訂單來源_付款方式列停用並提示先選來源` | `OrderEditFeesTest.paymentMethod_還沒選訂單來源_停用並提示先選來源` |  |
| `testPaymentMethodPickerTapped_選蝦皮後開選擇器_只列接受的付款方式` | `OrderEditFeesTest.openPaymentPicker_選蝦皮後_只列接受的付款方式` |  |

### `OrderEditCreateUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testNewOrderTapped_預設幣別日圓_幣別顯示日圓` | `OrderEditCreateTest.open_預設幣別是日圓_幣別是日圓而且列出主檔類別` |  |
| `testCategoryPickerTapped_預設幣別日圓_新訂單類別選擇器保留主檔選項` | `OrderEditCreateTest.open_預設幣別是日圓_幣別是日圓而且列出主檔類別` |  |
| `testNewOrderTapped_首頁建立第一筆訂單且預設幣別日圓_幣別顯示日圓` | `DashboardFlowTest.createFirstOrder_預設幣別是日圓_表單是日圓而且列出主檔類別` |  |
| `testCategoryPickerTapped_預設幣別日圓_首頁建單後類別選擇器保留主檔選項` | `DashboardFlowTest.createFirstOrder_預設幣別是日圓_表單是日圓而且列出主檔類別` |  |
| `testCategorySelected_客戶與來源已填後選商品類別_儲存按鈕轉為可用` | `OrderEditCreateTest.save_填完客戶來源與類別_儲存由停用變成可用` |  |
| `testSaveTapped_填寫必填與實付金額_清單出現新訂單` | `OrderEditCreateTest.save_填寫必填與實付金額_清單出現新訂單` |  |

### `OrderEditFeesUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testOrderSourceSelected_選蝦皮_帶入平台手續費` | `OrderEditFeesTest.selectSource_選蝦皮_帶入平台手續費並保留自動帶入的費用` |  |
| `testPaymentMethodSelected_選蝦皮後選信用卡_帶入平台與金流手續費` | `OrderEditFeesTest.selectPaymentMethod_選蝦皮再選信用卡_帶入兩種手續費`<br>`OrderEditStoreInputTest.send_選訂單來源與付款方式_帶入費用` | 選付款方式後刷卡手續費仍是 1.50 只由共用測試 (第二個) 驗證 |
| `testOrderSourceSelected_信用卡訂單換到官方網站_保留付款方式並改用官方網站的金流手續費` | `OrderEditFeesTest.selectSource_換到也接受信用卡的來源_保留付款方式並換成新的費用`<br>`FeeEntryResolutionParityTest.compute_所有案例_和對照檔相同` | 換來源後其他來源的費用與數值不變，另由共用規則的對照案例涵蓋每一種組合。 |
| `testOrderSourceSelected_信用卡訂單換到Instagram_重選付款方式後才能存檔` | `OrderEditFeesTest.selectSource_換到不接受信用卡的來源_重選付款方式後才能儲存` |  |
| `testFeeItemSelected_其他成本區加入包材費_選擇器排除已有項目並帶入預設值` | `OrderEditFeesTest.addFee_已有刷卡手續費_選擇器不列它而且帶入預設值` |  |
| `testFeeDeleted_滑動刪除包材費_費用列消失` | `OrderEditFeesTest.deleteFee_刪除包材費_費用列消失` | Android 不做滑動刪除，改用看得見的刪除鈕 (decisions.md D17、P3)，結果相同 |

### `OrderEditKeyboardDismissUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testSubmitCustomerName_文字鍵盤顯示中_按return收起鍵盤` | `BLTextFieldTest.imeAction_按完成_收起鍵盤`<br>`OrderEditInputTest.rotate_新增訂單收起鍵盤後_鍵盤保持收起` | 收起鍵盤由共用的文字欄位元件驗證，訂單表單的客戶名稱使用同一個元件 |
| `testTapNumericKeyboardDone_數字鍵盤顯示中_收起鍵盤` | `BLNumberFieldTest.imeAction_按完成_收起鍵盤並保留輸入` | 由共用的數字欄位元件驗證，訂單表單的客戶實付使用同一個元件；Android 以鍵盤的完成鍵收起 |
| `testTapTextMenuItem_文字鍵盤顯示中_全選後剪下清空欄位且鍵盤保留` | `KeyboardDismissalTest.paste_點系統文字選單的貼上_貼上文字而且保留焦點與鍵盤` | Android 以貼上驗證同一條規則，而且只在 Android 16 以下自動執行；Android 17 的文字選單由系統另外繪製，手動確認 |
| `testPhotoRemoved_備註鍵盤顯示中點刪除鈕_照片移除且鍵盤保留` | `KeyboardDismissalTest.click_輸入中點選按鈕_保留焦點`<br>`OrderEditPhotosTest.deletePhoto_檔案不在的照片_儲存後只剩另一張` | 點選按鈕不收起鍵盤由共用的表單元件驗證，刪除照片由訂單表單的測試驗證；沒有測試同時做兩件事 |

### `OrderEditAddOptionUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testAddOrderSourceTapped_從訂單來源選擇器輸入名稱新增_回到表單並選取新來源` | `OrderEditCreateTest.addSource_從訂單來源選擇器新增_關閉選擇器並選取新來源` | iOS 在選擇器裡推入新增的畫面，Android 以對話框輸入名稱；新增之後都回到表單並選取 |
| `testAddPaymentMethodTapped_從付款方式選擇器新增_回到表單並選取新項目` | `OrderEditCreateTest.addPaymentMethod_選蝦皮後新增_選取並加入接受的清單`<br>`OrderEditStoreDialogTest.addOption_新增付款方式_來源接受並選取` | 重開後仍列出新項目只由共用測試 (第二個) 驗證 |
| `testAddCategoryTapped_從商品類別選擇器輸入名稱新增_回到表單並選取新類別` | `OrderEditStoreDialogTest.addOption_一般訂單新增類別_取代選取`<br>`OrderEditCreateTest.addCategory_從選擇器開啟_對話框有一個欄位與說明` | 四種主檔用同一個新增流程，Android 的畫面以訂單來源與對帳狀態操作整段 |
| `testAddReconciliationStatusTapped_從對帳狀態選擇器輸入名稱新增_回到表單並選取新狀態` | `OrderEditStatusTest.add_在選擇器新增對帳狀態_套用到訂單並加入主檔` | |
| `testTapBack_新增選項頁輸入名稱後返回_放棄輸入並回到選擇器` | `OrderEditCreateTest.cancelSource_輸入名稱後取消_不詢問並回到選擇器` | Android 的付款方式用 sheet，有輸入時先確認，由 `OrderEditStoreDialogTest.addOption_取消_有輸入時先確認` 涵蓋 |
| `testTapBack_寫入途中離開新增選項頁而失敗_選擇器上說明原因` | 不適用 | Android 的新增表單在寫入途中不能關閉；說明的文字由 `OrderEditScreenTest` 比對 |
| `testTapBack_寫入途中返回表單_寫完之前不能取消` | 不適用 | 同上，寫入途中回不到訂單表單 |

## 訂單清單與篩選 (Orders/Filters、Orders/Regular，以及直接放在 Orders/ 的檔案 (不含 Detail 與 Edit))

### `OrdersNavigationUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testDetailSelectionChanged_收合版選取訂單後原生返回_詳情顯示營收4980且path清空` | `OrderDetailFlowTest.open_點選訂單_顯示該筆的客戶與營收而且可以返回清單`<br>`OrderDetailFlowTest.goBack_顯示訂單詳情_回到清單` |  |
| `testDetailSelectionChanged_選取訂單_path與詳情同步` | `OrderDetailFlowTest.open_點選訂單_顯示該筆的客戶與營收而且可以返回清單` |  |
| `testDetailSelectionChanged_改選另一筆訂單_path與詳情同步` | 不適用 | 只適用清單與詳情並排，Android 第一版不做雙欄 (design 的 Non-Goals)，手機要先返回清單才能改選；取代詳情的導覽規則由 AppCoordinatorTest 案例表第 12 列驗證 |
| `testSearchTextChanged_搜尋排除詳情後恢復結果_清除path且不自動選取` | 不適用 | 只適用並排版面，Android 單欄開著詳情時沒有搜尋欄，也沒有詳情欄的無選取提示 (design 的 Non-Goals)；排除後收起、恢復後不重開的規則由 AppCoordinatorTest 案例表第 30 列驗證 |
| `testClearFiltersTapped_類別篩選已排除詳情_清除後不自動選取訂單` | 不適用 | 只適用並排版面，Android 單欄開著詳情時不能操作篩選 (design 的 Non-Goals)；清除篩選後不重開詳情的規則由 AppCoordinatorTest 案例表第 30 列驗證 |
| `testCancelTapped_由詳情開啟編輯後取消_返回同筆詳情` | `OrderDetailFlowTest.edit_從更多選單開啟後取消_回到同一筆訂單而且總收款不變` |  |
| `testNewOrderTapped_訂單清單點新增_只呈現一層表單` | `OrderEditCreateTest.open_連續點新增_只開啟一層表單` |  |
| `testCancelTapped_新增表單未修改取消_回到訂單清單` | `OrderEditDiscardTest.cancel_新增表單沒有修改_回到清單` |  |

### `OrdersLoadFailureUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testRetryTapped_訂單每次讀取皆失敗_重新讀取後仍顯示失敗與重試鍵` | `OrderListLoadStateTest.retry_每次讀取都失敗_回到載入中後仍顯示失敗與重試鍵` |  |

### `OrderEditRotationUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testDraft_編輯草稿與焦點轉向往返_保留草稿焦點與單一Sheet` | `OrderEditInputTest.rotate_編輯訂單改客戶名稱_草稿與焦點保留而且可以續打` |  |

### `OrdersUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testStatusFilterSelected_選已確認_留下已確認訂單並篩掉集運中訂單` | `OrderListFlowTest.selectStatus_選已確認_只留下已確認的訂單` |  |
| `testSearchTextChanged_輸入客戶名稱_留下該客戶訂單並篩掉他人訂單` | `OrderListFlowTest.search_輸入客戶名稱_只留下該客戶的訂單` |  |
| `testTapSearchEndButton_窄版輸入後關閉搜尋_標題恢復且搜尋欄回到原位` | 不適用 | 驗證 iOS 系統搜尋列按「關閉」後恢復導覽列；Android 的 BLSearchField 是清單裡的一般輸入欄，沒有關閉鈕，標題也不會隱藏 (design 的 UI 測試盤點列為系統搜尋列不適用) |
| `testTapSearchEndButton_窄版收鍵盤後關閉搜尋_標題恢復且搜尋欄回到原位` | 不適用 | 驗證 iOS 系統搜尋列收鍵盤後按「關閉」恢復導覽列；Android 的搜尋欄沒有關閉鈕，標題也不會隱藏 (design 的 UI 測試盤點列為系統搜尋列不適用) |
| `testTapSearchEndButton_窄版清除文字後關閉搜尋_標題恢復且搜尋欄回到原位` | 不適用 | 驗證 iOS 系統搜尋列清除文字後按「關閉」恢復導覽列；Android 的搜尋欄沒有關閉鈕 (design 的 UI 測試盤點列為系統搜尋列不適用)，清除文字本身由 OrderListFlowTest.search_按搜尋鍵再清除_保留結果而且清除後依其他篩選 驗證 |
| `testSearchTextChanged_沒有符合的訂單_顯示空狀態` | `OrderListFlowTest.search_沒有符合的訂單_顯示空狀態` |  |
| `testOrderRow_英文清單_訂單列識別值不隨語言翻譯` | 不適用 | 驗證 iOS 測試用來找訂單列的識別值不受語言影響；Android 的識別值由 `BLTestTags.order` 直接用訂單編號組成，不經過字串資源 |

### `OrdersPaymentMethodMenuUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testPaymentMethodFilterSelected_選信用卡_清單只列信用卡八筆` | `OrderFilterFlowTest.apply_選信用卡_那一列顯示信用卡而且清單八筆` | Android 的付款方式在篩選面板內選擇，套用後以篩選入口的文字與筆數驗證 |
| `testPaymentMethodFilterSelected_選信用卡_觸發鈕標記已選取` | `OrderFilterFlowTest.apply_選信用卡_那一列顯示信用卡而且清單八筆` |  |

### `OrderCategoryPickerLargeUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testDoneTapped_捲到末格並選開團中類別_觸發鈕顯示兩項` | `OrderFilterFlowTest.apply_展開已收單並選到最後一格_入口顯示兩項而且清單兩筆` | Android 沒有獨立的類別選擇器 (decisions E8)，同一個流程在篩選面板內完成 |

### `OrderCategoryPickerUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testDoneTapped_同列點兩格並完成_觸發鈕顯示兩項` | `OrderFilterFlowTest.apply_選3C與美妝_入口顯示兩項而且清單六筆` | Android 沒有獨立的類別選擇器 (decisions E8)，同一個流程在篩選面板內完成 |
| `testCategoryPickerBlocksSwipeDismiss_有未套用變更_不關閉` | `OrderFilterFlowTest.dismiss_有還沒套用的變更_不關閉也不詢問而且保留選取` | Android 沒有獨立的類別選擇器 (decisions E8)，在篩選面板內驗證 |
| `testTapDiscardKeepEditing_類別選擇器捨棄確認選繼續編輯_留在選擇器` | `OrderFilterFlowTest.cancel_有變更時選繼續編輯_留在篩選而且保留選取` | Android 沒有獨立的類別選擇器 (decisions E8)，在篩選面板內驗證 |
| `testTypePickerSearch_輸入文字_顯示相符並隱藏不符類別` | `OrderFilterFlowTest.search_輸入文字_只顯示相符的類別` | Android 沒有獨立的類別選擇器 (decisions E8)，在篩選面板內驗證 |
| `testSearchClearTapped_清除搜尋_恢復被篩掉的類別並清空搜尋欄` | `OrderFilterFlowTest.clearSearch_有輸入_恢復全部類別並清空欄位` | Android 沒有獨立的類別選擇器 (decisions E8)，在篩選面板內驗證 |
| `testDismissSearchKeyboard_選擇器搜尋欄輸入後按return_收起鍵盤並保留文字` | `BLSearchFieldTest.imeAction_按搜尋鍵_收起鍵盤並保留文字` | 在共用元件 BLSearchField 驗證，篩選面板的類別搜尋使用同一個元件，但沒有在面板的視窗裡再測一次 |

### `OrderFilterSheetLargeUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testFilterApplyTapped_展開已收單捲到末格_觸發鈕兩項且結果兩筆` | `OrderFilterFlowTest.apply_展開已收單並選到最後一格_入口顯示兩項而且清單兩筆` |  |

### `OrderFilterSheetUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testFilterPendingCategoryToggled_同列點兩格_兩格都被選取且其他格不變` | `OrderFilterFlowTest.toggleCategory_點兩格再取消一格_只影響點選的那一格` |  |
| `testFilterPendingCategoryToggled_再點其中一格取消_只保留另一格` | `OrderFilterFlowTest.toggleCategory_點兩格再取消一格_只影響點選的那一格` |  |
| `testFilterApplyTapped_本月信用卡與兩類別_觸發鈕顯示兩項且結果為四筆` | `OrderFilterFlowTest.apply_本月信用卡與兩個類別_入口顯示兩項而且清單四筆` |  |
| `testFilterClearTapped_清除後套用_回到全部` | `OrderFilterFlowTest.clear_清除後套用_回到全部而且清單十筆` |  |
| `testFilterSheetTapped_值皆為預設_清除鈕停用` | `OrderFilterFlowTest.open_沒有篩選_清除鈕停用` |  |
| `testFilterSheetBlocksSwipeDismiss_有未套用變更_不關閉且保留選取` | `OrderFilterFlowTest.dismiss_有還沒套用的變更_不關閉也不詢問而且保留選取` |  |
| `testDismissFilterSheetBySwipe_無變更_可關閉` | `OrderFilterFlowTest.dismiss_沒有變更或改回原狀_直接關閉` |  |
| `testDismissFilterSheetBySwipe_選後再切回原狀_可關閉` | `OrderFilterFlowTest.dismiss_沒有變更或改回原狀_直接關閉` |  |
| `testTapDiscardKeepEditing_篩選捨棄確認選繼續編輯_留在篩選畫面` | `OrderFilterFlowTest.cancel_有變更時選繼續編輯_留在篩選而且保留選取` |  |
| `testTypeFilterSearch_輸入文字_顯示相符並隱藏不符類別` | `OrderFilterFlowTest.search_輸入文字_只顯示相符的類別` |  |
| `testFilterSearchClearTapped_清除搜尋_恢復被篩掉的類別並清空搜尋欄` | `OrderFilterFlowTest.clearSearch_有輸入_恢復全部類別並清空欄位` |  |
| `testDismissSearchKeyboard_篩選搜尋欄輸入後按return_收起鍵盤並保留文字` | `BLSearchFieldTest.imeAction_按搜尋鍵_收起鍵盤並保留文字` | 在共用元件 BLSearchField 驗證，篩選面板的類別搜尋使用同一個元件，但沒有在面板的視窗裡再測一次 |

### `OrdersRegularAccessibilitySizeUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testTask_直向最大輔助字級_篩選區在清單捲動範圍內且不重疊` | `OrderListFlowTest.layout_字級兩倍_直向與橫向的篩選都不重疊` | Android 清單上方只有搜尋、狀態與篩選入口，日期、付款方式、類別與清除都在篩選面板內 |
| `testRotateToLandscape_最大輔助字級_篩選區在清單捲動範圍內且不重疊` | `OrderListFlowTest.layout_字級兩倍_直向與橫向的篩選都不重疊` | 同一個測試接著轉成橫向再驗證一次 |
| `testTask_標準字級_篩選區固定在清單捲動範圍上方` | 不適用 | 固定在清單上方的展開式篩選區只屬於 iPad 的 regular 版面 (adaptive-layout 規格)；Android 第一版不做雙欄，搜尋、狀態與篩選入口在任何字級都是清單的第一項，跟著清單捲動 |
| `testTapRegularHeaderGap_最大輔助字級點標頭空白處_篩選條件不變` | 不適用 | 驗證 iPad 展開式篩選標頭裡清除鈕旁的空白不會觸發操作；Android 第一版不做雙欄 (design 的 Non-Goals)，清單上沒有這個標頭，也沒有直接列出的付款方式與清除鈕 |
| `testClearFiltersTapped_最大輔助字級點標頭空白處後_清除鈕仍可清除` | `OrderFilterFlowTest.clear_字級兩倍_可以點清除而且回到全部` | 對應大字級仍可清除的部分；先點標頭空白處的步驟只屬於 iPad 的篩選標頭 |
| `testDatePeriodSelected_最大輔助字級_選取欄外日期膠囊` | `OrderFilterFlowTest.selectDate_字級兩倍_最後面的日期可以選取` | Android 的日期區間是篩選面板裡的選單，以最後一個選項驗證 |

### `OrdersRegularClearFiltersUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testClearFiltersTapped_有篩選條件_三項回到預設且狀態維持` | `OrderFilterFlowTest.clear_有狀態與三種篩選_三種回到預設而且狀態不變` |  |
| `testIsRegularClearFiltersEnabled_無篩選條件_按鈕停用` | `OrderListFlowTest.launch_沒有篩選_狀態選取全部`<br>`OrderFilterFlowTest.open_沒有篩選_清除鈕停用` | Android 的清除鈕在篩選面板裡 |

### `OrdersRegularColumnWidthUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testOrderRow_橫向訂單列與詳情摘要_可互動且不重疊` | 不適用 | 驗證清單與詳情並排時互不重疊；Android 第一版不做雙欄 (design 的 Non-Goals)，兩者不會同時顯示 |
| `testStatusFilterSelected_狀態膠囊可點_保留符合條件的path` | 不適用 | 要在詳情開著時操作清單的狀態膠囊，只有並排版面做得到，Android 第一版不做雙欄 (design 的 Non-Goals)；仍符合條件時保留詳情的規則由 AppCoordinatorTest 案例表第 30 列驗證 |

### `OrdersRegularColumnScopeUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testDetailSelectionChanged_直向_清單控制項只在清單欄內` | 不適用 | 驗證 iPad 直向並排時清單控制項的欄位範圍；Android 第一版不做雙欄 (design 的 Non-Goals)，沒有清單欄與詳情欄的界線 |
| `testRotateToLandscape_已選取訂單_清單控制項只在清單欄內` | 不適用 | 驗證 iPad 橫向並排時清單控制項的欄位範圍；Android 第一版不做雙欄 (design 的 Non-Goals)，橫向也是單欄 |
| `testDetailSelectionChanged_直向_可見欄位依序並排且不重疊` | 不適用 | 驗證 iPad 清單欄與詳情欄的排列；Android 第一版不做雙欄 (design 的 Non-Goals) |
| `testRotateToLandscape_已選取訂單_三欄依序並排且不重疊` | 不適用 | 驗證 iPad 側邊欄、清單與詳情三欄的排列；Android 第一版不做雙欄 (design 的 Non-Goals)，導覽只有底部的分頁列，沒有側邊欄 |
| `testDetailSelectionChanged_選取訂單_詳情導覽列承載客戶與選單` | `OrderDetailFlowTest.open_訂單詳情_標題是客戶而且有狀態與更多選單` | iOS 另外斷言的欄位位置與清單列選取狀態只屬於並排版面 |
| `testSelectionModeToggled_進入多選_清單控制項與詳情導覽列各自獨立` | `OrderSelectionFlowTest.enter_進入多選_顯示全選批次狀態與完成` | 對應進入多選後出現全選、批次狀態與完成的部分；兩欄各自的歸屬只屬於並排版面，Android 多選時沒有開著詳情 |
| `testOrderSelectionToggled_直向多選勾選一筆_清單欄頂部顯示已選筆數` | `OrderSelectionFlowTest.select_選取一筆_批次操作與已選筆數都看得到` | Android 的已選筆數顯示在標題列 |
| `testRotateToLandscape_多選勾選一筆_清單欄頂部顯示已選筆數` | `OrderSelectionFlowTest.rotate_已經選取一筆_選取與筆數保留` |  |
| `testSearchTextChanged_搜尋無符合訂單_詳情只顯示空狀態` | 不適用 | 驗證並排時詳情欄的無選取空狀態；Android 第一版不做雙欄 (design 的 Non-Goals)，沒有詳情時只顯示清單，也沒有這個空狀態 |
| `testOrderSelectionToggled_多選勾選另一筆_詳情仍是原訂單` | 不適用 | 驗證 iPad 並排時多選不改變詳情；Android 第一版不做雙欄 (design 的 Non-Goals)，多選時沒有開著詳情 |

### `RootNavigationRegularColumnsUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testRevealSidebarIfCollapsed_直向叫出收起的側邊欄_覆蓋清單且不推移清單欄` | 不適用 | 側邊欄是 iPad 根導覽的功能；Android 只有底部的分頁列 (design 的「Coordinator、導覽與啟動階段」) |
| `testTabSelected_切到總覽_訂單欄位消失且總覽佔滿` | 不適用 | 驗證 iPad 切換分頁後沒有殘留訂單的欄位與詳情空狀態；Android 第一版不做雙欄 (design 的 Non-Goals)，每個分頁一次只顯示一個畫面 |
| `testTabSelected_切回訂單_清單控制項歸屬正確且詳情保留` | `AppCoordinatorTest.navigate_案例表的每一個案例_結果相同`<br>`AppNavigationFlowTest.selectTab_走過每個分頁再回來_保留開著的工具`<br>`StoreLifecycleTest.selectTab_切換後再回來_保留返回堆疊與Store` | 案例表第 2 列驗證訂單詳情在走過其他分頁後保留，裝置測試以設定與測試畫面驗證實際的顯示；清單控制項的欄位歸屬只屬於並排版面 |

### `OrdersRegularSearchBarUITests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testSearchAndDismissKeyboard_直向收鍵盤_標題保留且位置不變` | 不適用 | 驗證 iPad 並排時系統搜尋列結束後，清單標題與詳情導覽列不移位；Android 第一版不做雙欄 (design 的 Non-Goals)，搜尋欄是清單裡的一般輸入欄，不會改變標題列 |
| `testClearSearchText_直向搜尋後清除文字_標題保留且位置不變` | 不適用 | 驗證 iPad 並排時清除系統搜尋列後的導覽列位置，Android 第一版不做雙欄也不用系統搜尋列 (design 的 Non-Goals 與 UI 測試盤點)；清除文字本身由 OrderListFlowTest.search_按搜尋鍵再清除_保留結果而且清除後依其他篩選 驗證 |
| `testSearchAndDismissKeyboard_橫向收鍵盤_標題保留且位置不變` | 不適用 | 驗證 iPad 橫向並排時系統搜尋列結束後，清單標題與詳情導覽列不移位；Android 第一版不做雙欄 (design 的 Non-Goals)，搜尋欄不會改變標題列 |
| `testClearSearchText_橫向搜尋後清除文字_標題保留且位置不變` | 不適用 | 驗證 iPad 橫向並排時清除系統搜尋列後的導覽列位置；Android 第一版不做雙欄也不用系統搜尋列 (design 的 Non-Goals 與 UI 測試盤點) |

## 效能量測

### `LaunchPerformanceTests`

| iOS 測試 | Android 測試 | 說明 |
| --- | --- | --- |
| `testLaunch_冷啟動_量測啟動時間` | 不適用 | 效能量測，不是行為的驗證；Android 的冷啟動時間另外量測並寫進 `decisions.md` |
