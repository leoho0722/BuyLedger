## Context

- KMP 遷移第 11 個 change，Phase 4 第三段。工作分支 `kmp/phase-4-shared-presentation-11`，自 `10` 的 PR 分支頂端切出；PR 目標是 `features/kmp-3.0.0`，描述寫明要先合併 `10` 的 PR。和 `09`、`10`、`12` 共用 `12` 的 TestFlight build，不單獨出 build (`09` 的 G8)。
- 閘門只擋合併與出 build，不擋開工：`10` 的合併是合併本 change 的條件 (見「開工、合併與收尾順序」)；`09`、`10` 之後的修正都要併入本分支。
- `08` 起共用資料庫是主要來源。`09` 起 TCA 的 Service 與 Kotlin Store 的寫入都經同一個 Kotlin 提交佇列 (`LedgerWriter`)；每筆提交前後以掛勾通知 Swift 的 `LedgerWriteCoordinator`，由它在背景寫回 SwiftData 並保存序號。repository 自己不寫回。
- `09` 的資料同步：帳本每次寫入後變更序號前進，TCA 的訂單 (`OrdersLoadFeature`)、主檔目錄 (`LookupCatalogFeature`) 與開團 (`CampaignLoadFeature`) 各自收到 `refreshRequested(sequence:)` 後重新載入；序號不說明改了什麼，也不分來源。訂單的整筆存檔帶基底，和資料庫不同時不寫入並回報衝突。
- `10` 建立 `:capabilities`、環境訊號 (`AppEnvironmentEvents`、`LedgerCalendarSource`)、畫面內選擇器與 alert 放在 Store 狀態的寫法，以及主檔目錄與開團的查詢來源 (`LedgerQueries` 的 `lookups`、`campaigns` 屬性) 和它們的載入故障入口。
- `09` 定下、本 change 直接照用的寫法：開啟另一個畫面的輸出是 `Navigate(destination)`；父 → 子請求只能由父層的 effect 呼叫 `handle.host.send(intent)`；工廠放在 `Presentation/` 對應的畫面旁，本體與 `DependencyKey` 註冊是兩個宣告；Store 只依賴 `LedgerQuerySource` 與寫入介面，不依賴 repository。
- `09` 交給本 change 的事：開團與主檔的過期覆寫 (見「開團與主檔的寫入帶基底」)、畫面關閉後才失敗的寫入怎麼告知使用者 (見「畫面關閉後的寫入失敗」)，以及父 → 子請求的第一次使用、實作與測試 (見「行事曆與系統設定放在 `:capabilities`」)。
- iOS 現況 (2026-12-22 讀碼)：
  - Lookups 模組 11 個 Feature：`LookupManagementFeature` (根，destination 有新增與改名表單)、`LookupCatalogFeature` (`MoreFeature` 的無畫面子層，負責啟動鏈的主檔目錄載入與訂單表單的新增選項，服務對象是訂單)、`LookupAddFormFeature` (被主檔、付款方式、訂單來源三個管理畫面的 destination 共用)、`LookupRenameFormFeature`、`PaymentMethodManagementFeature` (以 `Scope` 組合無畫面的 `PaymentMethodCorrectionFeature`)、`PaymentMethodEditFormFeature`、`FeeItemManagementFeature` (新增與編輯都用 `FeeItemEditFormFeature`)、`FeeItemEditFormFeature`、`OrderSourceManagementFeature`、`OrderSourceEditFormFeature`。
  - Campaigns 模組 8 個 Feature：`CampaignFeature` (容器，持有 `Shared` 的開團、訂單、提醒連結，以 `Scope` 組合 `CampaignLoadFeature`、`CampaignListFeature`、`CampaignReminderFeature`、`CampaignWritesFeature`、`CampaignPresentationFeature`，`path` 推入 `CampaignDetailFeature`)、`CampaignEditFeature` (呈現的表單，存檔交給 `CampaignWritesFeature`)。`CampaignLoadFeature` 載入時執行開團自動收單並寫入；`CampaignReminderFeature` 依賴 `calendarReminderService` 與 `campaignService` (提醒連結)；開團的提醒權限引導依賴 `openSettingsService`。
  - Root 與開團的流程 (`RootFeature.swift`)：`onChange(of: \.campaigns.campaigns)` 把開團清單投影給訂單、總覽與分析；`campaignDeleted`、`campaignRenamed` 轉成訂單的記憶體內連動 (資料庫的連動由 `CampaignService` 完成)；`receiptStatusToggled` 交給訂單的 `OrderWritesFeature` 寫入；`showCampaign(named:)` 切到開團分頁並推入詳情；`refreshDateContexts` 重寫開團的日期脈絡。
  - Lookups 與 Campaigns 的 Feature 都不直接依賴 `buyLedgerDatabase` (只有 `Data/` 的 Service 依賴)。

## Goals / Non-Goals

**Goals:**

- 主檔管理 (10 個 Feature) 與開團的畫面由 Kotlin Store 驅動、改用 LeoKit，行為不變。
- 第一次由 Kotlin Store 直接寫入帳本資料：寫入以 `Effect.Commit` 經提交佇列執行；過期的訂單、開團與主檔內容不會蓋掉剛寫入的修改。
- 使用者離開畫面之後才失敗的寫入會得到通知，不會無聲消失。

