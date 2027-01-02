---
paths:
  - "apps/ios/BuyLedger/App/*.swift"
  - "apps/ios/BuyLedger/Features/**/Presentation/**"
  - "apps/ios/BuyLedger/Features/App/Domain/AppScenePhase.swift"
  - "apps/ios/BuyLedger/Shared/DesignSystem/Components/**"
  - "apps/ios/BuyLedger/Shared/SharedStore/**"
---

# iOS 導覽、呈現與輸入

## 根導覽與啟動

- **根導覽是 `RootNavigationLayout` 的原生 `TabView` + `.tabViewStyle(.sidebarAdaptable)`**：iPad 初始為頂部分頁列，叫出後為側邊欄，品牌 header 只在側邊欄 (`tabViewSidebarHeader`)。
    - 主內容能不能出現由 `LaunchPhaseView` 依啟動階段決定，鎖定畫面、同意頁與語系由 `RootView` 套用，兩者都不決定版面。
    - 還沒選擇要不要收集紀錄時，`RootView` 以 `TelemetryConsentView` 取代主內容，順序在鎖定畫面之後：鎖定時不可看到 App 的其他畫面。
    - 啟動階段 (`AppSessionViewState.Phase`) 依序是 `.checking` (判斷中，只顯示背景)、`.preparing` (正在更新資料)、`.blocked` (由使用者選擇) 與 `.ready`；還沒切換而 SwiftData 打不開時停在 `.legacyStoreUnavailable`，由使用者復原它的檔案。在 `.ready` 之前完成的工作只有三種：開啟或移開共用資料庫、切換到共用資料庫 (包含需要的匯入與比對)，以及執行使用者選的動作。它們都不能和畫面的讀寫同時進行。
    - 清理暫時檔案、過期的冷備份與沒有訂單使用的照片，在主內容出現後於背景執行，不加進啟動階段，否則使用者每次啟動都要等到它們結束。遷移的規則見 `ios-data-migration.md`。
    - 常駐分頁的共用 Store 在 `.ready` 之後才由 `AppCoordinator.dataAvailabilityChanged()` 建立，不能使用時全部關閉：在那之前建立會讀到還沒準備好的資料庫。新增常駐的 Store 要加進這個方法。
- **啟動的組裝步驟都在 `AppLaunchConfigurator`，由 `BuyLedgerApp.init` 依序呼叫，順序不可調換**：`init(environment:)` → `prepareUITestEnvironmentIfNeeded()` → `discardRecordsWithoutConsent(telemetryConsent:)` → `startSharedContainer(bindings:)` → `prepareLegacyStore()` → `prepareLaunchLedger(legacyStore:currencyMetadata:configurationSignal:)` → `makeCoordinatorDependencies(legacyStore:ledger:notifyForeground:)`。共用容器建立時就會讀取偏好，UI 測試清除舊資料與寫入設定要早於它，也要早於依保存的選擇刪除使用紀錄 (要盡早執行的理由見 `ios-firebase-privacy.md`)；之後每一步都用到前一步的結果。`prepareLegacyStore` 只備妥開啟的方式，不在這裡開啟 SwiftData。
    - Firebase 與遙測的初始化在 `AppLaunchConfigurator.configure(telemetryConsent:signal:)`，由 `AppDelegate` 在 `didFinishLaunching` 執行；新增 SDK 的啟動設定加在這裡。資料遷移等它送出 `LaunchConfigurationSignal` 才開始準備，遷移的摘要才送得到 Crashlytics；提早返回的路徑也要送出訊號，否則主內容不會出現。
    - 單元測試 host 不執行這些步驟，測試以 `makeSharedEnvironment` 建立自己的環境。
