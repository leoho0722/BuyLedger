---
paths:
  - "apps/ios/BuyLedger/App/*.swift"
  - "apps/ios/BuyLedger/Features/**/Presentation/**"
  - "apps/ios/BuyLedger/Features/App/Domain/AppScenePhase.swift"
  - "apps/ios/BuyLedger/Shared/DesignSystem/Components/**"
---

# iOS 導覽、呈現與輸入

## 根導覽與啟動

- **根導覽是 `RootNavigationLayout` 的原生 `TabView` + `.tabViewStyle(.sidebarAdaptable)`**：iPad 初始為頂部分頁列，叫出後為側邊欄，品牌 header 只在側邊欄 (`tabViewSidebarHeader`)。
    - `RootView` 只阻斷主要來源的持久層失敗、啟動關卡 (`store.launch.gate` 不是 `.ready`) 與鎖定畫面並套用語系，正式路徑的版面不由它決定。
    - 啟動關卡依序是 `.checking` (判斷中，只顯示背景)、`.preparing` (正在更新資料)、`.blocked` (由使用者選擇) 與 `.ready`；還沒切換而 SwiftData 打不開時停在 `.legacyStoreUnavailable`，由使用者復原它的檔案。在 `.ready` 之前完成的工作只有五種：開啟或移開共用資料庫、切換到共用資料庫 (包含需要的匯入與比對)、備份並寫回 SwiftData、執行使用者選的動作，以及兩邊可能不同時取得比對用的快照。它們都不能和畫面的讀寫同時進行。
    - 切換以外的比對與更新 SwiftData 在主內容出現後於背景執行，不加進關卡，否則使用者每次啟動都要等到它們結束。遷移的規則見 `ios-data-migration.md`。
- **啟動時的服務初始化集中在 `AppLaunchConfigurator.configure()`**，`AppDelegate` 只在 `didFinishLaunching` 呼叫它；新增啟動設定加在這裡。
    - 例外是 `BuyLedgerApp.init` 內的四步，順序固定：`startSharedContainer(configuration:)` → `preparePersistence()` (開啟 SwiftData 並注入 `buyLedgerDatabase`，UI 測試時改用測試準備的資料庫) → `prepareMigrationService(_:)` → 建立 store。後一步會取用前一步建立的共用容器或注入的依賴；取用沒有注入的 `buyLedgerDatabase` 會直接中止 App。單元測試 host 不執行這些步驟，測試以 `makeSharedEnvironment` 建立自己的環境。
- **啟動載入由 Root 先讀主檔目錄，讀完才送訂單載入**：訂單分頁的載入請求也由 Root 先經主檔目錄，不以子層畫面事件觸發。
    - 總覽、分析與客戶頁的內容由各自的共用 Store 查詢，不等 Root 載入。總覽與分析出現或重試時另送出輸出 `refreshRequested`，由 Root 重讀主檔目錄與訂單，先前讀取失敗的其他分頁才會一起恢復；客戶頁重試只重讀自己的查詢。
    - 清單出現或重試時先寫入 `dateContext`，再以 delegate 請容器載入 (訂單清單經 Root 先讀主檔目錄)。
    - 根層 `view(.task)` 衍生的工作必須可重送 (根畫面重建與 iPad 多視窗都會再次送出)：讀取由載入器去重，長效監聽以 cancel id 加 `cancelInFlight: true` 取代前一次。