**Non-Goals:**

- 不搬訂單、`LookupCatalogFeature`、App 最外層的導覽 (屬 `12`)。
- 不把開團分頁的路徑與呈現佇列搬成 Kotlin Store (屬 Coordinator 的職責，`12` 換成 Swift 的 `CampaignsCoordinator`)。
- 不停止反向寫回 (屬 `13`)。
- 不改提醒的行事曆行為 (只包成平台能力)。

## Decisions

### 資料同步沿用 `09` 的重新載入，Root 自行載入開團投影

- 本 change 不新增同步機制，沿用 `09` 的 `LedgerChangeClient` 與三個 `refreshRequested(sequence:)`。
- Root 的開團投影改由 Root 自行載入：第五組把 `CampaignLoadFeature` 從開團容器移到 `RootFeature` 底下，只負責讀取開團清單並投影給訂單 (總覽與分析在 `10` 已訂閱開團的查詢來源)，保留 `09` 的 `refreshRequested(sequence:)` 與 `LedgerRefreshGate`。
  - 它不再寫入，所以不再設定 `isHoldingRefreshes`；`.delegate(.contentApplied)` 只有開團容器使用，一起移除。
  - 開團詳情改由 `CampaignDetailStore` 自己訂閱開團的查詢來源：讀到的結果裡沒有這個開團時，送出一次要求關閉的輸出，路由移除那個元素。由誰刪除都一樣，不需要 Root 通知。
- 開團自動收單只在一個地方執行：移到 Root 的 `CampaignLoadFeature` 拿掉自動收單與寫入，只讀；自動收單由 Kotlin 的 `CampaignListStore` 以 `04` 的 `evaluatingAutoClose` 執行並寫入，寫入讓變更序號前進，Root 的投影再重新載入。
- 自動收單的時機只有兩個：
  - `CampaignListStore` 第一次成功讀到開團時。它在關卡變成 `ready` 時建立，所以等於每次啟動判斷一次，和 `09` 相同。
  - 環境事件 (回到前景、重大時間變更) 抵達，而且裝置的當地日期和上次判斷時不同。結單以日為單位，同一天再判斷一次不會有新的結果。這讓 App 一直留在背景時，隔天回來也會結單。
  - 查詢來源的重新讀取，以及同一天內回到前景，都不判斷。使用者把已過結單日的開團改回進行中之後，存檔會觸發重新讀取；這時又判斷就會立刻把它結單 (`09` 的 `decisions.md` D4)。
  - `campaign-management` 原本寫「開啟清單時」判斷，但現行的載入在成功一次之後就略過，實際上也是每次啟動一次；規格依這兩個時機改寫，`12` 刪除共存期的需求後仍然有效。
  - 上次判斷的日期由 `:presentation` 的 `CampaignAutoCloseSchedule` 持有，Koin 登記一份，不放在 Store 的狀態：它的 `claim(day)` 同一天只回傳一次 `true`，回傳 `true` 才判斷。`12` 之後兩個視窗各有一份清單 Store，日期放在 Store 裡時，開第二個視窗會再判斷一次，把剛改回進行中的開團結單。
- 決策來源：依架構審查建議；投影的歸屬與自動收單的位置由主對話代選。未採用「依實體類型與來源送出既有的重新載入」：那些動作在已載入時會被去重略過，來源標記也沒有可靠的產生方式。未採用「Root 的投影改讀 Kotlin 的開團查詢」：Root 到 `12` 才移除，TCA 端多一種讀取來源只用兩個 change。

### 開團與主檔的寫入帶基底

- 遇到的問題：`CampaignRepository` 的整筆存檔直接取代相同編號的開團，改名與刪除用呼叫端傳入的名稱改寫訂單；`LookupRepository` 更新費用項目與訂單來源時寫入整筆內容，原本的項目不存在時還會新增。呼叫端的內容過期時，會蓋掉另一條路徑剛寫入的修改，或讓訂單留下舊的開團名稱。寫回再把同樣的內容帶進 SwiftData，每天的比對仍然相同，所以看不出來。
- 決定：寫入函式改帶呼叫端看到的內容，在同一個交易內和資料庫比對，做法與 `09` 的訂單存檔相同。兩邊都轉成 `RawCampaign`、`RawFeeItem`、`RawOrderSource`、`RawPaymentMethod` 後比較全部欄位。
  - `saveCampaign(campaign, base)`：`base` 是開啟表單或畫面時的開團，新增時是 `null`。不同、已刪除，或新增時編號已存在，都不寫入，回報 `CampaignSaveOutcome.Conflict(current)`；`current` 是 `null` 代表已刪除。狀態變更、結算與自動收單也走這個函式。
  - `renameCampaign(campaign, base)`：比對與結果同上，改寫訂單時用的舊名稱取自 `base`，它這時已確認等於資料庫的名稱。
  - `removeCampaign(campaignId)`：不再收名稱，在交易內讀出目前的名稱再改寫訂單。開團已不存在時不寫入，視為已刪除；它的名稱在先前那次刪除時已經從訂單移除。
  - `updateFeeItem(base, …)`、`updateOrderSource(base, …)`、`applyPaymentMethodEdit(base, …)`：原本的名稱改成開啟表單時的整筆內容。不同或已不存在時不寫入並回報衝突，不再新增。
  - `renameItem`：類別與對帳狀態只有名稱，只檢查原本的名稱還在；不在時回報衝突，不再新增。