- **每次啟動只做一次的工作 (主內容出現後的清理) 放在 `AppSession`**，不放在視窗或畫面：iPad 可以同時開兩個視窗，根畫面也會重建，放在那裡會重複執行。幣別清單的更新由共用的 `AppSessionStore` 要求，iOS 不另外觸發。
- **接共用 Store 的畫面，`.task` 掛在 body 根為單一、非條件容器的 view 上，只送出 `ScreenAppeared` 意圖；Store 沒有這個意圖時不掛**：
    - 不掛在 `Group`、`switch`、`if` 等條件內容上 (body 本身是條件內容的自訂 View 也算)：官方註明 `Group` 的修飾器套用到各成員，載入中與失敗互換時 `.task` 重跑並再次要求讀取；沒有 `Group` 的條件內容官方沒有保證行為，一律比照處理。總覽與分析掛在 `NavigationStack` 這一層，開團清單掛在包住條件內容的單一容器上。
    - 必須比畫面活得久的工作放在共用 Store 的副作用或 `AppSession`，不放在 `.task`：view 消失或身分改變時 SwiftUI 會取消它。
    - 只該在畫面存在時執行的工作 (例如訂閱資料遷移狀態、讀出要顯示的照片) 可以直接在 `.task` 內等待，畫面消失時一起取消；`await` 之後先檢查 `Task.isCancelled` 再改畫面狀態。同樣不掛在條件內容上。
- **共用 Store 只在畫面顯示時訂閱狀態與輸出** (`SharedStoreContainerView`)：離開畫面後仍要更新的值要另外訂閱，例如訂單分頁徽章的筆數來自總覽的 Store，由 `RootNavigationLayout` 呼叫 `DashboardCoordinator.observe()`。
- **從其他分頁開啟新訂單時，由 `AppCoordinator.navigate(to:)` 在同一次更新內先切到 `.orders` 再呈現表單**：`OrdersView` 不在畫面階層時 sheet 不會掛上。
- **訂單的 sheet 都掛在 `OrdersView` 的分欄層，iPhone／iPad 共用，不移到平台分流後的子 view**：編輯、合併與 AI 摘要綁定 `OrdersCoordinator.sheet`，清單的篩選面板與類別選擇器由清單 Store 的狀態決定 (`orderListSheets`)。掛在並排或單欄的分支內時，版面切換會讓開啟中的 sheet 關閉。
    - sheet 的綁定寫成明確標註型別的 private computed property：直接寫在 `body` 的修飾鏈上，編譯器會因型別推斷逾時而無法建置。
- **不用 `.toolbar` 的 `.bottomBar`** (`BottomBarPlacementScanTests` 守門，理由見其 doc comment)：批次與選取操作放 `.primaryAction` 等頂部 placement；compact 的筆數由 `navigationTitle` 承載，regular 清單欄由欄內頂部承載 (見下方 inline 標題條目)。
- **訂單多選工具列與可勾選列只有一份定義** (`Features/Orders/Presentation/` 下 `Root/Views/` 的 `OrdersToolbarContent` 與 `OrderList/Views/` 的 `OrderSelectableRow`)，compact 與 regular 共用，不各自維護等價實作。
- **訂單詳情畫面只有一份定義** (`OrderDetailView`)：iPad 詳情欄與 iPhone 推入詳情都由 `OrdersCoordinator.destination(for:)` 產生，內容排版不分版面，不為寬版另做分支。
    - 客戶名稱 inline 標題與工具列 (`OrderDetailToolbarContent`) 由 `OrderDetailView` 在有訂單時自己宣告，呼叫端不另外包裝：兩處各自包裝時可能只改到一處，現有測試不能保證兩處始終一致。`OrdersDetailColumn` 只負責沒有選取時的空狀態。
    - `OrderDetailMenu` 不分版面外觀；標題用系統導覽列，不自繪標題列。