- **畫面的 `.task` 掛在 body 根為單一、非條件容器的 view 上，只呼叫 `store.send(.view(.task))`，不等待 `finish()`**；接共用 Store 的畫面改送 `ScreenAppeared` 意圖，沒有這個意圖的畫面不掛：
    - 不掛在 `Group`、`switch`、`if` 等條件內容上 (body 本身是條件內容的自訂 View 也算)：官方註明 `Group` 的修飾器套用到各成員，載入中與失敗互換時 `.task` 重跑並送出新的載入請求；沒有 `Group` 的條件內容官方沒有保證行為，一律比照處理。總覽與分析掛在 `NavigationStack` 這一層，開團清單掛在包住條件內容的單一容器上。
    - 結果要給其他畫面用、或必須比畫面活得久的工作只送出不等待：view 消失或身分改變時 SwiftUI 取消 `.task`，等待中的 `finish()` 會連帶取消這次送出衍生的 effect，包括經 Root 串起的共用讀取 (`RootFeatureLoadCancellationTests` 固定此 TCA 行為)。
    - 以「只由回應清除的載入中旗標」去重的載入器 (例如 `OrdersLoadFeature`) 不可在會被取消的 `.task` 底下發起：回應一次被丟棄，旗標就停在載入中，之後的請求與重試全被擋下。State 在畫面消失後仍保留時 (根分頁、堆疊元素)，effect 的壽命不可短於去重旗標所在的 State。
    - 只該在畫面存在時執行的工作，才等待 `finish()` 或由 reducer 以 cancel id 管理；等待 `finish()` 的呼叫點在同一行或上一行寫 `// task-finish-exempt: <理由>`，由 `TaskFinishConventionScanTests` 掃描 `Features/` 守門；寫豁免理由前先確認 reducer 不以載入中旗標去重 (以 `hasLoaded` 這類成功後才設的旗標去重，或不去重，才可等待)。
    - 元素會發起非同步 effect 的堆疊，路徑只由宿主 Feature 的 reducer 改動；父層要改時送宿主的請求 action (如 `MoreFeature` 的 `settingsRequested`)，不直接呼叫宿主 State 的方法，元素移除時由 `forEach` 當下取消其 effect。理由：繞過宿主 reducer 改路徑時，`forEach` 要等下一個經過它的 action 才取消，期間的回應會送給已移除的元素。
        - 共用 Store 的元素 (`SharedStoreElementFeature`) 沒有自己的 effect，Store 的副作用不由 `forEach` 取消：元素移除後，由 `RootFeature.body` 最後的 `onChange(of: \.sharedStores)` 關閉 Store 才取消。
        - 訂單詳情的元素只同步送出 delegate，路徑仍由容器的 State 方法在同一次更新內改動 (見同檔訂單詳情的條目)；要在它加入 `.run` 前，先把該堆疊的路徑變更改成經宿主 reducer。
    - `RootView` 的根層 `.task` 掛在持久層正常分支內、包住鎖定切換的單一 `ZStack` 上，只送出不等待，不以 `task-finish-exempt` 豁免 (持久層正常分支在同一個 process 內出現後不會消失)：
        - 容器不可改成條件內容：鎖定切換若讓 `.task` 重跑，每次上鎖與解鎖都會重送啟動鏈並重讀失敗的讀取，違反「App 鎖定」的不發起讀取規則。
        - 不可等待 `finish()`：啟動讀取與時間監聽屬於 App 持有的 store，根畫面重建 (含 iPad 關閉其中一個視窗) 時不可隨之取消。
        - 不掛在 `body` 外層的 `Group`：持久層失敗時也會發起讀取。
- **跨頁觸發新訂單由 Root 在收到目的地 `.newOrder` 的同一次更新內切到 `.orders` 並呼叫容器的 `presentNewOrder(id:now:calendar:)`**：從其他分頁直接設 sheet state 時 `OrdersView` 不在畫面階層，sheet 不會掛上。
    - 訂單分頁新增、編輯、合併確認與總覽新增都經容器的 `makeEditOptions(now:calendar:)` 帶入主檔、開團、幣別與行事曆；Root 不自行建立 `OrderEditFeature.State`，表單不在 `.task` 讀取選項。
- **Orders 的編輯、合併與 AI 摘要 sheet 綁定呈現子 Feature (`OrdersPresentationFeature`) 的同一個 `destination`，掛在 `OrdersView` 外層**：以 `$store.scope(\.presentation.destination?.<case>, action: \.presentation.destination.<case>)` 呈現各 case，iPhone／iPad 共用，不移到平台分流後的子 view。
    - `OrdersView` 的 sheet 綁定 (含清單的篩選與類別選擇器) 寫成明確標註型別的 private computed property：直接寫在 `body` 的修飾鏈上，編譯器會因型別推斷逾時而無法建置。