- 基底從哪裡來：訂閱的查詢 (`LedgerQueries`) 收到的內容可能比剛完成的寫入舊，不能當基底。`LedgerWriter` 加一個 `internal` 的 `readAfterWrites`：和寫入排同一個佇列，讀到的內容一定包含先前送出的寫入；不呼叫寫回掛勾，也不推進變更序號。`CampaignRepository.fetchCurrentCampaigns()` 與 `LookupRepository.fetchCurrentCatalog()` 經過它讀取。
  - 表單：開啟時先讀一次當基底，之後以訂閱更新的只有顯示用的內容，不取代基底。
  - 只改一個欄位的操作 (開團狀態、結算、重新開啟、自動收單)：在同一個 `Effect.Commit` 內重新讀取，把這個欄位套在讀到的內容上，再以讀到的內容當基底寫入。這樣連續操作兩次不會因為訂閱還沒更新而誤報衝突，也不會蓋掉其他欄位剛完成的修改。
  - 排他區段 (`ExclusiveWork`) 內不可以呼叫這兩個函式，會互相等待；比對仍使用原本的 `fetchCampaigns()`、`fetchCatalog()`。
- 日期的容許值：和訂單相同。公開的函式要求完全相等；`saveCampaign`、`renameCampaign` 各有一個同名、多收 `dateTolerance` 的 `internal` 版本，只由 iosMain 的 `CampaignLedger` 以 1 毫秒呼叫，因為 Swift 的 `Date` 換算可能少 1 毫秒；容許值內沿用資料庫的日期。Kotlin Store 直接用毫秒，不需要容許值。
- 衝突之後：
  - TCA 的主檔與開團 (到各組換掉為止)：Service 的介面與 TCA 的行為不變。Swift 轉接層寫入前先讀目前的內容當基底，衝突時重讀一次再寫，仍衝突或項目已不存在就回報寫入失敗。這和現況一樣是後寫入的為準；過期覆寫由各組換成 Kotlin Store 時解決，在同一個 PR 內完成，不會出貨中間的狀態。
  - Kotlin 的表單 (A 組起)：表單保持開啟並保留輸入，顯示項目已在別處更新、這次沒有儲存；使用者可以載入最新內容 (捨棄這次的輸入) 或關閉。已刪除時只能關閉。沒有「照樣存檔」的按鈕，因為使用者看不到會被蓋掉的內容。
  - 自動收單：略過這一筆，不通知，也不在重新讀取後補判斷，等下次啟動或跨日。衝突代表使用者剛改過這個開團，立刻再判斷可能推翻他的修改。
- 寫回操作不增加：改名帶 `base` 的名稱，刪除帶交易內讀出的名稱，主檔的操作帶 `base` 的名稱，SwiftData 端照原本的參數重做。衝突時沒有操作，只推進序號。
- 對照 fixture：`repository-scenarios.json` 中原本的項目不存在而仍寫入的情境 (`removing a missing campaign`、`renaming a missing campaign`、`renaming a missing category`、`editing a missing payment method`、`updating a missing fee item`、`updating a missing fee item into one with another calculation`) 不再成立，從 fixture 移除，改由 Kotlin 的 repository 測試確認不寫入。另有三個情境 (`updating an order source in place`、`renaming an order source`、`merging different calculations`) 各有一步寫入不存在的主檔，這一步改成寫入存在的項目後重新錄製。其餘情境以執行該步驟之前讀到的內容當基底，結果不變。
- 時機：在搬任何畫面之前以獨立的提交完成 (task 2.2)：repository 的比對、iosMain 入口與 Swift 轉接層。新的衝突語意和畫面搬移分開審查，也能單獨回退。
- 決策來源：主對話代選，處理 `09` 交接的過期覆寫。未採用「只靠重新載入」：擋不住已開啟的表單與重新載入套用前的存檔。未採用「每個欄位一個更新函式」：要多出狀態、結算、收單等函式與寫回操作，而這些衝突很少發生，再操作一次就好。

### 畫面關閉後的寫入失敗