- **`NavigationSplitView` 的欄位規則**：訂單 (`OrdersView`)、開團 (`CampaignView`)、更多 (`MoreView`) 各自持有清單欄與詳情欄的 split；以下規則適用於所有 split view 欄位。
    - **清單欄每個可選項目都是 `List(selection:)` 的直接列** (`NavigationLink(value:)`)，selection 的 getter 由 Coordinator 的 `path` 投影、setter 呼叫 Coordinator (如 `selectOrder(_:)`)：多個連結包在同一列的卡片裡時選取不生效，直向覆蓋的側邊欄點選後也不會收起。
    - 不綁 `columnVisibility`、不指定 split view style：側邊欄是否並排由系統決定 (窄的 iPad 直向會收起，由「顯示側邊欄」鈕或左緣滑動叫出，叫出後覆蓋在清單上)；`.balanced` 改變不了三欄直向的覆蓋。
    - **欄寬在宣告欄位的地方設定** (欄位閉包或欄位根 view)：掛在 `.searchable` 內層的 `navigationSplitViewColumnWidth` 不生效。直向的 content 欄有系統上限，動態要求超過上限時系統會收起清單欄，所以不以量到的欄寬回寫欄寬。
    - **含 `.searchable` 的並排清單欄用 inline 標題**：大標題在搜尋結束 (收鍵盤或清除文字) 後會留白不顯示標題並把搜尋欄下推。收合時的窄版清單維持大標題：開啟時由系統收合，關閉搜尋後會展開，所以只有搜尋前大標題已經展開時，搜尋欄才會回到原位；比較前後位置的 UI 測試先呼叫 `OrdersScreen.expandLargeTitle()` (`OrdersUITests` 的 `testTapSearchEndButton_…` 系列守門)。regular 訂單清單欄的標題固定為「訂單」，多選筆數一律放欄內頂部 (`OrdersRegularListColumn.selectionSummary`)：直向窄欄放不下 inline 標題與多選工具列，兩處都顯示又會重複。
- **每個目的地只有一條抵達路徑**：清單選取與深連結都改 Coordinator 的同一個 `path`，不另存第二份目前項目；`path` 最多一個元素，同一個目的地重開時保留元素 (子狀態與識別值)，不同的目的地直接取代。
    - 還沒有清單的 Store 時不建立詳情與 sheet：這時共用資料庫還不能使用。
    - 「更多」的工具由 `MoreCoordinator.destination(for:)` 各包一個 `NavigationStack`，`MoreView` 以 `.id(route.id)` 讓換工具時重建、重選同一工具時保留；工具 View 本身不自帶 stack。
    - 設定頁的堆疊綁定路徑：資料遷移狀態頁由 `MoreCoordinator.isMigrationStatusPresented` 決定是否推入，設定頁 Store 的輸出經 `AppCoordinator.navigate(to:)` 推入，返回時清除。
        - 訂閱設定頁 Store 的 `SharedStoreContainerView` 放在這個堆疊外層：放在根頁裡面時，推入子頁會停止訂閱，設定頁就收不到之後的輸出。
    - **切分頁不清空任何分頁的堆疊**：`AppCoordinator.select(_:)` 更新 `selectedTab`，並告知離開與顯示的分頁，不動任何堆疊；切換分頁一律經過它，切回後回到原目的地；從「更多」堆疊前往其他分頁時也不先清空。離開訂單分頁時只放棄還沒呈現的 sheet；離開訂單與開團分頁時都不再等 sheet 的關閉動畫，離開之後不會回報結束，繼續等會讓其他分頁的通知一直不出現。
- **筆數隨帳本成長的清單，從讀 Coordinator 的 View 到清單本身，每一層都不以 `Binding` 當欄位**：改傳 `ListSelection` (`coordinator.listSelection`)，在 `List(selection:)` 才組成綁定 (參考 `OrdersView` 到 `OrdersCompactListView`／`OrdersRegularListColumn`，以及 `CampaignView` 到 `CampaignSectionList`)。有這種欄位時，以閉包或 `@Bindable` 建立都一樣，每按一鍵搜尋文字會重算整份清單好幾次；`ResidentTabsPerformanceTests` 量得到，但它不在 CI 執行。
    - **綁定讀取時一律回傳目前的詳情，不可回傳建立 View 時傳入的值**：清單寫入選取之後會立刻讀回，讀到舊的值就取消選取，點了一列而詳情沒有打開。