- **不用 `.toolbar` 的 `.bottomBar`** (`BottomBarPlacementScanTests` 守門，理由見其 doc comment)：批次與選取操作放 `.primaryAction` 等頂部 placement；compact 的筆數由 `navigationTitle` 承載，regular 清單欄由欄內頂部承載 (見下方 inline 標題條目)。
- **訂單多選工具列與可勾選列只有一份定義** (`Features/Orders/Presentation/` 下 `Root/Views/` 的 `OrdersToolbarContent` 與 `OrderList/Views/` 的 `OrderSelectableRow`)，compact 與 regular 共用，不各自維護等價實作。
- **訂單詳情畫面只有一份定義** (`OrderDetailView`)：iPad 詳情欄與 iPhone 推入詳情都直接使用 `OrderDetailView(store:)`，內容排版不分版面，不為寬版另做分支。
    - 客戶名稱 inline 標題與工具列 (`OrderDetailToolbarContent`) 由 `OrderDetailView` 在有訂單時自己宣告，呼叫端不另外包裝：兩處各自包裝時可能只改到一處，現有測試不能保證兩處始終一致。`OrdersRegularDetailColumn` 只負責無選取或選取的訂單已不存在時的空狀態。
    - `OrderDetailMenu` 不分版面外觀；標題用系統導覽列，不自繪標題列。
- **`NavigationSplitView` 的欄位規則**：訂單 (`OrdersView`)、開團 (`CampaignView`)、更多 (`MoreView`) 各自持有清單欄與詳情欄的 split；以下規則適用於所有 split view 欄位。
    - **清單欄每個可選項目都是 `List(selection:)` 的直接列** (`NavigationLink(value:)`)，selection 的 getter 由功能的 `path` 投影、setter 送功能自己的 view action：多個連結包在同一列的卡片裡時選取不生效，直向覆蓋的側邊欄點選後也不會收起。
    - 不綁 `columnVisibility`、不指定 split view style：側邊欄是否並排由系統決定 (窄的 iPad 直向會收起，由「顯示側邊欄」鈕或左緣滑動叫出，叫出後覆蓋在清單上)；`.balanced` 改變不了三欄直向的覆蓋。
    - **欄寬在宣告欄位的地方設定** (欄位閉包或欄位根 view)：掛在 `.searchable` 內層的 `navigationSplitViewColumnWidth` 不生效。直向的 content 欄有系統上限，動態要求超過上限時系統會收起清單欄，所以不以量到的欄寬回寫欄寬。
    - **含 `.searchable` 的並排清單欄用 inline 標題**：大標題在搜尋結束 (收鍵盤或清除文字) 後會留白不顯示標題並把搜尋欄下推。收合時的窄版清單維持大標題：搜尋中由系統收起標題，關閉搜尋後回到原位 (`OrdersUITests` 的 `testTapSearchEndButton_…` 系列守門)。regular 訂單清單欄的標題固定為「訂單」，多選筆數一律放欄內頂部 (`OrdersRegularListColumn.selectionSummary`)：直向窄欄放不下 inline 標題與多選工具列，兩處都顯示又會重複。
- **每個目的地只有一條抵達路徑**：清單選取與深連結寫入同一條路徑 (「更多」為 `MoreFeature.State.path`)；同一工具不動 `path` (保留子狀態與元素識別值)，不同工具在同一次狀態更新內先清空再推入。
    - 工具的子階層由 `MoreView` 詳情欄的 `NavigationStack` 承載，以 `.id(pathID)` 讓換工具時重建、重選同一工具時保留；工具 View 本身不自帶 stack。
    - 設定頁的堆疊綁定路徑 (`MoreView.settingsNavigation(for:)`)：資料遷移狀態頁由 `MoreFeature.State.isMigrationStatusPresented` 決定是否推入，由設定頁 Store 的輸出開啟、返回時清除。
        - 訂閱共用 Store 的 `SharedStoreElementView` 放在這個堆疊外層：放在根頁裡面時，推入子頁會停止訂閱，設定頁就收不到之後的輸出。
    - **切分頁不清空「更多」堆疊**：`RootFeature` 的 `tabSelected` 只更新 `selectedTab`，「更多」的 `path` 原樣保留，切回後回到原目的地；從「更多」堆疊交出跨分頁意圖的子畫面也不先清空。