- 平常的順序：會寫入的 Store 在寫入成功的輸出送達之後才由宿主關閉，失敗時畫面還在，原因顯示在畫面上，輸入保留。
- 例外：使用者在寫入途中離開畫面。寫入是 `Effect.Commit`，仍會完成；這時才失敗的，`09` 以 `LATE_COMMIT_FAILED` 交給 `SharedStoreFaultReporter`，它目前只記錄。
- 決定：`StoreRuntime` 持有一個只增加的次數 `lateFailureCount`，每次有需要告知的關閉後失敗就加一；形狀和 `outputSequence` 相同，由 `SharedEnvironment` 交給平台。Root 在關卡變成 `ready` 時訂閱，次數比已經顯示過的大就顯示一個 alert，說明剛才離開的畫面有一項操作沒有完成，並寫出兩種可能：修改沒有儲存，或行事曆裡的提醒沒有移除。
  - 次數是狀態，訂閱得晚或中途重新訂閱都不會漏；Android 直接沿用，不必再做一條平台的通道。
  - `Effect.Commit` 加一個 `lateFailure`：預設 `TELL_USER`；使用者沒有要求的寫入 (自動收單、保存提醒的識別碼以外的背景更新、匯率的幣別快取) 用 `LOG_ONLY`，只記錄。
  - 開團已經刪除、只有行事曆事件沒有移除時也計入：`campaign-write-ordering` 要求告知使用者，而畫面已經關閉。文字同時涵蓋兩種情況，因此不另外做一條通知。
  - `SharedStoreFaultReporter` 仍只負責記錄，不兼任通知。以 `StoreFaultKind.isProgrammingError` 決定等級：程式寫錯記 fault 並讓偵錯版中止，讀取失敗與關閉後的失敗記 error。
  - 多個失敗合併成一個 alert。已有 sheet 或表單呈現時，等它關閉後才顯示，否則系統不會呈現這個 alert。
  - 文字不含名稱與金額：回報入口只收得到 Store 的型別、識別鍵與失敗代碼，這些內容會寫進 log。
  - `12` 移除 Root 時由 `AppCoordinator` 接手，規則不變。
- 決策來源：主對話代選，處理 `09` 交接的事項。未採用「重新開啟表單並還原輸入」：Store 已經關閉，還原要另外保存草稿，而使用者是主動離開的。未採用「只寫 log」：使用者會以為已經存好。未採用「寫入途中禁止離開畫面」：系統的返回手勢與切換分頁擋不完全，寫入卡住時使用者也出不去。未採用「由回報物件送進 `AsyncStream`」：記錄與通知混在同一個平台物件，兩個平台要各做一條通道，而且分不出哪些失敗值得告知 (架構審查建議)。

### 寫入失敗的測試接縫

- UI 測試既有的 `-BLUITestLookupWriteFailure`、`-BLUITestStaggerCategoryWriteFailures`、`-BLUITestCampaignWriteFailure` 覆寫 Swift 的 Service；畫面改用 Kotlin Store 之後不經過它，注入要跟著搬。
- 開團與主檔各宣告一個 Kotlin 介面 `CampaignEdits`、`LookupEdits` (取得基底的讀取與全部寫入)，由 repository 實作，Store 只依賴介面與 `LedgerQueries`。讀取和寫入放在同一個介面，測試的假物件才能讓兩者看到同一份內容。`checkModuleLayers` 加兩條檢查：`:presentation` 的正式原始碼只能引用 `:data` 的介面與值型別 (由宣告的種類判斷，不列名單)；repository、`LedgerWriter`、`DatabaseHandle` 與 `StoreRuntime` 標上 `@LedgerAssemblyApi`，只有 `:bridge` 的正式原始碼與測試可以 opt in，避免同一個帳本出現第二份寫入佇列。`:bridge` 的 `iosDebugMain` 以會失敗的版本取代 Koin 註冊的介面，不改 repository 與提交佇列，切換與比對不受影響；啟動參數的名稱不變。
- 提醒連結的讀取 (`fetchReminderLinks`) 在 `LedgerQueries` 加一個屬性 `reminderLinks`，不另外登記到 Koin，寫法與 `10` 的開團來源相同，給 `CampaignListStore` 與 `CampaignDetailStore`。
- 決策來源：主對話代選，沿用 `09` 的接縫原則。

### 行事曆與系統設定放在 `:capabilities`

- 形狀、Swift 可見面與 Swift 端放置沿用 `10` 的規則 (宣告在 `:capabilities`，從 `:bridge` 的公開 API 走得到，由 Swift 實作)；兩個既有 Service 在 `Features/Campaigns/Data/`，實作放 `Core/Platform/` 會違反「Core 不引用 Features」。
- `CalendarReminderScheduler` (`:capabilities`)：同步讀權限狀態；要求權限與建立、更新、移除提醒是 `suspend` 成員 (結果為事件識別碼或錯誤類別)。建立、更新與移除連同識別碼的保存放在同一個 `Effect.Commit`：畫面關閉時事件可能已經建立，識別碼沒有存下來就再也找不到它。未採用在 `Effect.Run` 內用 `NonCancellable`：關閉後 `Run` 的結果會被丟棄，保存失敗時沒有人知道。`SystemSettingsOpener`：同步、不回傳結果。
- Swift 實作放在 `Features/Campaigns/Data/` (包 `CalendarReminderService`、`OpenSettingsService`)，`App/` 組裝根加進 `IosPlatformBindings` 的裝置分組；`14` 為 Android 綁「回報不可用」的實作。
- 提醒的協調 (開團存檔後建立或更新、刪除後移除、載入時讀連結) 是共用規則：`:presentation` 的 `CampaignReminderReconciler`，不另建 Store (沒有畫面)。表單存檔後的協調由常駐的 `CampaignListStore` 執行，刪除開團的畫面自己移除行事曆事件；編輯表單的提醒請求，以及詳情刪除後「事件沒有移除」的告知，以輸出帶出，路由收到後由它的 effect 呼叫清單 Store 的 `handle.host.send(intent)`，每個請求恰好一次。
  - 這是 `09`「四種共存通道」中父 → 子請求的第一次使用，實作、測試與規格情境由本 change 完成。不經容器 view 轉送：詳情蓋住清單、或使用者在別的分頁時，清單的 view 不會更新，請求會送不到。
  - 放在清單 Store 的理由：表單在存檔成功後就關閉，之後還要詢問權限並寫入行事曆，放在表單的 Store 時失敗會變成「離開的畫面有一項操作沒有完成」的通知，但開團其實已經存好；清單 Store 不會關閉，可以沿用現在的提示。詢問權限用 `Effect.Run`，取得後才啟動建立提醒的 `Effect.Commit`：`Commit` 等使用者回答時，`waitForCommits()` 也會一直等。