- **要關閉畫面的輸出帶著來源 Store 的識別值，Coordinator 比對後才關閉** (如 `OrdersCoordinator.Event`)：移除元素時補送的輸出可能比下一個元素晚到，不比對會關掉後來開啟的那一個。
- **訂單詳情被清單篩選排除時的收合**：
    - 使用者改變篩選條件時延後一個動作才檢查並收合 (`scheduleCollapse()`)：`.searchable` 的文字綁定可能在畫面更新途中送出意圖，要讓清單先完成這次更新。
    - 客戶名稱與類別的深連結套用篩選後立刻檢查；不符合時清空詳情，不改選其他訂單。清單還沒依最新的訂單整理好時 (`isFilterResultPending`) 不檢查，等整理好送出 `filtersChanged` 再檢查。
    - 回到前景與系統時間變更時，只清除因這次刷新才被日期篩選排除的詳情 (清單 Store 以 `ordersExcludedByDatePeriod` 列出)：刷新前已被排除的詳情 (改狀態到篩選外) 刻意保留，一律檢查會在每次回到前景時關掉它。
    - 載入完成只移除已不存在訂單的詳情，不自動開啟首筆；存檔與合併完成也不自動開啟詳情，合併讓目前詳情的訂單消失時清除該詳情。
- **根導覽的選取狀態只有 `AppCoordinator.selectedTab`**：原生 `TabView` 直接綁定它，不另設選取狀態。

## App 鎖定

- **背景上鎖的觸發訊號是 `\.scenePhase` 的 `.background`／`.active`**：採場景生命週期的 App 不會呼叫 `AppDelegate` 的 `applicationWillResignActive`／`applicationDidBecomeActive` (且已 deprecated)，掛在那裡完全不生效。
    - `BuyLedgerApp.body` 以 `onChange(of: scenePhase, initial: true)` 把所有視窗合起來的場景階段交給 `AppSession`；上鎖與解鎖一律由共用 Store 決定，App 入口不做判斷。`RootView` 讀到的是單一視窗的階段，只用來判斷哪個視窗正在使用，不可用來上鎖：兩個視窗並排時，關掉其中一個不該鎖定另一個。
    - **冷啟動解鎖靠 `initial: true`，這一行沒有 UI 測試守門**：拿掉後現有 `AppLockUITests` 的冷啟動測試仍會通過 (啟動時 scenePhase 的後續變更也會觸發)，改動時要另外確認。
    - 背景上鎖不保證多工切換器縮圖不含內容；需要這項保證時要另以獨立 `UIWindow` 遮蔽層處理。
- **啟用帳本保護前先通過一次驗證**：設定頁的共用 Store 收到 `AppLockToggled` 先要求平台驗證，成功才啟用並寫入，失敗、取消或裝置沒有設定密碼時開關維持關閉並顯示對話框；未驗證就開啟可能讓使用者無法進入 App，只能重裝並失去資料。
    - 設定頁 Toggle 用 `host.binding` (讀已生效的值，寫入時只送出意圖)，不在畫面另存開關的值，驗證失敗時開關才會自動彈回。
    - 啟用驗證與失敗說明留在設定頁，不放進 `AppSession`，因為 alert 要掛在推入的設定頁之上。
- **阻擋畫面在鎖定時照常顯示，會改變資料的動作先解鎖才執行；只有寫出舊資料日期的復原畫面由鎖定畫面蓋住** (`LaunchReadiness.NeedsResolution` 的 `hidesContentWhileLocked`)：資料不能使用時使用者至少要知道原因，但日期屬於帳本的內容。
- **鎖定與解鎖只切換顯示內容，不關閉 Store，也不發起、取消或重試資料讀取**：鎖定畫面與主內容在 `RootView` 的同一個 `ZStack` 內切換，解鎖後回到原本的畫面。
    - 回到前景時，帳本查詢失敗的重讀由 `AppSessionStore` 統一要求，各畫面的 Store 只處理自己的網路請求，兩者都不加在鎖定的流程：開鎖與不開鎖的使用者維持同一套恢復行為。

## 呈現

- **畫面不持有 presentation 狀態**：sheet／picker 開關、編輯草稿與提示放共用 Store 的狀態，以 `host.binding` 綁定，導覽路徑與 sheet 放 Coordinator，不留 `@State`；焦點放在宿主 (見「焦點與鍵盤」)。
    - 例外只限系統的呈現過程或畫面才知道的事：`LookupPresentationHost` 的 sheet 是否還在畫面上 (只決定通知何時呈現)，`OrderEditView` 的照片檢視器 (`localRoute`) 與關閉或返回動畫期間要維持的內容 (`phaseBeforeClosing`、`lastAddOption`)，`OrderEditPhotosSection` 的系統照片選擇器選取 (`pickedItems`)，以及 `AIKeyEditorSheet` 輸入中的金鑰 (金鑰不可放進共用 Store 的狀態，儲存時才以 `SecretText` 送一次)。