- **開團目前詳情只存在 `CampaignFeature.State.path`**：清單選取與深連結都轉成 `navigationRequested(.campaignDetail(campaignID:))`，由 `CampaignFeature` 建立詳情的共用 Store，再以 `showDetail` 取代堆疊；已經開啟同一個開團時不動，不自動選取。
    - 沒有清單的 Store 時不建立詳情與表單：這時共用資料庫還不能使用。
    - 詳情與表單的關閉要求帶元素的識別值 (`detailCloseRequested`、`formCloseRequested`)：移除元素時補送的輸出可能比下一個元素晚到，不比對識別值會關掉後來開啟的那一個。
- **訂單目前目的地只有詳情導覽子 Feature (`OrdersDetailNavigationFeature`) 的 `path`**：窄版與寬版清單的選取都由它投影，收合推入與並排詳情欄以 `scope` 使用同一個 `path` 元素，不另存第二份目前訂單；相同訂單重開保留元素，其餘訂單替換詳情路徑。
    - 刪除與合併後依 `path.popDetail(orderID:)` 移除，保留前方元素識別值：它用 `pop(from:)`，不用 `StackState.removeAll(where:)`，後者走 `RangeReplaceableCollection` 預設實作，會重配所有元素的 id，畫面可能 pop 再 push。
    - 清單篩選條件改變時，容器以 `OrdersFeature.body` 的 `.onChange(of: \.list.filterConditions)` 檢查 `path` (父層不能攔截清單的 `.view` action)：符合結果就保留；被排除時回傳 `.run` 送 `filterConditionsChanged`，下一個 action 才清空。載入完成只移除已不存在訂單的詳情，不自動開啟首筆。
        - 不在同一次更新內清空：`.searchable` 的文字綁定可能在畫面更新中送出 action，SwiftUI 收到巢狀狀態變更的通知會同步重算詳情欄，讀到 TCA 尚未寫回的舊 `path`；寫回時根狀態識別不變、不再通知，詳情欄就停在已被排除的訂單。延後清空時，被排除的訂單會在詳情欄多留一個 run loop。
    - 客戶名稱與類別深連結由 Root 呼叫容器的 `applyFilterNavigation(searchText:category:now:calendar:)`，容器套用清單篩選並在同一次更新內檢查 `path` (Root 的 action 不經過容器的 `.onChange`)；不符合時清空詳情，不改選其他訂單。Root 不直接改清單的篩選欄位。
    - 回到前景與系統時間變更時，容器的 `refreshDateContext(now:calendar:)` 只清除因這次刷新才被日期篩選排除的詳情：刷新前已被排除的詳情 (改狀態到篩選外) 刻意保留，一律檢查會在每次回到前景時清掉它。`applyFilterNavigation` 不經此方法，要先套新篩選再檢查。
    - 存檔與合併完成不自動開啟詳情；合併讓目前詳情的訂單消失時清除該詳情。
- **根導覽的選取狀態只有 `RootFeature.State.selectedTab`**：原生 `TabView` 直接綁定它，不另設選取狀態。

## App 鎖定

- **背景上鎖的觸發訊號是 `\.scenePhase` 的 `.background`／`.active`**：採場景生命週期的 App 不會呼叫 `AppDelegate` 的 `applicationWillResignActive`／`applicationDidBecomeActive` (且已 deprecated)，掛在那裡完全不生效。
    - `BuyLedgerApp.body` 以 `onChange(of: scenePhase, initial: true)` 把場景階段送給 `AppLockFeature`；上鎖、解鎖與是否通知殼層一律由 reducer 決定，App 入口不做判斷。
    - **冷啟動解鎖靠 `initial: true`，這一行沒有 UI 測試守門**：拿掉後現有 `AppLockUITests` 的冷啟動測試仍會通過 (啟動時 scenePhase 的後續變更也會觸發)，改動時要另外確認。
    - 背景上鎖不保證多工切換器縮圖不含內容；需要這項保證時要另以獨立 `UIWindow` 遮蔽層處理。