- 決策來源：主對話代選，依 `10` 的規則與架構審查建議。

### 以畫面連同所有子層分組，開團分頁的導覽留在 TCA

- 分組的理由：付款方式更正是付款方式管理的無畫面子層、開團提醒是容器的常駐子狀態、`LookupAddFormFeature` 被三個管理畫面共用、`LookupCatalogFeature` 服務的是 `12` 才搬的訂單，所以不能照模組清單逐個搬；開團容器搬走後，路徑與呈現佇列仍要有持有者。
- 主檔的新增、改名與編輯表單併入管理畫面的 Store，見下一節。
- TCA Feature → Kotlin Store 對照 (依序五組，每組兩個提交：換 Store、套 LeoKit；一組完成且審查通過後才開始下一組)：

| 組 | TCA Feature | Kotlin Store | 宿主形狀 | 父層的宿主 |
| --- | --- | --- | --- | --- |
| A | `LookupManagementFeature`、`LookupAddFormFeature` (TCA 版本在 C 組才刪)、`LookupRenameFormFeature` | `LookupManagementStore` | 堆疊 path 元素 (`MoreFeature.Path` 的 `categoryManagement` 與 `reconciliationStatusManagement`) | `MoreFeature` |
| B | `PaymentMethodManagementFeature` 與無畫面的 `PaymentMethodCorrectionFeature`、`PaymentMethodEditFormFeature` | `PaymentMethodManagementStore` | 堆疊 path 元素 | `MoreFeature` |
| C1 | `OrderSourceManagementFeature`、`OrderSourceEditFormFeature` | `OrderSourceManagementStore` | 堆疊 path 元素 | `MoreFeature` |
| C2 | `FeeItemManagementFeature`、`FeeItemEditFormFeature` | `FeeItemManagementStore` | 堆疊 path 元素 | `MoreFeature` |
| D | `CampaignEditFeature` | `CampaignEditFormStore` | `@Presents` destination | `CampaignPresentationFeature` 的呈現佇列 |
| E | `CampaignListFeature` 與 `CampaignWritesFeature` 的清單部分、`CampaignLoadFeature` 的自動收單 (併入) | `CampaignListStore` | 常駐分頁子狀態 | `CampaignFeature` |
| E | `CampaignDetailFeature` 與 `CampaignWritesFeature` 的詳情部分 (併入) | `CampaignDetailStore` (帶參數的工廠：開團識別值) | 堆疊 path 元素 | `CampaignFeature` |
| E | `CampaignReminderFeature` | `CampaignReminderReconciler` (共用規則，不是 Store) | 無 | 由 `CampaignListStore` 執行 |

- 元素的型別都是 `09` 的 `SharedStoreElementFeature`，`lookupManagement` 拆成類別與對帳狀態兩個 case，其餘名稱不變，每個都列入 `RootFeature.State.sharedStores`；`CampaignListStore` 是常駐分頁，照 `09` 的規則只在關卡是 `ready` 時存在。
- 工廠：主檔的畫面放在 `Features/Lookups/Presentation/` 各畫面的目錄，開團清單放在 `Features/Campaigns/Presentation/Root/CampaignStoreFactory.swift`，詳情與表單放在各自的 `CampaignDetail/`、`CampaignEdit/`。
- `Destination` 加兩個 case：`CampaignDetail(campaignId)` (清單開啟詳情) 與 `CampaignForm(campaignId)` (清單與詳情開啟表單，新增時是 `null`)。以識別值而不是名稱開啟，因為舊資料可能有同名的開團；總覽與分析只知道名稱，由它們的 Store 從最新的開團資料換成識別值後送出 `CampaignDetail`，同名時取第一個，找不到時改送 `AllCampaigns`；`10` 的 `CampaignNamed` 隨之刪除。主檔的表單併入管理畫面的 Store，不需要目的地。
- 主檔管理共 10 個 Feature 搬移 (`LookupCatalogFeature` 移到 `12`)；最後一個使用者 (C 組) 搬走後才刪除 TCA 的 `LookupAddFormFeature`。
- 開團分頁的導覽：`CampaignFeature` 精簡成開團分頁的路由 (仍是 TCA，只持有 `path`、`CampaignPresentationFeature` 的呈現佇列與各宿主的 handle)，`CampaignPresentationFeature` 不搬；`12` 換成 Swift 的 `CampaignsCoordinator`。路由的不變式 (詳情只有一條抵達路徑、呈現佇列的時序) 以 `CampaignRouterTests` (TCA) 守住到 `12`，`12` 由 `AppCoordinatorTests` 接手。
- 主檔的寫入規則 (名稱衝突、訂單來源設定檢查、付款方式編輯計畫) 已在 `05` 搬到 `:domain`，Store 直接使用；付款方式更正的「確認前讀筆數、確認後寫入」兩次呼叫照舊分開。
- 決策來源：依架構審查建議與 `09` 的畫面粒度規則；導覽留在 TCA 到 `12` 由主對話代選。未採用「本 change 就建立 Swift 的 Coordinator」：Root 仍是 TCA，深連結要從 TCA 呼叫非 TCA 的物件，`12` 又要改一次。