- **不綁 Store 的可重用 sheet 元件** (`PaymentMethodEditorSheet`、`LookupNameEditorSheet`) 只以 `Binding` 與 closure 和呼叫端溝通，草稿、焦點真值與捨棄確認由呼叫端持有，例外如下：
    - `OptionPickerSheet` 的本地 `@State` 只限搜尋與 DEBUG 的名稱輸入。
- **訂單表單的新增選項頁由共用 Store 的 `addOption` 狀態推入** (`OrderEditViewState.visiblePath`)：輸入內容在共用 Store，寫入失敗時留在頁內，成功時由共用 Store 連選擇器一起清掉。
    - 按返回時依離開的層數送出意圖 (`OrderEditViewState.leaveIntents(to:)`)；寫入中返回也由共用 Store 處理，失敗時顯示表單的通知。
    - 表單的失敗通知 (`orderEditFailureAlert`) 掛在 `NavigationStack` 外：寫入可能在選擇器開著時才失敗，掛在根畫面會被推入的畫面擋住。
- **`BLTextField`、`BLNumberField` 同屬不綁 Store 的元件**：文字或金額由呼叫端 `Binding` 持有，`BLNumberField` 只在內部持有字串草稿 (`@State`)，焦點由呼叫端的 `FocusState` 傳入。
    - 金額 `Binding` 的 getter 要以 `host.binding` 讀目前狀態，不可讀列建立時捕捉的副本：`BLNumberField` 寫入後立即讀回，讀到舊值會被 `BLNumberFieldDraft.synchronizeValue` 當成外部修改，重排輸入中的文字 (參考 `OrderEditBindings.number(for:)`)。
- **任一時刻只呈現一層 modal**：同一個分頁的 sheet 併進 Coordinator 的單一 `sheet`；確認框與通知留在共用 Store 的狀態，由呈現計畫決定這一刻顯示哪一個。
    - 前一張 sheet 還在畫面上時，後來的 sheet 先放進等待的要求，等 `.sheet(item:onDismiss:)` 回報關閉動畫結束才呈現 (`OrdersCoordinator.sheetDidDismiss()`)；確認框與通知同樣等 sheet 完全離開。
        - 切到其他分頁或鎖定時 sheet 不會回報關閉動畫結束：離開分頁時清掉關閉中的標記 (`tabDeselected()`)，畫面重新出現時也要清 (`screenAppeared()`)，否則之後的 sheet、確認框與通知都不會出現，其他分頁也等不到可以顯示寫入失敗通知的時候。
    - 時序判斷各只有一處：訂單是 `OrdersCoordinator` 與 `OrdersAlertPlan`，開團是 `CampaignAlertPlan`，主檔管理是 `LookupPresentationHost`；先後與等待的條件見各型別的 doc comment。短暫的成功提示由 Coordinator 依同一份計畫決定何時顯示 (參考 `CampaignsCoordinator.reminderFeedback`)，畫面以 `blToast(_:onShown:)` 呈現，不各自寫計時與朗讀。清單與詳情的畫面都不自己呈現，表單自身的捨棄確認保留在表單內。
    - 延後顯示的寫入失敗通知由根畫面的 `LateFailureNoticeModifier` 呈現，只在使用中的視窗、沒有其他呈現之後才出現。
        - 共用 Store 的 `ViewState.isPresentingModal` 只回報這個畫面自己的 sheet、alert 與確認框，推入的頁面與選單不算；sheet 由別的畫面呈現時回傳 `false`，由呈現它的 Coordinator 回報 (AI 摘要由 `OrdersCoordinator` 回報)。漏報時，寫入失敗通知會在其他呈現之中送出，被系統丟棄後不再顯示。
    - 往下滑關閉 sheet 時，綁定的 setter 請它的 Store 關閉 (`dismissSheet()`)，由輸出移除，不直接設為 `nil`：直接移除會漏掉 Store 關閉時要做的事，例如刪除不會存檔的照片。
    - sheet 關閉動畫中設入的 alert 會被 SwiftUI 丟棄，但狀態仍停在 alert；關閉一個 alert 的同時換成另一個時，共用同一個呈現狀態會讓後者不出現，所以確認框與每種來源的通知各用一個 `.alert` (參考 `OrdersAlertModifier`)。
    - 已在 sheet 內要開子畫面或選擇器時走 push，不疊第二層 sheet；訂單編輯以 `OrderEditRoute` + `navigationDestination(for:)` 驅動 (不用 `navigationDestination(item:)`，它會造成 test target 連結失敗)。