- **啟用帳本保護前先通過一次驗證**：設定頁的共用 Store 收到 `AppLockToggled` 先要求平台驗證，成功才啟用、寫入並通知 Root，失敗、取消或裝置不支援時開關維持關閉並顯示對話框；未驗證就開啟可能讓使用者無法進入 App，只能重裝並失去資料。
    - 設定頁 Toggle 用 `host.binding` (讀已生效的值，寫入時只送出意圖)，不在畫面另存開關的值，驗證失敗時開關才會自動彈回。
    - `AppLockFeature` 常駐於 Root，只管上鎖與解鎖；啟用驗證與失敗說明留在設定頁，因為 alert 要掛在推入的設定頁之上。
- **鎖定與解鎖只切換顯示內容，不發起、不取消、不重試資料讀取**：解鎖後顯示的分頁依自身出現規則載入。
    - 要加前景重試時由 Root 處理 `didBecomeActive`，不由 `AppLockFeature` 新增 delegate：鎖定功能不帶資料語意，開鎖與不開鎖的使用者維持同一套恢復行為。

## 呈現

- **綁 store 的 View 不持有 presentation 狀態**：sheet／picker 開關、編輯草稿、焦點、導覽路徑一律放對應 `Feature.State`，以 `$store.xxx` 綁定，不留 `@State`。
    - 接共用 Store 的畫面同樣不留 `@State`：選擇器、提示與草稿放共用 Store 的狀態，以 `host.binding` 綁定；只有焦點放在宿主 (見「焦點與鍵盤」)。
        - 例外是 `LookupPresentationHost` 的 sheet 是否還在畫面上 (只決定通知何時呈現)，以及 `CampaignEditView` 最近載入的內容 (只決定能不能下滑關閉，有沒有修改仍由 Store 判斷)。
    - `.binding` 要啟動副作用時只寫在觸發它的欄位 (如 `OrderEditPhotosFeature` 的 `case .binding(\.photoPickerSelection)`)，其他欄位由 `case .binding: return .none` 處理，改動純 UI 欄位才不會跟著執行。
- **不綁 store 的可重用 sheet 元件** (`PaymentMethodEditorSheet`、`LookupNameEditorSheet`) 只以 `Binding` 與 closure 和呼叫端溝通，草稿、焦點真值與捨棄確認由呼叫端持有，例外如下：
    - `OptionPickerSheet` 的本地 `@State` 只限搜尋與推入等互動狀態。
    - 嵌入式付款方式編輯器的草稿也在其元件內，每次推入重建。
- **`BLTextField`、`BLNumberField` 同屬不綁 store 的元件**：文字或金額由呼叫端 `Binding` 持有，`BLNumberField` 只在內部持有字串草稿 (`@State`)，焦點由呼叫端的 `FocusState` 傳入。
    - 金額 `Binding` 的 getter 要讀目前狀態 (store、`State` 的查詢方法，或共用 Store 的 `host.binding`)，不可讀列建立時捕捉的副本：`BLNumberField` 寫入後立即讀回，讀到舊值會被 `BLNumberFieldDraft.synchronizeValue` 當成外部修改，重排輸入中的文字 (參考 `OrderEditFeature.State.feeInputValue(named:)`)。