### 主檔的表單併入管理畫面的 Store

- 遇到的問題：新增、改名與編輯表單的 destination、失敗通知與呈現時序都屬於各管理 Feature，寫入也由它收到表單的 `saved` 委派後才執行；管理 Feature 換成 Kotlin Store 後，沒有 TCA 父層持有表單的 handle，也沒有人執行寫入。
- 決定：表單是管理 Store 狀態裡的一個欄位 `form` (sealed，沒有開啟時是 `null`)：新增、改名、付款方式編輯、訂單來源編輯、費用項目編輯各一種。草稿、驗證結果、是否有未儲存的變更、捨棄確認、存檔中與衝突都在 `form` 裡；View 依 `form` 呈現既有的 sheet，欄位用 `10` 的 `binding(get:send:)`，焦點留在 SwiftUI。
  - 不建立 `LookupAddFormStore`、`LookupRenameFormStore` 與各個 `EditFormStore`。三個管理畫面共用的新增規則 (名稱去除頭尾空白、是否有變更、能不能送出、付款方式旗標) 寫成 `:presentation` 的純函式與狀態型別，各 Store 組合使用。
  - 存檔由同一個 Store 以 `Effect.Commit` 寫入。寫入成功才把 `form` 設回 `null`；失敗、被業務規則拒絕或衝突時表單保持開啟、保留輸入，原因顯示在表單上。刪除沒有表單，失敗時用 `notice` 顯示；表單開著時先保留，關閉後才顯示。讀不到內容或項目已刪除而沒有開啟編輯表單時也用 `notice`。`lookup-management` 的五項需求跟著修改，失敗的文字沿用現有字串，依表單的種類選用。
  - 付款方式更正是編輯表單的寫入：要確認時表單留在原處，確認框顯示在表單上方；取消回到表單，確認後寫入成功才關閉，失敗與衝突和直接寫入一樣顯示在表單上。
  - 存檔途中停用送出與關閉表單的按鈕，同一次存檔不會送出兩次。使用者以手勢關閉 sheet 時等同取消：有未儲存的變更先顯示捨棄確認，存檔途中不關閉。
  - `LookupPresentationQueue` 隨最後一個使用者 (C 組) 刪除：失敗不再於表單關閉之後才出現，不需要等 sheet 動畫結束。
- 決策來源：主對話代選，依 `10`「畫面內的選擇器與 alert 由 Store 狀態表示」。未採用「在 `MoreFeature` 下留一個只管主檔表單呈現的 TCA 子層」：表單存檔要經過 TCA 才能回到管理 Store 寫入，成功與失敗又要傳回表單，多一條父 → 子請求，而且 `12` 要再拆掉一次。

### 還在 Swift 的開團規則

- `Campaign.isSettled`、開團清單的排序與 `LedgerOrder.displayID` 搬到 `:domain`，Swift 的版本在 E 組隨最後一個使用者刪除 (訂單的使用者留到 `12`)。
  - 排序是日期由新到舊，日期相同時依編號；和 `CampaignRepository.fetchCampaigns` 是同一條規則，只寫在一個地方，repository 也改用它。
  - `displayID` 取編號前 15 個字元；字元的計算和 Swift 的 `Character` 相同 (編號只有英數與連字號，以 UTF-16 計算結果相同)。
- `reminderTitle` (「名稱」訂購提醒) 與 `CampaignDistributionRow.receiptAccessibilityLabel` 是顯示文字，留在 Swift，照 `10`「狀態不放在地化文字」。
- 重名檢查以純函式搬到 `:domain`：名稱去除頭尾空白後，和原名稱相同時放行 (舊資料已同名的開團才能繼續編輯)，否則和任何其他開團的名稱 (同樣去除頭尾空白，以 Unicode 正規等價比對) 相同就是重名。由 `CampaignEditFormStore` 在存檔的 `Effect.Commit` 內、呼叫 repository 之前，以重新讀取的開團清單檢查；重名時不寫入，把原因寫回表單。
  - 存檔時才讀清單，因為表單開啟期間別處可能新增了同名開團。讀取失敗時不寫入，顯示存檔失敗。