- **`NavigationStack` 外層的 `.alert` 在 iPad 的 `NavigationSplitView` 中無法顯示在推入的頁面之上 (`.sheet` 可以)**：容器統一呈現 alert 時，把 alert 掛在目前最上層的畫面，堆疊為空時掛根內容、有推入時掛最上層目的地，另一處傳空的計畫 (參考 `CampaignView` 的 `campaignAlerts` 與訂單的 `ordersAlerts(isDetail:)`)。
    - 同一個綁定同時掛兩處會破壞 iPhone：兩層各自呈現同一個 alert。
- **push 目的地不自帶 `NavigationStack`**：巢狀 stack 會弄壞推進與 pop 動畫；嵌入元件不自帶 stack、不設關閉鈕，標題掛在內容上，由宿主 Back 返回。
- **編輯類表單 (訂單、開團、主檔名稱、付款方式) 防未儲存變更遺失，取消與捨棄由共用 Store 處理**：
    - 有沒有未儲存的變更由共用 Store 的狀態推導，sheet 掛 `.interactiveDismissDisabled(…)` 擋下滑。
    - 取消鍵只送出意圖：有變更時 Store 進入捨棄確認 (「捨棄變更／繼續編輯」)；沒有變更或確認捨棄時，Store 清掉狀態裡的表單或送出關閉的輸出，由 Coordinator 移除 sheet。
    - 原因：sheet 在版面變化時 (如 iPhone Duo 摺展) 可能被系統關閉後重新呈現，View 本地狀態與 View 的 `dismiss` 在重新呈現後不可靠。
    - closure 未提供的預覽、快照與以 `NavigationLink` 推入的嵌入選擇器沒有 Store，才由 View 的 `dismiss` 關閉。
    - 訂單編輯的嵌入選擇器由導覽路徑返回 (`dismissesAfterSelection: false`)：Store 選取時就清空路徑，再呼叫 `dismiss` 會多返回一層，把表單關掉。
    - 確認用 `.alert`，不用 `.confirmationDialog`：取消鍵在 toolbar，iOS 26 起從 toolbar 觸發的 `.confirmationDialog` 會位置偏移。
- **主檔管理的表單與提示由 `MoreView` 分欄層的宿主 (`*ManagementPresentations`) 呈現，只隨目前主檔工具存在**，管理畫面本體不掛呈現修飾子。
    - 理由：詳情欄內的呈現在分欄收合或展開時會被系統重新呈現，確認框與表單狀態會失效；分欄層的宿主不受影響。
    - 共用的列表、提示與呈現時序判斷 (`LookupPresentationHost`) 放 `Features/Lookups/Presentation/Components/`，新的管理畫面直接使用，不在畫面內另寫時序判斷。
    - 費用項目改名撞名的合併確認與付款方式的更正確認由表單的 sheet 自己呈現 (`FeeItemEditFormSheet`、`PaymentMethodManagementFormSheet`)，不經 `LookupPresentationHost`：確認時表單還開著，取消後要保留輸入。
- **開團訂購提醒用 Form 內 inline `DatePicker`**：`Toggle` 加條件顯示的 `DatePicker(displayedComponents: [.date, .hourAndMinute])`，時間戳隨表單草稿一起儲存；不另做 sheet、push 或自製對話框。
- **alert 不裝表單**：有輸入框或開關的流程用 sheet 內表單；alert 的 actions 只支援 `Button`／`TextField`，放 `Toggle` 會被靜默丟棄。
- **不用 `navigationBarBackButtonHidden(true)` 自繪返回鍵** (會停用邊緣滑動返回)，也不用 `.toolbarRole(.editor)` (inline 標題會變成 leading 對齊)。
- **不可逆的狀態轉換 (如結團) 比照刪除**：先以 alert 確認、文案點明後果與不可復原，確認後才寫入。
- **寫入先落盤、成功才改畫面狀態，不做樂觀更新加回滾**：寫入只由共用 Store 執行，畫面與 Coordinator 不先顯示還沒寫入的結果。
    - 一次性操作失敗與持續性載入失敗不共用欄位 (如 `OrderListViewState` 的 `notice` 與 `loadState`)：共用時，錯誤訊息會在後續操作成功後仍殘留。