- **任一時刻只呈現一層 modal**：同一畫面的 sheet 與 alert 依 kit `references/tca-architecture.md`「Tree：畫面內的 Destination」併進單一 `destination` (參考 `OrdersPresentationFeature.Destination`)；延後顯示的寫入失敗通知是唯一例外，放獨立的 `@Presents var notice`，接線、設定時點與原因見同一節。
    - sheet 關閉後才輪到的另一個呈現比照 kit 的延後通知：從開始關閉起暫存，等 `.sheet(item:onDismiss:)` 送出的 `formSheetDismissed` 才設進 `destination` (參考 `OrdersPresentationQueue.pendingMergeConfirmation`)。
    - 時序判斷各只有一處：訂單是 `OrdersPresentationQueue` (通知顯示中又到達新通知時丟棄新通知，依 kit)，開團是 `CampaignAlertPlan`，主檔管理是 `LookupPresentationHost`；先後與等待的條件見各型別的 doc comment。
        - 後兩者不暫存內容：確認與通知都留在共用 Store 的狀態，表單離開畫面之後才呈現。
    - 共用 Store 的 `ViewState.isPresentingModal` 只回報這個畫面自己的 sheet、alert 與確認框，推入的頁面與選單不算；sheet 由別的畫面呈現時回傳 `false`，由呈現它的畫面回報 (AI 摘要由訂單頁回報)。漏報時，根畫面的寫入失敗通知會在其他呈現之中送出，被系統丟棄後不再顯示。
    - kit 沒寫的細節：sheet 關閉動畫中設入的 alert 會被 SwiftUI 丟棄，但狀態仍停在 alert；確認框關閉動畫期間改設 `destination` 造成狀態卡住後，之後的確認框也出不來；TCA case 綁定的 setter 寫 nil 時不分 case，所以改成 `destination` 的另一個 case 配獨立 `.alert` 也不行。
    - 已在 sheet 內要開子畫面或選擇器時走 push，不疊第二層 sheet；訂單編輯以 `OrderEditPickersFeature.State.PickerRoute` + `navigationDestination(for:)` 驅動 (不用 `navigationDestination(item:)`，它會造成 test target 連結失敗)。
    - 開團的操作確認 (刪除、結團) 與寫入、提醒失敗提示由清單與詳情的共用 Store 持有，只由容器以 `campaignAlerts` 呈現，清單與詳情的畫面都不自己呈現；表單的 sheet 由呈現子 Feature (`CampaignPresentationFeature`) 管理，表單自身的捨棄確認保留在表單內。
    - 訂單的 edit、merge、aiSummary 與確認 alert 由 `OrdersPresentationFeature` 統一呈現，清單與詳情只以 delegate 請容器處理；AI 摘要的關閉要求送專用的 `aiSummaryCloseRequested`，不送 `.destination(.dismiss)`：Store 關閉時補送的要求到達時，`destination` 可能已經換成別的呈現，會關錯對象。清單的篩選 sheet (iPhone) 與類別選擇器 (iPad) 是清單自己的 `destination`，不經容器的呈現佇列，但 `.sheet` 同樣掛在 `OrdersView` 分欄層，不掛在並排或單欄分支內：分支切換時 sheet 要有宿主。捨棄確認各留在自己的表單。
- **容器直接設定 `destination` 呈現的 sheet，若 sheet 內會推入子畫面，內容畫面的 `.task` 同樣只送出** (通則見「根導覽與啟動」的 `.task` 條目)：呈現子 Feature 的 `ifLet` 沒參與那次呈現，TCA 的 dismiss effect 延到第一個送進呈現 reducer 的 action 才啟動，等於掛在 `.task` 這次送出底下；推入子畫面時 `.task` 被取消，dismiss effect 跟著取消，之後 `@Dependency(\.dismiss)` 不再關閉 sheet (參考 `OrderEditView`)。
- **`NavigationStack` 外層的 `.alert` 在 iPad 的 `NavigationSplitView` 中無法顯示在推入的頁面之上 (`.sheet` 可以)**：容器統一呈現 alert 時，把 alert 掛在目前最上層的畫面，堆疊為空時掛根內容、有推入時掛最上層目的地，另一處不給內容 (參考 `CampaignView` 的 `campaignAlerts`，沒有內容時傳 `CampaignAlertPlan.empty`)。
    - 同一個綁定同時掛兩處會破壞 iPhone：兩層各自呈現同一個 alert。
    - 訂單 split 的清單欄 (`OrdersCompactView`／`OrdersRegularListContent`) 與詳情欄 (`OrdersView`) 共用 `OrdersView.alertBinding(store:isDetail:)` 與通知用的 `noticeAlertBinding(store:isDetail:)`：`path` 有詳情時只有詳情欄拿到真綁定，否則只有清單欄拿到。