- 決策來源：主對話代選，行為沿用 Swift 現況。未採用「資料表加唯一條件」：舊資料可能已有同名的開團，加上去會讓切換失敗，也會改變既有資料能不能存檔。

### 寫入歸屬與 Root 流程的改接

- 共同規則：每個寫入是一個 `Effect.Commit`，由送出的意圖直接回傳，不先啟動 `Run` 再由它回報的意圖寫入，否則使用者提早離開時寫入不會發生；前置檢查寫在 reducer 或 `Commit` 的工作內。寫入完成的輸出送達後，宿主才關閉表單與詳情；失敗與衝突時畫面保持開啟。
- 主檔 (A 至 C 組)：Kotlin Store 經 repository 寫入；TCA 的訂單與主檔目錄由 `09` 的重新載入跟上。不另外以輸出更新 TCA 的記憶體內狀態：重新載入 1,000 筆約 76 毫秒，使用者要切到訂單並開啟表單才會存檔；來得及趕上舊內容的存檔會因為基底不同而被拒絕，不會覆寫。
- 開團編輯表單 (D 組)：`CampaignEditFormStore` 自己經 `CampaignEdits` 存檔，成功後以輸出帶出提醒請求，由清單 Store 執行。清單 Store 屬於 E 組，所以 D、E 兩組在同一個提交換 Store。
- 開團改名與刪除 (E 組)：`CampaignListStore`、`CampaignDetailStore` 經 `CampaignRepository` 寫入 (`05` 的操作含訂單連動)；輸出 `campaignRenamed`、`campaignDeleted` 由宿主轉成既有委派，Root 照舊更新訂單的記憶體內狀態，重新載入再以資料庫為準。
- 收款狀態切換 (E 組)：`CampaignDetailStore` 送出輸出 `receiptStatusToggleRequested(orderID, status)`，由宿主轉成既有的 `receiptStatusToggled` 委派，仍由訂單的 `OrderWritesFeature` 寫入。理由：同一筆訂單的寫入在 `12` 之前只有一條路徑，成功訊息與記憶體內更新也沿用；`12` 把 `OrderWritesFeature` 併入 Kotlin 時改成詳情 Store 直接寫入。
- 深連結 (E 組)：`showCampaign(named:)` 照舊切到開團分頁並經路由推入詳情，路由以 `Features/Campaigns/Presentation/CampaignDetail/CampaignDetailStoreFactory.swift` 的工廠依賴和開團識別值建立 `CampaignDetailStore` (參數在建立時傳入，不是父 → 子請求)。
- 日期脈絡 (E 組)：`refreshDateContexts` 不再寫開團，開團的 Store 訂閱 `10` 的環境事件並每次計算時讀 `LedgerCalendarSource`；Root 照舊寫訂單的日期脈絡。
- 決策來源：依架構審查建議，收款狀態的寫入歸屬由主對話代選。未採用「詳情 Store 直接寫收款狀態」：`12` 之前同一個操作會有 Kotlin 與 TCA 兩條寫入路徑與兩份成功訊息。

### 第一次 Kotlin 寫入的回歸測試

- A 組換 Store 時加入 `SharedWriteThenTCAEditTests` (Swift 整合測試，以 `makeSharedEnvironment`)：Kotlin 的主檔畫面把類別改名 → 等重新載入完成 → 以 TCA 的訂單編輯開啟使用該類別的訂單並存檔 → 共用資料庫中這筆訂單的類別是新名稱，SwiftData 經寫回後也相同。B 組加上「付款方式更正改寫多筆訂單後，在 TCA 編輯其中一筆並存檔，更正仍在」的案例。
- 兩組各再加一個「不等重新載入就以改名或更正之前的內容存檔」的案例：存檔回報衝突，資料庫保留改名或更正後的值。它驗證 `09` 的基底比對對 Kotlin Store 的寫入同樣有效。
- 決策來源：依架構審查建議 (`09` 已交代本 change 驗證)；不等重新載入的案例由主對話代選。

### 主檔表單的費率

- 費用項目與訂單來源的編輯表單，費率經 `LedgerDecimal.rateFromPercent` 捨入到百分比兩位 (`01` 先改 Swift，使用者決定 (2026-12-23))。
- 「哪個值要保存」由 `:domain` 的一個函式決定，兩個表單的 Store 都呼叫它，不各寫一次：輸入開啟表單時的值與目前輸入的百分比，沒有改動時回傳原值，有改動時回傳捨入後的費率；允許範圍也以捨入後的值判斷。
- 既有的三位小數費率沒有改動時，儲存維持原值，也不算未儲存的變更；只改選訂單來源底下的付款方式時同樣維持原值，每一列記住開啟表單時的費用，不以付款方式的名稱回頭找；新加入的付款方式帶入費用項目的預設費率時，當成新的一筆捨入。規則見 `lookup-management`「Rates saved from the lookup editors keep two percentage decimals」。
- 決策來源：捨入是使用者決定；沿用 `01` 的 Swift 行為，不另外取捨。

### 開工、合併與收尾順序

