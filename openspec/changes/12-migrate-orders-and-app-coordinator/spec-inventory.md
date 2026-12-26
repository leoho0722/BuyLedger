# 規格盤點 (1.3 補做)

以 `08` 至 `12` 的 delta 都套用之後的主規格為準，逐條判斷描述 Swift 端實作方式的需求是否仍成立。共 350 條，分布在 80 份規格：273 條不受影響，71 條改寫，2 條移除，4 條複查後不改；寫條文時另外發現 1 條也要改寫。改寫與移除都寫在本 change 的 delta。

判斷由唯讀的子代理分批查程式碼，需要改的每一條再由另一個子代理核對；改寫的文字由主對話逐條檢查後寫入。「更多」的根畫面 (`MoreView.swift`) 只有前往其他頁面的列，沒有需要載入或保存的狀態，不需要 Store。

## 改寫、移除與複查後不改

| 規格 | 需求 | 處理 | 理由 |
| --- | --- | --- | --- |
| `app-layer-boundaries` | Core and Shared do not reference Feature types | 改寫 | Swift 端已沒有 Repository 與依賴覆寫機制，組裝根改為建立正式實例，測試替身由 UI test harness 供應，因此改用 service、composition root 與 UI test harness 三個現行用詞。兩個情境標題的主詞已不存在，必須改名：舊標題為「A Core repository does not name a feature type」與「The test composition root lives outside Core」，兩者都沒有測試標記引用 |
| `app-layer-boundaries` | A store-bound view only receives its own feature's store | 改寫 | 根介面的列舉補上建立並持有 app coordinator 的視窗最外層，並以「Among the views」排除型別本身、組裝根與 App 進入點；前一句限定為 feature coordinator，因為根導覽版面與寫入失敗通知也從環境讀 app coordinator。`13` 至 15 沒有修改這一條 |
| `app-layer-boundaries` | The iOS app does not depend on TCA | 改寫 | 情境原本要求全文搜尋不到字樣，但守門測試的樣式、案例字串與說明文件仍含該字；改成和守門掃描一致，只看註解與字串以外的 Swift 程式碼。標題不變，既有的測試標記不受影響 |
| `app-localization` | Root navigation titles follow the selected App language | 改寫 | 標題現在由單一解析入口套用所選語言的 locale 解析，正式程式碼已沒有語言 bundle 查找；原句也和同一份規格「Localized text references use resources and a single resolution entry」禁止在 bundle 查找的規定矛盾 |
| `app-localization` | Language selection in Settings | 改寫 | 刪除比照外觀模式 Picker 的句子：設定頁沒有外觀模式設定，system-setting-deference 也禁止這種控制；前一句已規定是 Picker，因此直接刪除，不另加新的規定 |
| `app-localization` | Language preference persistence | 改寫 | SettingsStorage 型別已不存在，語言和其他設定一起以 settings.language 儲存，鍵名與 app-settings 的固定鍵名表一致。`15` 的 delta 也修改這一條，已一併改掉舊名稱 |
| `app-localization` | Date section titles and timestamps follow the injected calendar's time zone | 改寫 | 訂單與開團的標題各用一個格式樣式並採用分組時的時區，編輯頁的時間讀 SwiftUI 環境的時區，「共用一處」與「時間取自注入曆法」都不成立。標題含過時敘述，一併改名 |
| `app-lock` | Locking and unlocking do not drive data loading | 改寫 | 鎖定狀態已改由共用的 session store 持有，不再向 App 根層送請求；失敗的帳本查詢在帳本變更、新訂閱者加入與回到前景時也會再讀，所以改正「只」經兩種途徑的說法 |
| `color-system-foundation` | The app does not force a global tint | 改寫 | 自訂元件的強調色多數已改用 LeoKit 的品牌色，只有圖表等處仍用調色盤；情境標題「Custom components take accent from the palette」會和內容矛盾，而且沒有測試標記引用，所以一起改名 |
| `condition-readability` | Targeted multi-clause conditions use named rule boundaries | 改寫 | flagsChanged、isDirty、isActive 與原本的測試類別都已不符現況，改成描述行為；候選清單之後還會另外排序，所以只說資格規則不改變順序；篩選是否啟用不計搜尋與狀態 |
| `condition-readability` | Refactoring preserves existing behavior | 改寫 | 篩選狀態沒有 isActive 這個屬性，改用行為描述，並寫明只看日期、類別與付款方式，和實際的判斷一致 |
| `control-interaction-feedback` | Custom controls express disabled state visually | 改寫 | App 自訂的按鈕樣式已刪除，停用外觀由 LeoKit 的按鈕樣式負責；App 剩下的照片縮圖樣式不讀停用狀態，只在訂單表單儲存期間停用，所以照現況寫成例外 |
| `control-touch-target` | Tappable controls provide a 44 point minimum hit region | 改寫 | 手工搜尋欄早已刪除並改用系統搜尋，Note 說的「之後的 change 才會替換」已經過時；改寫成現況：系統搜尋自帶清除鈕，sheet 內自製的搜尋列在清除鈕的 label 設最小命中區 |
| `design-system-color-contrast` | Semantic tones expose separate text and graphic colors | 改寫 | 計數徽章元件已不存在，情境改成不指名元件的寫法；舊標題是「Count badge draws text on a filled background」。整條需求由 `13` 移除，這次不提前 |
| `design-system-hygiene` | Design system entry points are enforced by a source scan | 不改 | 條文沒有過時。整理掃描測試的檔案時漏掉列出有效豁免的輸出，改由程式補回；兩條掃描的失敗訊息也補上替代寫法 |
| `financial-formula-parity` | Parity fixtures are recorded from the current Swift implementation | 改寫 | 十個主題有五個已沒有 Swift 實作，錄製只重寫仍有 Swift 實作的主題，其餘直接在 JSON 增減案例並更新案例數。「其他對照檔不變」由錄製只寫入該主題的檔案保證 |
| `financial-formula-parity` | Fixtures express decimal values as canonical decimal strings | 改寫 | 報價、首頁、分析與開團彙總的 Swift 公式已移除，四位小數捨入與浮點數比例現在只有 Kotlin 計算並比對，三句改成不指名 Swift 或兩邊實作。order-summary 的毛利率仍有 Swift 實作，「the margin 0 that the Swift implementation returns」不改 |
| `financial-formula-parity` | Fixture cases cover the boundaries of every subject | 改寫 | 熱力圖改由共用模組計算，忽略 firstWeekday 的是共用的計算，不是 Swift 的畫面值，所以拿掉 Swift；decimal-arithmetic 仍有 Swift 對照，該段不改 |
| `financial-formula-parity` | A fixture subject without a Swift comparison keeps its cases | 改寫 | `campaign-summary` 的客戶順序也依平台排序，但沒有 Swift 測試讀這份對照檔，改為由 Kotlin 在 iosSimulatorArm64 以 iOS 正式的排序比對；只有 `customer-rows` 與 `insights-stats` 另有 Swift 測試。這放寬了原本的要求，見 `decisions.md` |
| `gesture-and-target-affordance` | Filter chips meet the minimum hit region through a shared component | 改寫 | 自製的單一 chip 元件已不存在，改寫成現在的兩種共用元件 (狀態與日期用 LeoKit chip，三個觸發鈕共用標籤與整列寬按鈕樣式)，拿掉不成立的膠囊形命中範圍，並刪除只比較舊外觀的情境 |
| `honest-state-feedback` | Load failure is surfaced with a reason and a recovery path | 改寫 | 總覽與分析的失敗狀態不帶底層錯誤文字，一律顯示固定的訂單讀取失敗訊息；共用的訂單狀態已改為各 Store 訂閱同一個訂單查詢，而且清單是切到訂單分頁時才回到載入中，所以改寫三句，情境標題不變 |
| `honest-state-feedback` | Total data-layer failure is surfaced at launch rather than silently absorbed | 改寫 | 切換後 SwiftData 打不開時照常顯示主內容，和原文「退回記憶體容器就阻擋」相反；把 SwiftData 為主與共用資料庫為主的阻擋方式分開寫，因為只有前者的畫面要求不要輸入資料 |
| `interface-consistency` | Status colors match the meaning of the status | 改寫 | 已採購現在對應品牌色調，色調中沒有 informational；「six values」雖然和 LeoKit 的列舉數量相同，但其中一個是未讀數量用的，訂單狀態只用五個，所以刪掉數字避免誤導 |
| `keyboard-dismissal-paths` | Keyboard dismissal does not intercept touches globally | 改寫 | 原文說兩個情境各有回歸測試，但專案裡已經沒有；另外開啟選擇器、儲存或關閉表單、移除聚焦的欄位時 iOS 會刻意清除焦點，情境要排除這些控制項。措辭比照 15 的「clear the focus by their own action」。15 的 delta 也修改這一條，仍保留舊的測試句，情境也只排除 Android 的控制項，套用後要一起更新，否則 15 會把這次的修正蓋掉 |
| `kmp-migration-governance` | Each phase starts only after its entry gate is met | 不改 | 這句說的是目的：移除 TCA 正是讓它成立，條件本身沒有變 |
| `kmp-shared-module` | Domain values and formulas live in separate modules | 改寫 | 介面摘要已匯出 `:core-model` 的八個列舉，都和 App 型別同名，`swift-export-interop` 也允許；只保留「帶小數的型別不可匯出、也不可被提到」的限制 |
| `kmp-shared-module` | Shared formulas take calendar and time zone as input | 改寫 | Swift 的熱力圖公式已移除，原句以「Swift 對應實作」為條件已無從判斷；直接寫明熱力圖固定從週一開始，`:domain` 中固定每週第一天的公式只有這一個，註解也已寫明 |
| `leokit-adoption` | Each feature moves to the shared store before it adopts LeoKit | 移除 | 條文只約束 Phase 4 各 feature 遷移時的提交切法，09 至 12 都已完成，不再有對象；11 與 12 實際上在同一個提交換 Store、套 LeoKit 並更新基準圖。移除時要一併刪去 leokit-adoption 的 Purpose 裡「每個 feature 的兩步驟改寫」，14 與 15 的 delta Purpose 也有同一句；12 的偏離已記在 D18 與 D85，11 的偏離還要補記 |
| `leokit-adoption` | Components without a LeoKit counterpart use LeoKit tokens | 改寫 | 圖表與照片元件在畫面套用 LeoKit 之後仍用 App 設計系統的調色盤與 token，改寫第一句並更名；補上照片縮圖刪除鈕的白與黑，以及熱度圖色階的具名資源 |
| `lookup-management` | Payment method editing via the editor sheet | 改寫 | 寫入成功後管理畫面只收到成功，不再用寫入結果替換記憶體中的訂單，改由各畫面在寫入後重新讀取；開著的訂單表單只更新選項，保留使用者的輸入 |
| `navigation-path-integrity` | Order filtering preserves only a matching destination | 改寫 | 日期脈絡只剩清單的共用 Store 一份，不論由什麼觸發，都只收合這次才被排除的詳情，所以刪除原本的例外並改寫情境 (舊情境標題：A list-initiated date update waits for the next filter update，沒有測試標記引用)。範例表內容不變，移到篩選的情境之下；三筆 edit 要依序套用 |
| `option-picker` | Add-option flows are preserved across platforms | 改寫 | 以名稱 sheet 新增的方式已不存在，刪除該分支與它的情境；付款方式送出後關閉編輯頁並回到選擇器。句子沿用 `15` 的 iOS 寫法。沒有新增處理時不顯示新增鍵，刪去維持 alert 的那一句，`15` 的 delta 也一併刪除 |
| `order-campaign-assignment` | The order editor selects from existing campaigns only | 改寫 | 入口不再提供開團清單，改由表單的共用 Store 讀取開團，每次讀到時才判斷自動結單；原句也和 order-editor-options 的「SHALL NOT supply option lists of its own」矛盾。補上還沒讀到與讀不到開團時的現況：合併的多選清單沒有未歸團這一列，所以寫成只列出表單已帶的開團；讀不到開團的狀態目前沒有測試 |
| `order-category-assignment` | Renaming a category cascades into order category lists | 改寫 | App 不再同時改寫記憶體裡的訂單：類別與訂單在同一個交易寫入，畫面由寫入後的讀取更新 |
| `order-category-filter` | Category filter is presented as a trigger button with a searchable picker sheet | 改寫 | 觸發鈕改用 LeoKit 的 tonal 與 secondary 按鈕樣式，外形是圓角矩形而不是膠囊，輔助使用字級時不顯示標籤圖示；情境用到的 active 與 inactive 樣式名稱保留並對應到這兩種樣式 |
| `order-category-filter` | Category options are grouped by campaign activity | 改寫 | 分組改由共用模組計算，原文點名的 Swift 方法只剩對照測試呼叫；行為沒有改變，只更正規則的簽章 |
| `order-editor-options` | The order editor receives its option lists when it is created | 改寫 | App 沒有從開團新增訂單的入口，正式程式碼建立新訂單時都不預選開團；這個入口是 `12` 的 delta 多寫的，移除後入口清單才符合現況 |
| `order-merge` | Saving a merged draft commits atomically | 不改 | 訂單清單的 Store 持有全部訂單，合併是一次寫入，失敗以可關閉的提示顯示，三點都和條文一致 |
| `order-payment-receipt-status` | Every order carries a payment receipt status | 改寫 | 保留的 schema 版本都已有收款狀態欄位，遷移與匯入共用資料庫時沿用原本的值，不會改成待收款；只有新訂單預設為待收款 |
| `order-photo-attachments` | Imported photos are normalized before storage | 改寫 | 匯入改為回傳暫存檔，多了寫檔失敗這種略過的情況；舊的失敗張數在下一批完成時才換掉，不在開始時歸零。情境標題都沒有改，既有標記不受影響 |
| `order-photo-attachments` | Photos persist with the order | 改寫 | 表單開啟前就和訂單一起讀到照片的雜湊與大小，沒有整組照片的載入狀態，也不停用加入與移除；是否寫入照片由目前與開啟時的照片清單是否不同決定，讀不到的照片仍可移除 |
| `order-photo-attachments` | Existing stores migrate with empty photo lists | 移除 | 保留的 V16 至 V19 都已有照片欄位，「由前一版新增照片欄位、每筆訂單沒有照片」的遷移不存在；資料保留由 schema-migration-plan 的需求規定 |
| `order-photo-attachments` | View attached photos full screen | 改寫 | 檢視器是推入訂單表單的導覽堆疊，用返回鍵離開，不是另一個 sheet，也沒有關閉鈕；文字沿用 `15` 的 iOS 部分，不提前寫 Android |
| `order-reconciliation-status` | Selecting and adding a reconciliation status during order editing | 改寫 | 新增對帳狀態現在以 alert 輸入名稱，中等高度的 sheet 已不存在，情境跟著改名 |
| `order-row-summary` | Optional charged-amount trailing variant | 改寫 | 右欄變體是必填、沒有預設值，狀態改以標記呈現，合併候選清單也不顯示日期。需求標題從「Optional charged-amount trailing variant」改名，寫進 delta 時要列在 RENAMED；情境舊標題「Default variant unchanged」改成「Status variant」，OrderListViewStateTests.swift 的標記「order-row-summary / Default variant unchanged」要一起改 |
| `order-write-integrity` | Concurrent writes to the same entity are serialized through one database | 改寫 | OrderPersistenceError 已不存在，實際型別是 OrderError；舊名稱就在 `12` 自己的 delta 裡，要直接改那份檔案，`13` 之後會把整個範例換成 OrderRepository.createOrder |
| `order-write-integrity` | A failed write leaves nothing behind for later writes | 改寫 | 範例表的 renameOrderCampaign 已不存在，改寫訂單開團名稱的操作現在是 CampaignService.renameCampaign，在同一次寫入裡完成 |
| `persistence-error-contract` | Domain persistence errors preserve semantic failures | 改寫 | OrderService 只重做已提交的寫入，不比對內容，也不丟三種衝突錯誤。兩個衝突情境保留，改以 OrderRepository 描述，和 `13` 的寫法相同 |
| `persistence-error-contract` | Currency metadata preserves cache and API error categories | 改寫 | App 只讀寫共用資料庫的幣別快取，原文的二選一與 SwiftData 失敗範例都過時。`13` 的 delta 對同一條已有現在就成立的句子，所以四處都照它的寫法；只有 Preview 仍用 SwiftData 的快取。範例內容和已標記的 CurrencyMetadataServiceSaveFailureTests 相符 |
| `persistence-error-contract` | Persistence boundaries use complete typed throws contracts | 改寫 | OrderPersistenceError 已不存在，OrderService 的簽名只有 PersistenceError 與 OrderError 兩種；`13` 改寫成只有 PersistenceError 的讀取元件，那時才成立，沒有提前採用 |
| `persistence-error-contract` | Store quarantine uses a separate typed recovery error | 改寫 | 搬移資料庫檔案失敗時，畫面顯示的說明會先寫檔名再接來源錯誤的說明，已標記的 MigrationLaunchPreparerTests 也是這樣預期；另外兩種失敗仍只有來源錯誤的說明 |
| `persistence-error-contract` | Typed error conversion preserves existing data safety behavior | 改寫 | PaymentMethodService 已不存在，付款方式編輯在 LookupService；`13` 會把這個範例換成幣別快取，那時才需要改 |
| `primary-store-switch` | The primary store is fixed by a build constant | 改寫 | 訂單、開團與主檔的 Service 只剩 SwiftData 實作，只供寫回與比對使用，和原句相反，所以主詞改成帳本畫面與幣別主檔服務 |
| `primary-store-switch` | A shared database that cannot be opened blocks the normal interface | 改寫 | 阻擋畫面的 7 則說明都不再提到共用資料庫，改說存放最新資料的檔案或最新的資料，並以補充說明寫明原本的檔案會保留，所以改寫本文與截斷檔案情境的 THEN，標題不變。`13` 的同名需求也一併改掉 |
| `primary-store-switch` | Every ledger write passes through one ledger writer | 改寫 | 正式程式的 Swift Service 已不寫共用資料庫，寫入都由共用模組提出。兩個情境改成兩個呼叫端，因為測試的兩條路徑呼叫同一組共用入口，標題有測試標記所以不變。`13` 的對應情境寫 from different shared stores，現有測試不是由共用 Store 送出，所以沒有照用 |
| `shadow-dual-write` | Divergence is detected per write and by a daily checksum comparison | 改寫 | 主檔寫入後只比對結果代碼，已經沒有受影響訂單的比對；目前唯一重新排序的是沒有順序的提醒連結，依開團編號排序，所以改寫例外句 |
| `shadow-dual-write` | A mismatch rebuilds the shared database from SwiftData | 不改 | `primary-store-switch` 已經規定這些句子在共用資料庫為主的版本怎麼解讀，沒有矛盾 |
| `shared-presentation-store` | Store outputs are kept until they are taken | 改寫 | 實際順序是取走輸出、關閉 Store、再由 Coordinator 處理，原情境寫成處理之後才關閉，也和同一份規格由 `12` 修改的溝通管道需求矛盾。情境標題有測試標記，保持不變 |
| `shared-presentation-store` | Swift reaches a shared store only through a non-generic facade | 改寫 | 有 25 個畫面檔案直接收宿主，原句的只依賴值型別與 send 不成立；只有綁定 Store 的文字與數字輸入欄一定要用宿主，其他需要綁定的畫面可以選用。「不建立資料庫」沒有放進本文：根畫面的 Preview 會建立幣別快取用的記憶體資料庫，客戶頁的情境仍保留這項要求 |
| `shared-presentation-store` | A shared store lives as long as the element that presents it | 改寫 | 元素改由 Coordinator 持有與移除，父層狀態與狀態副本已不存在。本文補上現有的兩個例外：App 層級的 session store 沒有對應的導覽元素，總覽在其他分頁顯示時仍持續觀察以更新訂單徽章。三個情境標題都有測試標記，保持不變 |
| `shared-presentation-store` | Resident shared stores exist only while the ledger is ready | 改寫 | root state 已不存在，常駐 Store 是每個視窗一份，依共用 session 的啟動階段建立，較晚開啟的視窗也會建立自己的一份，視窗關閉時關閉。最後一句的 gate 失去前文，一併寫明是遷移引擎的關卡與由它推得的階段。情境標題不變 |
| `sheet-nested-presentation` | Preserve top-level single-sheet picker presentation | 改寫 | 共用選項選擇器只剩報價四處與匯率一處以 sheet 呈現，設定頁改為推入，訂單篩選不用這個元件；舊情境標題「Main-interface pickers are unchanged」包含設定頁，而且「unchanged」已沒有比較對象，所以改名，並為設定頁的推入行為補一個情境 |
| `sheet-nested-presentation` | Present media viewers as full-screen modals | 改寫 | 照片檢視器已改為推入訂單表單的導覽堆疊，沒有全螢幕 modal 也沒有關閉鍵；`15` 以同名需求 MODIFIED，所以保留需求名稱不移除，文字逐句採用 15 的 iOS 部分；舊情境標題「Photo viewer opens as a full-screen cover」與現況相反，改用 15 的標題。這份規格的 Purpose 也一併改寫 |
| `swift-export-interop` | Swift-facing APIs carry no generic type parameters | 改寫 | 共用 Store 的型別參數是狀態、意圖與輸出，沒有 Action 與 Dependencies，依賴由 reducer 的建構子傳入；只改 WHEN，其餘仍成立 |
| `swift-export-interop` | Long-lived shared work ends through an explicit call | 改寫 | Store 由 Coordinator 在移除元素、資料不能使用或視窗關閉時關閉，持有單一 Store 的型別在釋放時關閉只是保底。範圍限定為 Coordinator 的元素持有的物件，因為 App 層級的啟動 Store 活到 App 結束。舊的情境標題會誤指切換分頁或被蓋住的畫面，那時 Store 不關閉，所以改名 |
| `swift-export-interop` | Values from shared calls update UI state on the main actor | 改寫 | 串流的元素現在只當成通知，畫面的值一律由重讀目前狀態得到，而且對映結果相等時不指派；原句的「把元素指派給屬性」和現況與 shared-presentation-store 相反 |
| `system-component-preference` | Replaced components restore the behaviors their hand-built versions lacked | 改寫 | 全 App 唯一的系統搜尋欄設定為常駐顯示，不會隨捲動收合；採用 `15` iOS 情境的同一句 |
| `system-component-preference` | Deliberately retained hand-built structures provide the behaviors they forgo | 改寫 | 訂單清單已是系統 List，同一張卡片的列也會延後建立，卡片完整是因為每一列依位置畫出自己那一段；只改理由，結果不變。查證時另外發現程式的缺陷：相鄰兩列的交界處，卡片左右外框各內縮約 1.3 pt，要修程式，不是改規格 |
| `test-guard-effectiveness` | Editor form snapshots exclude system date pickers and compare one reference image | 改寫 | 補上深色與最大字級的快照會合併多個區段，以及對照表漏列的其他成本區段；開團與原始訂單區段在一般外觀不只一張，所以寫成至少一張 |
| `ui-test-element-identity` | Identifiers for dynamic collections | 改寫 | 照片縮圖的 identifier 實際是 orderEdit.photoThumbnail.index.N，條文的例子多拆了一段 |
| `ui-test-element-identity` | Identifier coverage categories | 改寫 | 只有含輸入框的 alert 與名稱編輯表單的捨棄確認在按鈕掛了 identifier，讀取指示也只有六個畫面有，改成實際的範圍。訂單來源費用列的刪除鈕與部分合併列沒有 identifier，屬於既有的落差 |
| `ui-test-element-identity` | Accessibility identifier is the sole locator for UI tests | 改寫 | 和「Identifier coverage categories」一起改，否則兩條對 alert 按鈕的要求互相矛盾 (寫條文時另外發現) |
| `ui-test-launch-harness` | UI test mode activation | 改寫 | 正式版沒有恆為 false 的編譯期常數，啟用判斷與測試程式都只在除錯版編譯，所以改寫成可觀察的結果：帶不帶啟動參數行為都相同 |
| `ui-test-launch-harness` | Deterministic data seeding by profile | 改寫 | 種子預設直接寫進共用資料庫，只有指定遷移情境時才寫進 UI 測試的 SwiftData，而且檔案式資料庫已有上次的資料時不會重新放種子 |
| `ui-test-launch-harness` | Test isolation between launches | 改寫 | 檔案式的 UI 測試資料庫會保留上次啟動的資料，只有記憶體模式每次都從種子開始；另外補上中止切換的情境也會清掉遷移檔案 |
| `ui-test-launch-harness` | Environment injection for time, locale, and identifiers | 改寫 | 新訂單、商品與開團的編號由共用程式隨機產生，UI 測試模式沒有替換，只有 Swift 端產生的編號是固定的 |
| `ui-test-launch-harness` | External dependency doubles in UI test mode | 改寫 | 新增照片一律由表單開啟系統照片選擇器，替身只取代選完之後的讀取與暫存；情境標題原為 Photo import does not present the system picker，與實際行為相反，所以一起改名 |
| `ui-test-support-layer` | Page object contract | 改寫 | 進入點是 Page Object 的實例方法而不是 static，而且訂單、客戶等目的地還在載入中時就會返回，所以拿掉 static 並補上載入中狀態；訂單與客戶的根 identifier 在載入中就已存在，只等它不足以確定內容出現，因此補上「and for that content」；情境標題不變，13、14、15 都沒有修改這條需求。規則檔 `ios-ui-tests.md` 列的就緒狀態同樣補上載入中 |