- **push 目的地不自帶 `NavigationStack`**：巢狀 stack 會弄壞推進與 pop 動畫；嵌入元件不自帶 stack、不設關閉鈕，標題掛在內容上，由宿主 Back 返回。
- **編輯類表單 (訂單、開團、主檔名稱、付款方式) 防未儲存變更遺失，取消與捨棄由表單的 reducer 處理** (接共用 Store 的表單由共用模組的 reducer 處理)：
    - dirty 由 `Feature.State` 或共用 Store 的狀態推導，sheet 掛 `.interactiveDismissDisabled(<isDirty>)` 擋下滑。
    - 取消鍵有變更時設定確認框狀態 (「捨棄變更／繼續編輯」)；沒有變更或確認捨棄時，由 reducer 以 `@Dependency(\.dismiss)` 關閉表單，共用 Store 則清掉狀態裡的表單或送出關閉的輸出。
    - 原因：sheet 在版面變化時 (如 iPhone Duo 摺展) 可能被系統關閉後重新呈現，View 本地狀態與 View 的 `dismiss` 在重新呈現後不可靠；reducer 關閉會把 `destination` 設為 `nil`，子狀態一併移除。
    - closure 未提供的預覽、快照與嵌入選擇器沒有 feature，才由 View 的 `dismiss` 關閉。
    - 確認用 `AlertState`／`.alert`，不用 `.confirmationDialog`：取消鍵在 toolbar，iOS 26 起從 toolbar 觸發的 `.confirmationDialog` 會位置偏移。
    - 訂單照片非同步載入，不參與草稿相等比較 (載入完成會被誤判為變更)，改以 `OrderEditPhotosFeature.State.hasEditedPhotos` 旗標追蹤。
- **主檔管理的表單與提示由 `MoreView` 分欄層的宿主 (`*ManagementPresentations`) 呈現，只隨目前主檔工具存在**，管理畫面本體不掛呈現修飾子。
    - 理由：詳情欄內的呈現在分欄收合或展開時會被系統重新呈現，確認框與表單狀態會失效；分欄層的宿主不受影響。
    - 共用的列表、提示與呈現時序判斷 (`LookupPresentationHost`) 放 `Features/Lookups/Presentation/Components/`，新的管理畫面直接使用，不在畫面內另寫時序判斷。
    - 費用項目改名撞名的合併確認與付款方式的更正確認由表單的 sheet 自己呈現 (`FeeItemEditFormSheet`、`PaymentMethodManagementFormSheet`)，不經 `LookupPresentationHost`：確認時表單還開著，取消後要保留輸入。
- **開團訂購提醒用 Form 內 inline `DatePicker`**：`Toggle` 加條件顯示的 `DatePicker(displayedComponents: [.date, .hourAndMinute])`，時間戳隨表單草稿一起儲存；不另做 sheet、push 或自製對話框。
- **alert 不裝表單**：有輸入框或開關的流程用 sheet 內表單；alert 的 actions 只支援 `Button`／`TextField`，放 `Toggle` 會被靜默丟棄。
- **不用 `navigationBarBackButtonHidden(true)` 自繪返回鍵** (會停用邊緣滑動返回)，也不用 `.toolbarRole(.editor)` (inline 標題會變成 leading 對齊)。
- **不可逆的狀態轉換 (如結團) 比照刪除**：先以 alert 確認、文案點明後果與不可復原，確認後才寫入。
- **寫入先落盤、成功才改畫面狀態，不做樂觀更新加回滾**：訂單由 `OrderWritesFeature` 在各寫入的成功回應內更新共用資料。
    - 訂單合併 (`mergeSources` 非空) 是保留的樂觀更新例外：失敗時只移除合併結果並還原來源訂單 (`OrderMergeSavePlan.rollback`)，等待期間其他訂單的變更不可以蓋掉。
    - 一次性操作失敗與持續性載入失敗不共用狀態欄位：`OrdersLoadFeature.State.errorMessage` 只由載入流程更新；寫入失敗經容器進入呈現佇列，放進 `notice` 呈現，隨使用者關閉而結束。共用欄位時唯一的清空點常被「已載入」旗標擋住，錯誤訊息會在後續操作成功後仍殘留。
    - 表單新增主檔選項由 `LookupCatalogFeature` 先落盤，成功後才更新 `lookupCatalog`，結果經 Root 送回容器。由主檔衍生的選項 (付款方式與旗標、訂單來源設定、費用項目) 由編輯器以新的主檔目錄整份替換，不在編輯器端補名稱或旗標：寫入規則只在主檔端執行一次，兩邊各做一次容易不一致。請求與回應帶表單實例 id，只在目前表單 id 相符時加入並選取；新增付款方式另比對請求帶的訂單來源，寫入期間草稿的來源改過就只更新選項、不選取，否則會繞過換來源後要重選付款方式的存檔條件。