## 焦點與鍵盤

- **每個有輸入的畫面至少提供兩條收鍵盤路徑**：一般鍵盤的 return 鍵、數字鍵盤工具列 (`ToolbarItemGroup(placement: .keyboard)`)、`.scrollDismissesKeyboard(.interactively)`。
    - 不掛 window 級手勢加排除清單：黑名單追不上系統 view 型別，會誤觸貼上、選取等系統 action。
    - 「點背景收鍵盤」不可行，不要嘗試：`Form`／`List`／`ScrollView` 會吃掉空白處的觸控 (`Form` 加 `.scrollContentBackground(.hidden)` 亦然)。
    - `.scrollDismissesKeyboard(.interactively)` 對真實使用者有效，即使沒有 UI 測試能守它也要保留。
    - 收鍵盤時把焦點設為 `nil`／`false`，不呼叫 UIKit 的 `endEditing`：焦點真值在共用 Store 的宿主 (見下條)，經它收鍵盤才能由單元測試涵蓋；`.searchable` 畫面由系統提供 Cancel 鈕與捲動收合。
- **焦點由 `SharedStoreHost.focusedField` 持有**，view 的 `@FocusState` 只當鏡像，以 `.sharedFocus($focusedField, host: host)` 連結，讓自動聚焦與清除焦點能由單元測試涵蓋。
    - 焦點屬於推入頁面的欄位時，下層畫面的鏡像以 `excluding:` 排除它。
    - 自動聚焦、聚焦的輸入欄消失或開啟選擇器時收起鍵盤，都寫在 `ViewState.resolvedFocus(from:current:)`，不寫在畫面的 `onChange` 或 `.task`：表單推入選擇器再返回時 `.task` 會重跑，再次聚焦會升起鍵盤，蓋住表單下方的列。
    - Design System 元件的焦點由呼叫端以 `FocusState` 傳入，元件不另建焦點狀態 (`BLTextField`、`BLNumberField`)；`PaymentMethodEditorSheet` 持有自己的 `@FocusState` 鏡像並手寫雙向同步 (還原邏輯見其 `body` 的註解)，`onChange` 以相等判斷避免回寫迴圈。
    - 焦點 enum case 依畫面視覺順序宣告 (參考 `OrderEditViewState.FocusedField`)。
- **多個輸入欄不共用同一個 Bool 焦點**：共用時換欄不會產生 `false` 到 `true` 的轉換，輸入欄判斷不出自己取得焦點，`BLNumberField` 不會清空，輸入會插進原值。每欄以列舉的一個值表示 (參考 `QuoteViewState.FocusedField`)。
- **跨欄位限制以檢核訊息提示並停用儲存，不在輸入時改寫另一欄**：數字欄逐字寫回，夾限會在輸入中途把另一欄改成中途值 (參考 `OrderEditFlags.isCardlessDeductionExceeded` 與收款區段底部的紅字)。
- **輸入會改變清單內容的 `TextField` 不放 `List` 的 section header**：內容變動時 header 會重建，輸入一個字就失焦、鍵盤收起；改放獨立 section 的普通列並給固定 `.id` (參考 `OrderCategorySearchRow` 的類別搜尋)。
    - insetGrouped 會以儲存格圓角遮罩列的內容與背景，沒有公開 API 可關閉；列內灰底改用 `Capsule`，與儲存格輪廓一致。
- **數字鍵盤工具列只放一個「完成」**，不加上一欄／下一欄箭頭。
    - 只在焦點位於數字欄時顯示 (參考 `OrderEditViewState.FocusedField.isNumeric`)，整個畫面只有數字欄時才可無條件顯示；完成鍵把 `host.focusedField` 設為 `nil`。