## 不受影響

| 規格 | 需求 | 判斷的依據 |
| --- | --- | --- |
| `adaptive-layout` | Root navigation uses one adaptive set of destinations | 仍用系統自適應分頁容器與初始分頁列偏好 |
| `adaptive-layout` | Each feature adapts to its own available region | 訂單、開團與更多仍各自擁有系統分欄導覽 |
| `ai-order-summary` | AI summary entry point gated by setting | useAiSummary 仍是儲存的設定鍵，入口依它開啟摘要或提示 |
| `ai-order-summary` | Streaming Markdown summary sheet | 仍經 LKAIKit 串流，30 秒上限改由共用 reducer 控制，條文沒有指定位置 |
| `ai-order-summary` | AI summary setting and model configuration | 儲存鍵沒有改名，模型選單只在 Debug 出現，也沒有供應商選單 |
| `ai-order-summary` | Failure handling shows empty/error state without fake data | chat client 的錯誤對應和條文的表格逐項相符 |
| `ai-order-summary` | AI summary provider is a configured value with a single extension point | 供應商清單、預設模型、候選模型與 client 建立處都符合，12 已改成 store 或 view |
| `analytics-trend-comparison` | Trend comparison expresses improvement consistently | 分母取上期絕對值；總覽以帶正負號的 Decimal 顯示，走勢卡取絕對值 |
| `analytics-trend-comparison` | Overview and insights figures follow a recorded current date | 只有組裝點讀取系統時間與曆法，畫面使用 Store 記錄的日期 |
| `api-key-handling` | Credentials travel in headers, not in the URL | 規則不綁定 Swift 型別，專案文件記載金鑰只放標頭 |
| `api-key-handling` | Credentials never reach logs, messages, or diagnostics | 規則不綁定實作，專案規則仍禁止把網址、標頭與設定值寫進訊息 |
| `api-key-handling` | An embedded credential is recorded as an accepted risk with its precondition | 接受的風險、前提、失效後的作法與撤換程序都還在文件中 |
| `app-layer-boundaries` | Shared-layer membership has explicit criteria | Shared 的歸屬條件與目前的元件配置一致 |
| `app-layer-boundaries` | The layering direction is enforced by a source scan | 掃描仍在單元測試內，只掃 Core 與 Shared，略過註解與字串 |
| `app-layer-boundaries` | The design system does not reference domain types or shared presentation code | 設計系統沒有引用領域型別與共用模組，狀態配色在訂單功能內 |
| `app-layer-boundaries` | Features reach storage and the network only through services | 12 已改寫，Feature 只經 Service 存取儲存與網路 |
| `app-layer-boundaries` | A feature-owned service is used only by its feature | 12 已改寫，擁有權表與掃描測試一致 |
| `app-layer-boundaries` | Swift code receives its dependencies through initializers | 相依物件都經初始化參數傳入，組裝根與掃描規則與條文一致 |
| `app-localization` | Supported App languages | 語言仍只有正體中文與英文，由 AppLanguage 定義 |
| `app-localization` | Locale-aware presentation follows App language | 根畫面仍把 App 語言的 locale 注入環境，格式化跟著環境走 |
| `app-localization` | Prohibition of string concatenation in localized interfaces | 仍以 String Catalog 的完整格式字串組句，守門測試也還在 |
| `app-localization` | Positional parameter specifiers for multi-variable strings | 規範對象是 String Catalog，不受 TCA 移除影響 |
| `app-localization` | Plural variations handled by String Catalog substitutions | Swift 端沒有以數量等於 1 自行切換單複數的寫法 |
| `app-localization` | Verbatim preservation for user data and external content | 使用者資料仍以 Text(verbatim:) 顯示，未歸團等固定文字才走本地化 |
| `app-localization` | String Catalog extraction state matches source references | 目錄狀態與引用一致，並有守門測試檢查 |
| `app-localization` | Localized text references use resources and a single resolution entry | 文字參照用 LocalizedStringResource，解析只經過 AppLanguage.resolve |
| `app-localization` | Percentages in localized text are formatted in code | 百分比仍在程式端格式化後代入，沒有改變 |
| `app-lock` | One setting controls both locking and authentication | 鎖定畫面仍在主內容內切換，沒有另外的視窗層遮罩 |
| `app-lock` | Authentication is delegated to the system | 仍由系統驗證，App 沒有自建密碼 |
| `app-settings` | A setting that was never written reads as its documented default | 描述不綁定實作，預設值由設定讀取端提供 |
| `app-settings` | Stored preference keys survive code renames | 七個儲存鍵與規格表一致，Swift 與共用模組兩邊相同 |
| `app-settings` | Settings are available from the first frame | 12 的修改已描述啟動時先讀一次偏好的作法 |
| `app-settings` | Settings writes preserve the order of edits | 逐次寫入依序執行，離開畫面不丟棄，與描述一致 |
| `assistive-announcement-hygiene` | Decorative indicators are excluded from announcements | 裝飾用圖示仍以 accessibilityHidden 排除 |
| `assistive-announcement-hygiene` | Selection state is expressed through the standard trait | 原始碼掃描守門仍在，做法和描述一致 |
| `assistive-element-grouping` | Composite rows are announced as a single unit | 訂單列、開團列與指標卡都以合併子元素的方式成為單一朗讀單位 |
| `assistive-element-grouping` | Decorative and duplicated elements are excluded | 頭像由呼叫端指定是否為裝飾，指標卡的色點不朗讀 |
| `backend-ai-service` | The provider key leaves the backend only sealed to the requesting app instance | App 端開啟密封內容的程式與測試還不在這個版本，情境描述的是之後的實作，不受 09 至 12 影響 |
| `backend-api-access` | Published routes stay compatible with released apps | 契約樣本變動時仍會執行後端檢查與 iOS 單元測試；App 端的讀取還沒實作，不受 09 至 12 影響 |
| `campaign-analytics-surfaces` | Selecting a campaign navigates to its detail | 導覽由 AppCoordinator 處理開團明細與全部開團，和描述一致 |
| `campaign-analytics-surfaces` | Insights analysis range is owned by feature state and persists | 分析範圍存在共用 Store，Coordinator 保留同一個 Store |
| `campaign-analytics-surfaces` | Order and campaign data are loaded when the app launches | 資料可用時由 AppCoordinator 開啟總覽、訂單、開團與分析的 Store |
| `campaign-calendar-reminder` | Order-reminder as an all-day event at a user-chosen date and time | 曆法仍由注入提供，沒有直接讀取系統目前曆法 |
| `campaign-calendar-reminder` | Campaign-to-event link with timestamp is stored apart from the campaign | 連結仍存在獨立資料表，寫回也分開重放，開團型別沒有提醒欄位 |
| `campaign-management` | Automatic transition from ongoing to closed at the close date | 11 已改寫，自動結單使用注入的時間與曆法 |
| `campaign-management` | Campaign list groups campaigns by open date with selectable granularity | 12 已改寫，分組結果與日期由共用 Store 提供 |
| `campaign-management` | Campaign detail unpaid-only view filter persists across navigation | 12 已改寫，篩選由開團分頁的 Coordinator 保存 |
| `campaign-write-ordering` | Campaign write paths update presented state only after persistence resolves | 寫入移到 Kotlin Store，仍是資料庫變更後才更新畫面，沒有先行修改 |
| `campaign-write-ordering` | Campaign write failures are visible to the user | 11 與 12 的 delta 已改成表單內說明與關閉後才出現的對話框，和程式一致 |
| `campaign-write-ordering` | Deleting a campaign removes every trace of it | 刪除開團、訂單上的名稱與提醒在同一筆交易，之後才移除行事曆事件 |
| `campaign-write-ordering` | Duplicate-name rejection stays ahead of any write | Kotlin 儲存時先檢查重名再寫入，提醒只在成功後送出 |
| `chart-accessibility` | Chart data points are announced with name and value | 長條圖與圈狀圖的每個標記都有名稱與數值的無障礙文字 |
| `chart-accessibility` | Donut segments carry category identity through the chart framework | 圈狀圖仍以類別維度配色，並以色階對應原本的顏色 |
| `chart-accessibility` | Every chart provides a summary for assistive technology | 仍是三個圖表元件，各自提供摘要，走勢圖沒有摘要時隱藏 |
| `chart-accessibility` | Charts expose a native chart description for structured navigation | 三個圖表元件都提供系統的圖表描述，含座標軸與資料序列 |
| `ci-guardrails` | Unstable suites are excluded until continuous integration is trusted | CI 略過清單和現有的快照與效能測試類別一致 |
| `ci-guardrails` | Test plans pin locale and expose coverage | 三個測試計畫的語系、地區與覆蓋率設定仍符合描述 |
| `color-system-foundation` | Semantic and system colors are obtained through system APIs | 系統色只在一處取得，成本結構的色調對照與規格表一致 |
| `color-system-foundation` | Visual hierarchy is not expressed by reducing opacity of text | 主視覺卡片的文字都是不透明白色 |
| `control-interaction-feedback` | Custom tappable elements provide press feedback | 照片縮圖仍是 Button 並有按下狀態，沒有以點擊手勢代替按鈕 |
| `control-interaction-feedback` | Destructive actions are expressed through button role | 刪除類動作仍用 role: .destructive，沒有自訂的破壞性樣式 |
| `customer-summary` | Customers screen aggregates orders into per-customer summaries | 彙總由共用 Store 計算，頭像元件仍由姓名取首字，敘述成立 |
| `design-system-color-contrast` | Informational text meets the 4.5:1 contrast floor | 次要文字只用 blSecondaryLabel 或 LKColor，沒有系統次要色，也只有一處定義 |
| `design-system-color-contrast` | Tone colors are defined as named asset catalog resources | 六種色調各四個具名資源都在，程式碼以名稱取用 |
| `design-system-color-contrast` | Avatar initials remain legible across all generated hues | 09 已改成條件式寫法，LKAvatar 的描述與現況相符 |
| `design-system-color-contrast` | Heatmap cells use discrete depth levels with paired colors | 熱力圖仍用五個固定級數，底色與數字成對取自資源 |
| `design-system-color-contrast` | Tertiary label color is reserved for non-informational text | App 已沒有使用第三級標籤色，圖表軸標籤用次要標籤色，限制仍成立 |
| `design-system-hygiene` | Dimensions shared across files derive from a single source | 頭像縮排、金額格式、幣別名稱與語言判斷都只有一個定義 |
| `design-system-hygiene` | Component padding and indicators scale with text size | 條文未指定型別仍成立；畫面改用 LKBadge，其內部縮放未能在本次範圍內確認 |
| `design-system-hygiene` | Ineffective and unreferenced code is removed | 規則仍適用，情境列出的元件與字距都不存在；另有待清理的無引用元件 |
| `design-system-hygiene` | The same capability is not maintained twice for different size classes | 兩種寬度的訂單清單共用相同的列、背景、篩選與失敗元件 |
| `dynamic-type-adaptation` | Layouts change structure at accessibility text sizes | 畫面仍依是否為輔助使用字級改變排列 |
| `dynamic-type-adaptation` | Text scaling is not cancelled by shrink-to-fit | 10 已改寫，單行金額在輔助使用字級最多縮到一半 |
| `dynamic-type-adaptation` | Fixed point dimensions scale with text size | 09 已改寫，熱度圖與圓環圖隨字級縮放，裝飾用頭像固定大小 |
| `financial-formula-parity` | The Swift implementation is verified against the committed fixtures | 需求以「仍有 Swift 實作的主題」為條件，剩下的 Swift 主題仍照此比對 |
| `financial-formula-parity` | Kotlin decimal arithmetic follows one mode aligned with Swift Decimal | Swift 的捨入型別與錄製基準仍在，描述與程式碼一致 |
| `financial-formula-parity` | Name ordering in shared formulas is supplied by the platform | iOS 仍以 localizedStandardCompare 排序，Kotlin 端呼叫同一個系統 API |
| `financial-formula-parity` | Shared formulas compare names by canonical equivalence | 描述的是 Swift String 的比較語意，Kotlin 以 nameKey 對齊，仍成立 |
| `financial-formula-parity` | Order mutation and fee editing rules have recorded fixtures | 兩個主題的 Swift 實作與對照測試都還在 |
| `financial-formula-parity` | A fixture outlives the Swift implementation of its subject | dashboard-stats 的 Swift 主題已刪，對照檔與 Kotlin 比對保留，符合描述 |
| `honest-state-feedback` | Controls without backing behavior are not presented | 設定狀態、快照與儲存都沒有提醒開關的欄位 |
| `interface-consistency` | Empty states center within their visible area | 客戶清單符合；訂單清單未做垂直置中，屬遷移前就有的程式落差，需實測 |
| `interface-consistency` | Dismissal is not placed in the primary action position | 照片檢視器以導覽堆疊的返回鍵離開，沒有另外的關閉鍵 |
| `irreversible-action-safeguard` | Irreversible state transitions require confirmation | 結清開團仍先顯示不可復原的確認 |
| `irreversible-action-safeguard` | Sheets holding uncommitted changes resist accidental dismissal | 篩選面板有未套用變更時擋下拖曳關閉並詢問捨棄 |
| `irreversible-action-safeguard` | Multi-selection pickers offer a way out that is not completion | 獨立呈現時有取消，嵌入時不重複提供 |
| `keyboard-dismissal-paths` | Every keyboard type has an identifiable dismissal path | return 鍵、數字鍵盤工具列與捲動三條路徑都在，搜尋欄仍由系統提供收合 |
| `keyboard-dismissal-paths` | Dismissal clears the focus state | 完成鍵把焦點設為空值，焦點由宿主持有，畫面關閉後隨 Store 一起釋放 |
| `keyboard-dismissal-paths` | Focus state placement follows the existing project convention | 12 的 delta 已改成由平台宿主持有焦點，共用 Store 沒有焦點相關的狀態或意圖 |
| `kmp-migration-governance` | A device backup precedes every build that changes the data flow | 備份涵蓋的 SwiftData store、共用資料庫、狀態檔與照片目錄，名稱都和現況一致 |
| `kmp-migration-governance` | The legacy store audit reads only a backup copy and reports no personal content | 稽核腳本仍在，拒絕讀取 App 容器路徑且只輸出彙總，測試也還在 |
| `kmp-migration-governance` | The upload script enforces where a build comes from | 上傳腳本仍檢查來源分支、shared 與 tag，和描述一致 |
| `kmp-shared-module` | Every iOS build embeds the Swift Export output of the shared build | Xcode 建置階段與嵌入腳本仍照需求運作 |
| `kmp-shared-module` | Swift reaches the dependency container only through non-generic entry functions | Swift 只呼叫 initKoin 與非泛型入口，沒有直接使用容器 |
| `kmp-shared-module` | The Kotlin decimal normalisation matches the Swift conversion | Swift 的小數轉換與兩邊共用樣本的測試都還在 |
| `kmp-shared-module` | Dependency graphs are verified before they run | 依賴圖由 Kotlin 與 iOS 模擬器測試檢查，敘述仍正確 |
| `kmp-shared-module` | Only the bridge module is visible to Swift | 12 的 delta 已改成各模組各自匯出，和介面摘要一致 |
| `kmp-shared-module` | Debug-only shared declarations never reach a Release build | 嵌入腳本仍依建置組態決定是否匯出除錯用宣告並檢查結果 |
| `kmp-shared-module` | Platform implementations are supplied when a container is created | 平台實作在建立容器時傳入，寫回掛勾在資料庫開啟後接上，和需求一致 |
| `ledger-dataset-checksum` | The dataset checksum is the SHA-256 of a canonical serialization | Swift 的校驗實作與排除欄位仍符合描述 |
| `ledger-dataset-checksum` | Serialized keys match the stored attributes | 守門測試仍從 SwiftData schema 讀欄位來核對 |
| `ledger-dataset-checksum` | Every implementation reproduces the golden vectors | Swift 與 Kotlin 都仍比對同一份基準檔 |
| `ledger-read-order` | Orders and campaigns with equal dates are read in identifier order | 共用模組與 SwiftData 兩邊的讀取都依日期再依編號位元組排序，敘述仍成立 |
| `legacy-store-import` | The import reads the legacy store without modifying it | 匯出器只用唯讀交易讀 SwiftData，照片逐筆寫進暫存目錄，和條文一致 |
| `legacy-store-import` | The import starts only when its preconditions hold | 前置條件檢查與可用空間門檻都還在，啟動改由 AppSession 送要求給遷移引擎 |
| `legacy-store-import` | A verified cold backup precedes the first import | 冷備份、完整性檢查與保留份數的程式都還在，12 沒有改動 |
| `legacy-store-import` | Anomalies are recorded and handled by fixed rules | 掃描規則與會中止匯入的代碼都和條文一致 |
| `legacy-store-import` | The import completes only when both checksums match | 匯出端算 checksum，交給共用資料庫比對後才標記完成 |
| `legacy-store-import` | An interrupted import starts over and stops retrying after repeated failures | 計次、清除未完成的匯入與使用者重試都還在遷移引擎的工作裡 |
| `legacy-store-import` | The primary-store marker is kept outside the shared database | 狀態檔仍在資料庫之外，以原子寫入保存，遺失時會記錄 |
| `legacy-store-import` | The shared database is cleared or moved aside only through one entry point | 清空與移開共用資料庫仍只經過 LedgerPreparer |
| `legacy-store-import` | Migration operations run one at a time through a migration engine | 引擎仍一次執行一件，啟動與狀態頁都只經 MigrationService 送要求 |
| `leokit-adoption` | iOS consumes LeoKit as a pinned remote package | 專案檔與 Package.resolved 都釘在 0.3.0，網址和條文相同 |
| `leokit-adoption` | Screens take visual values only from tokens | 12 的 delta 已更新，掃描涵蓋全部 Features，沒有例外清單，找不到檔案會失敗 |
| `lookup-management` | Platform-adaptive lookup management presentation | 主檔管理仍用原生清單、滑動操作與長按選單 |
| `lookup-management` | Lookup item management operations are preserved across platforms | 11 已改寫，管理操作改由共用 Store 處理，行為相符 |
| `lookup-management` | Reconciliation status is a managed lookup kind | 對帳狀態仍是受管理的主檔種類，共用同一組管理畫面 |
| `lookup-management` | Lookup data has a single source shared by every consumer | 12 已改寫，主檔只由共用資料模組寫入，各畫面讀同一份查詢 |
| `lookup-management` | Adding a lookup kind is a compile-time obligation | 12 已改寫，新增種類時未處理的分支會編譯失敗 |
| `lookup-management` | Payment method classification lookup tolerates duplicate names | 12 已改寫，名稱重複時取第一筆，不會中止 |
| `material-and-bar-treatment` | Bars are not imitated with opaque backgrounds | 訂單詳情的標題與操作由系統導覽列與工具列呈現 |
| `material-and-bar-treatment` | Materials are not imitated with translucent color values | 色盤沒有模仿材質的半透明顏色 |
| `migration-diagnostics` | The settings screen offers a migration status screen | 設定頁最後一列仍是資料遷移入口，讀取計數時不會開啟共用資料庫 |
| `migration-diagnostics` | Migration issues are shown without personal content | 問題列只顯示說明、欄位、實體與識別碼 |
| `migration-diagnostics` | The user can start a new check after automatic retries stop | 重新檢查與阻擋畫面期間改走重試的行為一致 |
| `migration-diagnostics` | The status screen shows the shadow period | 狀態頁仍顯示期間、比對次數、最近比對與最近一次寫回舊資料的結果 |
| `migration-diagnostics` | Formula reconciliation compares both formula implementations on the device data | Swift 訂單公式仍在，逐筆與共用公式比對的入口也在 |
| `migration-diagnostics` | The status screen shows the primary store and the rollback path | 主要資料庫、切換時間、寫回狀態與能否換回都仍顯示 |
| `monorepo-layout` | Deployable units are rooted under apps/ | Xcode 專案、App 與兩個測試目錄都在 apps/ios，位置沒有變 |
| `motion-preference-adaptation` | Animations honor the reduce motion preference | 目前三處動畫都判斷偏好，掃描範圍與同檔參照的規則和描述一致 |
| `navigation-path-integrity` | Each destination is reachable through a single path | 路徑改由 Coordinator 持有，仍是同一目的地保留、不同目的地直接取代 |
| `navigation-path-integrity` | Selection has a single source of truth | 選取與詳情都由 Coordinator 的同一個路徑推導，批次勾選另存在共用 Store |
| `navigation-path-integrity` | Only one modal layer is presented at a time | 照片檢視器推入表單堆疊，主檔管理只有一個 sheet，清單的兩個 sheet 狀態互斥 |
| `navigation-path-integrity` | The sidebar lists destinations only | 原生側邊欄與分頁列共用同一組五個目的地，訂單分頁保留筆數徽章 |
| `navigation-path-integrity` | Navigation state survives presentation and tab changes | 切換分頁不清空其他分頁的路徑，客戶導覽經同一個操作設定搜尋文字 |
| `network-error-handling` | Error messages never carry credentials | 控制字元先擋下、URL(string:) 為 nil 再擋一次，訊息不含網址 |
| `network-error-handling` | Every error category has a defined boundary and is covered by tests | 六種分類都在，且各有測試驗證分類結果 |
| `network-error-handling` | Request construction preserves its contract | HTTPClient.send 的參數與測試檢查的欄位和需求一致 |
| `network-error-handling` | The absence of retry is stated rather than implied | 程式不重試也沒宣稱重試；但 APIError 註解沒寫明不自動重試，屬程式缺口，main 相同 |
| `network-error-handling` | Networking errors carry the source failure without exposing it to the user | 錯誤帶 underlying 且不是 Equatable，畫面文字由各功能自行對應 |
| `option-picker` | Platform-adaptive option picker presentation | 同一個選擇器元件的呈現方式仍相符 |
| `option-picker` | Option selection is preserved across platforms | 點選選項即套用並關閉的描述仍成立 |
| `option-picker` | Search, display name, and empty state are preserved | 搜尋、顯示名稱與空狀態仍由同一個元件提供 |
| `option-picker` | Optional clear-selection row | 清除列以選用設定提供，描述相符 |
| `option-picker` | Option rows support multi-line text wrapping | 列仍允許多行並以首行基線對齊 |
| `option-picker` | Optional multi-select mode | 多選逐項套用、完成只關閉，與描述相符 |
| `order-batch-status-update` | Orders list provides a multi-select mode | 兩種版面共用同一個可勾選列與工具列 |
| `order-batch-status-update` | Batch target status list excludes merged | 選項不含已合併，寫入端也拒絕已合併狀態 |
| `order-batch-status-update` | Batch status persistence is atomic on Apple | 整批以一次寫入送出，衝突時整批不寫並告知，描述不綁定型別 |
| `order-campaign-assignment` | Renaming a campaign cascades to its orders | 改名與訂單在同一次寫入，記憶體內容於寫入後重讀，結果仍與條文一致 |
| `order-category-filter` | Category options render as an equal-height fixed-column grid | 格線元件的欄數、等高與無障礙單欄都還在，兩個面板共用 |
| `order-filter-sheet` | Unified filter sheet on iPhone Compact | 入口與面板的描述和目前的 SwiftUI 畫面一致 |
| `order-filter-sheet` | Apply control commits pending changes and dismisses the sheet | 套用時由 Kotlin 狀態一次提交並清空面板，畫面依此關閉，行為描述仍成立 |
| `order-filter-sheet` | Unified filter sheet exposes date period, category, and payment method sections | 日期選項集合與三個區段仍存在，暫存值改放 Kotlin 但規格沒有寫死位置 |
| `order-filter-sheet` | Search in the unified filter sheet filters only the category options | 12 的 delta 已改成目前的焦點與搜尋寫法 |
| `order-merge` | Merge candidate selection | 候選列仍重用訂單列版面，資格與分組規則已移到共用模組但描述仍成立 |
| `order-merge` | Merged draft prefill rules | 「注入的時鐘」現在是建構時傳入的 Clock，用詞不綁定 TCA，仍成立 |
| `order-photo-attachments` | Attach photos to an order via the native photo picker | 系統挑選器限制剩餘張數，Kotlin 端再截斷超過上限的部分 |
| `order-photo-attachments` | Order collection reads exclude photo bytes | 保留的 SwiftData 讀取仍排除照片欄位，共用資料庫的清單也不開照片檔 |
| `order-photo-attachments` | Writes that do not carry photos leave stored photos intact | 寫回 SwiftData 的更新仍不碰照片，只有帶照片的寫入才改 |
| `order-photo-attachments` | Saving an order waits for its photos and explains a missing photo | 12 新增的條文，處理中不能儲存、關閉後丟棄暫存檔與缺照片的說明都在 |
| `order-reconciliation-status` | Payment method bank-transfer classification | 兩個獨立分類的欄位名稱與寫回欄位仍存在 |
| `order-write-integrity` | Writes declare create or update intent, and create never overwrites | 新增與更新的意圖由共用資料庫判斷，SwiftData 只重播已提交的內容 |
| `order-write-integrity` | Field mapping is protected by whole-value round-trip coverage | 仍以整個值往返比對的測試保護欄位對應 |
| `order-write-integrity` | An option added from the order editor is stored before it appears | 新增選項先寫入再出現，由共用 Store 處理，和 `12` 改寫後一致 |
| `order-write-ordering` | One-shot operation failures are presented separately from load failures | 讀取失敗與單次操作失敗是兩個欄位，分別用常駐列與 alert 呈現 |
| `persistence-error-contract` | Persistence storage failures use a shared typed error | PersistenceError 的三個 case、underlying 型別與橋接方式都和條文一致 |
| `persistence-error-contract` | Unparsable stored raw values fail the read | 讀不懂的狀態值仍讓讀取失敗，並帶四個欄位的解碼錯誤 |
| `persistence-failure-recovery` | Persistence bootstrap failure preserves existing store files | 開啟失敗時只改用記憶體容器並標示 degraded，不動任何檔案 |
| `persistence-failure-recovery` | A single production container is resolved once per process | 12 的 delta 已對齊：只有啟動設定開啟一次，再以參數傳遞 |
| `persistence-failure-recovery` | Degraded launch blocks the normal interface | 切換前打不開會要求復原，切換後不阻擋，較新的狀態檔優先，都和條文一致 |
| `persistence-failure-recovery` | Store quarantine requires explicit confirmation and moves rather than deletes | 先確認才搬移，目錄依序編號，失敗時留在阻擋畫面並顯示原因 |
| `persistence-failure-recovery` | Persistence bootstrap failure is recorded as a fault-level diagnostic | 仍以 fault 等級公開記錄，並在設定 Crashlytics 之後才上傳 |
| `primary-store-switch` | The switch happens only when both stores match | 切換前比對、不符時清空重匯與中止的流程都和程式碼一致 |
| `primary-store-switch` | Writes are written back to SwiftData after the switch | 寫回佇列與序號仍在；「結果讀不懂」一段的程式依 D35 保留到 13，目前只有測試呼叫 |
| `primary-store-switch` | A mismatch after the switch aligns SwiftData to the shared database | 不符時備份並把 SwiftData 對齊共用資料庫的流程仍存在 |
| `primary-store-switch` | The previous build can always read the data | 狀態檔格式與換回舊版的說明都和需求一致 |
| `primary-store-switch` | SwiftData that cannot be opened after the switch does not block the interface | SwiftData 打不開時仍進主介面，狀態頁顯示寫回無法使用 |
| `primary-store-switch` | A build from 3.0.0 on never shows the ledger from SwiftData | 切換中止時顯示阻擋畫面，重試與比對的行為都和程式碼一致 |
| `progress-indicator` | A labeled progress indicator renders its title on every render | 標題與目前值改由呼叫端自行繪製，點名的七個畫面比對測試都還在 |
| `quote-pricing-formula` | Quote amounts use the same decimal precision as order finances | 金額由 Kotlin 以十進位計算，浮點數只用在長條的比例 |
| `quote-pricing-formula` | Quote amounts are converted by one division | 匯率直接解成 Decimal，再以十進位字串交給 Kotlin，換算在共用規則裡 |
| `schema-migration-plan` | Contiguous migration chain from floor to target | V16 至 V19 的 schema 與三段連續 stage 都還在，容器仍用這份計畫開啟 |
| `schema-migration-plan` | Data preservation across retained migrations | 保留的遷移步驟與保資料測試都還在，`12` 沒有改動 |
| `schema-migration-plan` | Removing pre-floor schema versions is a one-way operation | 開不起來時不動檔案、改用記憶體容器並回報 degraded，畫面會告知使用者 |
| `schema-migration-plan` | Schema-version removal preserves the target fingerprint | 頂層 @Model 與凍結型別都還在，由形狀守門測試鎖定 |
| `schema-migration-plan` | On-disk migration regression coverage | 以磁碟檔案驗證 floor 升級到 target 的測試仍存在 |
| `schema-migration-plan` | Entities dropped from the target schema stay frozen in retained versions | V16 仍保留 SyncMeta 與 SyncQueueItem 的凍結定義 |
| `schema-migration-plan` | Value shapes stored in persisted records are locked by a test | 存進紀錄的值型別仍由形狀測試鎖定 |
| `schema-migration-plan` | Retained schema version shapes are locked by a test | 各保留版本的形狀仍由守門測試逐版比對 |
| `schema-migration-plan` | Fee rates migrate into fee entries and seeded lookups | 費率轉成費用明細的 V17→V18 自訂遷移仍在，測試也在 |
| `schema-migration-plan` | Replaced fee fields and the cash-on-delivery flag are removed after every reader uses fee entries | 舊費用欄位只留在凍結版本，V19 已移除，和描述一致 |
| `schema-migration-plan` | Carried values stay in the store between migration closures and stages | 遷移階段之間的暫存仍寫在 store 內，`12` 沒有改動 |
| `schema-migration-plan` | The SwiftData schema stays frozen at V19 during the shared-database migration | 目前最新版仍是 V19，SwiftData 只作為寫回的副本與舊資料來源 |
| `shadow-dual-write` | Shadow period statistics are kept across rebuilds | 統計欄位與重建後保留的行為仍在，和需求一致 |
| `shadow-dual-write` | A device that returns to SwiftData as primary first aligns SwiftData to the shared database | 落地流程仍在程式碼中，對象是 SwiftData 的 build，目前只由測試模擬，保留到 13 |
| `shadow-dual-write` | A SwiftData build does not import over a missing shared primary store | 共用資料庫遺失或讀不到時的判斷與繼續使用舊資料的流程仍在 |
| `shadow-dual-write` | A launch that cannot use the shared database still has an exit | 09 的 delta 已改成目前的啟動判斷與阻擋畫面，和程式碼一致 |
| `shadow-dual-write` | An empty SwiftData store does not erase the shared database | SwiftData 沒有訂單時的阻擋、還原與確認流程仍在 |
| `shared-ledger-database` | The shared database represents every ledger record without loss | SwiftData 仍是 V19，商品編號不存進 SwiftData，和條文一致 |
| `shared-ledger-database` | Orders reference reference data by name | 條文說 SwiftData V19 沒有宣告唯一性，程式碼裡確實沒有 |
| `shared-ledger-database` | Repository writes match the Swift services | 三個 Swift service 仍在並用於錄製對照檔，條文已寫明 SwiftData 不檢查內容 |
| `shared-presentation-store` | A shared store reports programming errors and keeps the screen usable | 錯誤回報與 Debug 中斷的分流和現行程式一致 |
| `shared-presentation-store` | A malformed amount is never treated as zero | 讀不懂的數值顯示空值符號、欄位不能編輯、表單不能儲存，並只記欄位名稱 |
| `shared-presentation-store` | A shared store covers one screen | 12 的修改已改成導覽與呈現由 coordinator 持有，與現況一致 |
| `shared-presentation-store` | A shared store and its parent communicate through defined channels | 取出輸出、關閉、再處理的順序與 coordinator 送意圖的作法和程式一致 |
| `shared-presentation-store` | Shared stores hold text and values while the platform holds focus and selection | 焦點由平台宿主持有，數字欄未解析的文字留在平台草稿 |
| `shared-presentation-store` | Platform capabilities reach shared stores through platform interfaces | 平台能力以 Swift 實作共用介面後交給共用環境，與描述一致 |
| `shared-presentation-store` | User preferences keep their keys and formats | Swift 與共用模組兩邊的七個鍵值與格式相同 |
| `shared-presentation-store` | Date-dependent shared stores follow the device calendar and environment events | 曆法來源與環境事件的介面和實作都存在 |
| `shared-presentation-store` | Rules behind platform capabilities live in shared code or in a shared case table | 規則在共用模組，仍有兩份的部分以案例檔比對 |
| `shared-presentation-store` | A write that fails after its screen closed is reported to the user | App coordinator 在沒有其他呈現時顯示遲到的寫入失敗，與描述一致 |
| `shared-presentation-store` | The platform coordinators own navigation and launch presentation | 視窗與程序層級的分工、目的地唯一解讀處都和程式一致 |
| `shared-presentation-store` | A resident tab does not recalculate while it is off screen | 離開分頁時延後計算、回來時補算，與描述一致 |
| `sheet-dismissal-safeguard` | Guard edit sheets against silent data loss on dismissal | Swift 端只讀共用 Store 的判斷；其中兩處 Kotlin 比對仍逐欄列舉，屬程式落差 |
| `sheet-nested-presentation` | Present in-sheet pickers via push navigation | 訂單表單內的選擇器都以推入方式呈現在同一個導覽堆疊 |
| `sheet-nested-presentation` | Add-new sub-editors avoid a third stacked sheet | 新增付款方式的編輯畫面以推入呈現，不會疊第三層 sheet |
| `sheet-nested-presentation` | Multi-step sheets use Back on subsequent steps | 併單流程第二步以推入呈現，用系統返回鍵回到候選清單 |
| `standard-navigation-affordance` | Controls are not placed where the window edge can hide them | 批次操作仍放在頂部的系統工具列，選取筆數由導覽標題顯示 |
| `swift-export-interop` | Kotlin exceptions do not cross into Swift | 寫入結果以值回傳，Swift 端的執行器與測試仍在 |
| `swift-export-interop` | Swift implementations of shared interfaces report failures as values | Swift 實作的共用介面都以值回報失敗 |
| `swift-export-interop` | Kotlin code that calls platform members handles late results and cancellation | 平台成員的呼叫都經過同一個處理逾時與取消的包裝 |
| `swift-export-interop` | Swift-facing streams are declared as Flow with a current-value accessor | 12 的 delta 已改好，各外觀類別都有 state 與 currentState() |
| `swift-export-interop` | Monetary values cross the boundary as canonical decimal strings | 金額仍以標準十進位字串跨界並由同一個剖析器讀取 |
| `swift-export-interop` | One-time outputs stay in Kotlin until Swift takes them | 輸出留在 Kotlin，由 Swift 收到通知後取走，與描述一致 |
| `swift-export-interop` | Objects that cross the boundary are released after their last use | 標頭修正、建置檢查與生命週期測試都還在 |
| `swift-export-interop` | Interop findings are recorded and re-verified on Kotlin upgrades | 紀錄表與對應的互通測試都還在 |
| `swift-export-interop` | Binary content crosses the boundary as file paths | 照片仍先寫入暫存檔，再以路徑交給共用模組 |
| `swift-export-interop` | Swift pushes stream values into Kotlin through a Kotlin-provided type | 外部偏好變更仍經 Kotlin 提供的型別推入 |
| `swift-export-interop` | Kotlin objects cross Swift concurrency domains only through declared wrappers | 12 的 delta 已改好，包裝型別與掃描測試和描述一致 |
| `swift-export-interop` | Short Swift names do not collide with app type names | 命名空間別名與檢查短名稱的測試都還在 |
| `swift-export-interop` | Every Swift-visible bridge function has a Swift test | 09 的 delta 已改好，守門測試逐一核對進入點 |
| `system-component-preference` | System-provided capabilities are not reimplemented | 手工搜尋欄、分段控制與進度條型別都已刪除，進度一律用系統元件加專案樣式 |
| `system-setting-deference` | System-level settings are not duplicated in the app | App 內沒有外觀設定，驗證使用系統的本機驗證 |
| `telemetry-transparency` | A privacy manifest ships with the application | 隱私清單仍宣告 UserDefaults 等三類 API；設定仍存在 UserDefaults |
| `telemetry-transparency` | Telemetry configuration reflects actual behaviour | 收集開關與 configure 前後的順序仍符合條文，也沒有無效的設定值 |
| `telemetry-transparency` | Sending data off device is disclosed where the action is taken | 揭露的五個欄位和 Kotlin 組出的提示內容相同，也寫明不含客戶姓名 |
| `telemetry-transparency` | Migration summaries sent off device carry no personal content | 匯入摘要的鍵只有條文列出的項目 |
| `telemetry-transparency` | Shadow comparison reports carry no personal content | 比對、寫回、切換與對齊的摘要都只有結果、筆數與秒數 |
| `test-guard-effectiveness` | A measurement test without a comparison baseline is not a guard | 主計畫與 CI 都略過效能測試；兩個只記錄數值的量測沒有門檻，屬程式缺口而非規格過時 |
| `test-guard-effectiveness` | A guard whose subject no longer exists is repaired, not left passing | 測試沒有再描述 TCA；相關字樣只在守門掃描的樣本裡 |
| `test-guard-effectiveness` | Guards that must be complete are scan based, not list based | 本地化守門仍以掃描找缺漏字串，對比守門涵蓋漸層 |
| `test-guard-effectiveness` | A test fails when the behaviour it names is broken | 是測試有效性的通則，用語中性，沒有提到已移除的寫法 |
| `test-guard-effectiveness` | A service a test does not override fails the test that calls it | 替身沒指定的操作被呼叫就回報問題並指名操作 |
| `test-guard-effectiveness` | The unit test host does not run the app launch flow | 單元測試宿主在 App 進入點就提早返回，不建立 Coordinator 與 Store |
| `test-guard-effectiveness` | UI test conventions that must hold everywhere are scan guarded | 三條掃描、兩個具名例外與兩個診斷檔都和需求一致 |
| `test-guard-effectiveness` | A behaviour moved to a shared store keeps an equivalent test | 被刪測試的對照表逐條列出接手的測試、平台測試與不再存在的理由 |
| `test-guard-effectiveness` | A behaviour moved to a coordinator keeps an equivalent test | Coordinator 測試涵蓋單一抵達路徑、保留堆疊與切分頁同時呈現 |
| `text-input-ergonomics` | Fillable fields declare their content type | 客戶姓名宣告 .name，自由輸入欄位明確設為 nil，和描述一致 |
| `text-input-ergonomics` | Numeric keyboards provide a dismissal path | 數字鍵盤仍有工具列完成鍵，並可捲動收起 |
| `text-input-ergonomics` | Form value fields meet the minimum hit region | 單價、數值與費用欄位都設了 44 點的最小高度 |
| `text-input-ergonomics` | Long forms manage focus order | 焦點由共用 Store 狀態與 FocusState 同步，和 `12` 改寫後的內容一致 |
| `text-input-ergonomics` | Text fields place the caret at the end when focus arrives | BLTextField 取得焦點時仍把游標移到結尾 |
| `text-input-ergonomics` | Numeric fields clear their text when focus arrives | BLNumberField 取得焦點時清空、未輸入則還原，行為不變 |
| `text-input-ergonomics` | Numeric entry keeps its parsing and write-back behavior | 解析與寫回由 BLNumberFieldDraft 處理，和 `12` 改寫後的內容一致 |
| `ui-test-element-identity` | Accessibility identifier is the sole locator for UI tests | 12 的 delta 已對齊，例外查詢都集中在共用 helper 與畫面物件 |
| `ui-test-element-identity` | Identifier naming scheme | 命名形狀與宣告位置和共用命名空間、守門測試一致 |
| `ui-test-element-identity` | Single source of identifier constants | App 的 identifier 只在共用命名空間宣告，系統的只在 UI 測試支援層宣告 |
| `ui-test-element-identity` | Selection state is exposed to assistive technology | 狀態 chip 改用 LKChip 並傳入選取狀態，篩選鈕有 isSelected 特徵 |
| `ui-test-element-identity` | Identifier definitions are verified by a source scan | 守門測試仍由原始碼掃描推導，規則與條文相符 |
| `ui-test-launch-harness` | Load failure injection | 已由 12 的 delta 改成共用資料庫的查詢故障，和程式一致 |
| `ui-test-launch-harness` | View animations are disabled in UI test mode | 啟動時仍依參數關閉畫面動畫，也保留不關閉的選項 |
| `ui-test-launch-harness` | UI test launches isolate migration files and use the primary store of the build | 12 的 delta 已更新，遷移目錄與 -BLUITestMigration 的行為和程式一致 |
| `ui-test-launch-harness` | UI test seeds are written to the shared database | 12 新增的條文，種子由共用的除錯模組寫入並標記為已切換 |
| `ui-test-support-layer` | Shared test case base | 共用基底固定直向、遇錯即停、提供單一啟動入口；App 由 launch 建立後回傳，main 相同 |
| `ui-test-support-layer` | Launch options describe preconditions declaratively | 啟動選項仍是值型別並自行序列化成啟動參數 |
| `ui-test-support-layer` | Layout-agnostic navigation | 導覽 helper 依畫面判定分頁列或側邊欄，不推測欄位版面 |
| `ui-test-support-layer` | Reusable interaction helpers | 等待、捲動、輸入、選單、sheet、alert 與返回的 helper 都在，沒有無人使用的函式 |
| `ui-test-support-layer` | Failures are never masked | 失敗附截圖與可及性樹，略過只用於版面或系統差異並寫明原因 |
| `ui-test-support-layer` | Test plan separation | 主計畫鎖定語言地區、依字母順序執行並略過啟動效能測試 |
| `ui-test-support-layer` | Helpers cannot silently absorb a missing element | helper 失敗時記錄並丟出停止訊號，等待函式的 Bool 不可丟棄 |
| `ui-test-support-layer` | Retyping a field leaves exactly the requested content | 輸入 helper 仍以取代既有內容的方式輸入 |
| `ui-test-support-layer` | UI assertions observe the outcome under test | 是斷言寫法的通則，沒有描述已移除的型別或流程 |