- **表單先自行處理能由子層判斷的驗證**：驗證通過才送出 delegate；需要父層資料的驗證才由父層決定是否關閉表單，拒絕時把原因寫回子層 State 顯示在表單上。

## 焦點與鍵盤

- **每個有輸入的畫面至少提供兩條收鍵盤路徑**：一般鍵盤的 return 鍵、數字鍵盤工具列 (`ToolbarItemGroup(placement: .keyboard)`)、`.scrollDismissesKeyboard(.interactively)`。
    - 不掛 window 級手勢加排除清單：黑名單追不上系統 view 型別，會誤觸貼上、選取等系統 action。
    - 「點背景收鍵盤」不可行，不要嘗試：`Form`／`List`／`ScrollView` 會吃掉空白處的觸控 (`Form` 加 `.scrollContentBackground(.hidden)` 亦然)。
    - `.scrollDismissesKeyboard(.interactively)` 對真實使用者有效，即使沒有 UI 測試能守它也要保留。
    - 收鍵盤時把焦點設為 `nil`／`false`，不呼叫 UIKit 的 `endEditing`：焦點真值在 `Feature.State` 或共用 Store 的宿主 (見下條)，經它收鍵盤才能由單元測試涵蓋；`.searchable` 畫面由系統提供 Cancel 鈕與捲動收合。
- **焦點狀態放 `Feature.State`**，讓自動聚焦與清除焦點能由 TestStore 涵蓋。
    - view 的 `@FocusState` 只當鏡像，以 `.bind($store.focusedField, to: $focusedField)` 連結。
    - 接共用 Store 的畫面由 `SharedStoreHost.focusedField` 持有，以 `.sharedFocus($focusedField, host: host)` 連結；聚焦的輸入欄消失或開啟選擇器時要收起鍵盤，寫在 `ViewState.resolvedFocus(from:current:)`，不寫在畫面的 `onChange`。
    - Design System 元件不 import TCA，焦點由呼叫端以 `FocusState` 傳入，元件不另建焦點狀態 (`BLTextField`、`BLNumberField`)；`PaymentMethodEditorSheet` 持有自己的 `@FocusState` 鏡像，以同語意手寫雙向同步 (還原邏輯見其 `body` 的註解)，`onChange` 以相等判斷避免回寫迴圈。
    - 焦點 enum case 依畫面視覺順序宣告 (參考 `OrderEditFeature.State.Field`)。
    - `.task` 內的一次性自動聚焦以 State 旗標去重 (參考 `OrderEditFeature.State.hasAppliedInitialFocus`)：表單推入選擇器再返回時 `.task` 會重跑，沒有去重會再次聚焦、升起鍵盤，蓋住表單下方的列。
- **多個輸入欄不共用同一個 Bool 焦點**：共用時換欄不會產生 `false` 到 `true` 的轉換，輸入欄判斷不出自己取得焦點，`BLNumberField` 不會清空，輸入會插進原值。每欄以列舉的一個值表示 (參考 `QuoteViewState.FocusedField`)。
- **跨欄位限制以檢核訊息提示並停用儲存，reducer 不在輸入時改寫另一欄**：數字欄逐字寫回，夾限會在輸入中途把另一欄改成中途值；存檔時的正規化 (`LedgerOrder.applyingPaymentMethodFlags`) 保留為其他寫入路徑的防線。
    - 參考 `OrderEditFeature.State.isCardlessDeductionExceeded` 與收款區段底部的紅字。
- **輸入會改變清單內容的 `TextField` 不放 `List` 的 section header**：內容變動時 header 會重建，輸入一個字就失焦、鍵盤收起；改放獨立 section 的普通列並給固定 `.id` (參考 `OrderCategorySearchRow` 的類別搜尋)。
    - insetGrouped 會以儲存格圓角遮罩列的內容與背景，沒有公開 API 可關閉；列內灰底改用 `Capsule`，與儲存格輪廓一致。
- **數字鍵盤工具列只放一個「完成」**，不加上一欄／下一欄箭頭。
    - 只在焦點位於數字欄時顯示 (參考 `OrderEditFeature.State.isNumericFieldFocused`)，整個畫面只有數字欄時才可無條件顯示；完成鍵把 `focusedField` 設為 `nil`。