- 開工條件只有 `10` 的 PR 已開，而且 CI 與獨立審查都通過。
- Kotlin 提交佇列的觀察併入 `12` 的實機確認：期間改過訂單、開團 (含行事曆提醒) 與主檔各至少一筆，寫入次數隨之增加，最後一次修改之後的比對相同，而且每一次比對都沒有不符。合併本 change 之前不必等。
- 收尾依 `kmp-migration-governance`「Each phase closes in a fixed order」的共用 build 規則：`09` 至 `12` 的 PR 都只差「前一個 PR 已合併」時依序合併，版號與 build 號由 `12` 的 PR 改 → 裝置備份 → 從 feature branch 出 `12` 的 build → 使用者在那個 build 確認主檔與開團 → 四個 change 依序 archive (短命分支經 PR 合併)。
- 出 `12` 的 build 前要有裝置備份：`09`、`10` 的寫入仍由 Swift 端的畫面發起，本 change 起由 Kotlin Store 直接寫入帳本，屬於治理規格所說「改變寫入方式的 build」。
- 決策來源：依 `01` 的收尾順序；四個 change 共用一個 build 是使用者的決定 (`09` 的 G8)。

## Implementation Contract

- **寫回**：每組換 Store 後，以該組的寫入操作 (例如類別改名、付款方式更正、費用項目更新、開團改名與刪除、自動收單) 執行後，共用資料庫與 SwiftData 的 checksum 相同。
- **寫入帶基底**：每個改過的函式各有基底相同、不同與已刪除的測試，衝突時資料庫不變而且沒有寫回；刪除開團時以資料庫目前的名稱改寫訂單；開團日期差 1 毫秒視為相同而且存回後不變。Swift 轉接層在內容被改過時以最新內容當基底，項目已不存在時回報寫入失敗。
- **寫入失敗**：每個會寫入的 Store 有「失敗時畫面保持開啟並保留輸入」與「送出後同一輪關閉仍寫入」的測試；關閉後失敗時 Root 顯示一次 alert，有 sheet 時等它關閉；連續兩次失敗只顯示一個。`zh-Hant` 與 `en` 都有字串。
- **回歸**：`SharedWriteThenTCAEditTests` 的四個案例 0 失敗。
- **自動收單只在一處**：`CampaignListStoreTest` 涵蓋第一次讀到開團時收單、跨日的環境事件收單、同一天的環境事件與重新讀取都不收單、手動改回進行中之後回到前景仍是進行中、同一天建立第二份 Store 不再判斷、衝突時略過；Root 的 `CampaignLoadFeature` 測試斷言沒有寫入 (以計數的替身 Service)。
- **父 → 子請求**：詳情蓋住清單時，表單存檔成功送出的提醒請求讓清單 Store 恰好收到一次意圖；清單的 view 沒有出現過時結果相同 (`CampaignRouterTests` 以閉包替身驗證)。
- **開團已不存在**：開啟詳情後由另一條路徑刪除該開團，詳情送出一次要求關閉的輸出，路由移除元素並關閉 Store。
- **每組換 Store**：該組 snapshot 不更新參考圖即通過；被刪 TCA 測試與 Kotlin 測試的對照表 (含併入的無畫面子層)。
- **路由**：`CampaignRouterTests` 涵蓋深連結推入詳情、同一詳情只有一條抵達路徑、呈現佇列的時序。
- **每組套 LeoKit**：只更新該組參考圖；`Guards` 0 失敗；該組檔案從 `VisualTokenScanTests` 的允許清單移除。
- **行為不變**：UI automation 在 iPhone 17 模擬器實測：新增、改名、刪除類別後訂單編輯的類別選項更新；費用項目改名後訂單的費用名稱更新；訂單來源設定；付款方式更正；開團的新增、編輯、結算、刪除與訂單歸屬；從總覽點開團進入詳情；詳情內切換收款狀態後訂單分頁同步；提醒的建立與權限拒絕時的引導 (截圖紀錄)。
- **範圍外**：訂單、`LookupCatalogFeature`、App 最外層的導覽、停止寫回。

## Risks / Trade-offs

- [主檔改名連帶改寫大量訂單時寫回較慢] → 寫回在背景依序執行，使用者操作不等寫回；啟動時序號不相等就立刻對齊 (`09`)。
- [重新載入完成前 TCA 又存一筆] → `09` 的基底比對拒絕過期的訂單，回歸測試涵蓋等與不等重新載入兩種情境。
- [開團與主檔的存檔因為比對太嚴格而誤判衝突] → 基底與內容走同一條換算，日期有 1 毫秒的容許值與往返測試；出 build 前以實際資料的副本在模擬器把每個開團、費用項目、訂單來源與付款方式原樣當內容與基底存回，全部要成功，只輸出筆數，檢查後刪除副本。
- [開團分頁的導覽到 `12` 才離開 TCA] → 路由只剩路徑、呈現佇列與 handle，`CampaignRouterTests` 守住不變式。
- [五組、十個提交讓本 change 很長] → 各組可回退；卡住時以 `/spectra-ingest` 把剩下的組拆到新的 change。

## Migration Plan

- 依「開工、合併與收尾順序」：合併後不單獨出 build，使用者在 `12` 的 build 確認後才 archive。
- 回退：revert 本 change 的 PR；或裝回 2.8.0 (SwiftData 因寫回而完整)。
