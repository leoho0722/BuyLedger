# 代選決定紀錄：04-kmp-domain-parity

主對話在實作期間代使用者做的決定，做決定的當下就寫入。設計內容見 `design.md`，這裡只寫選擇的理由與沒有採用的做法。

每項的欄位：**決定**、**理由**、**替代／更佳做法**、**證據**。

## 流程

### P1 不等前面的 PR 合併，從 `03` 的分支接著做

- 決定：`kmp/phase-1-shared-foundation-04` 自 `d70f8556` 切出，PR 開向 `features/kmp-3.0.0` 並寫明先合併 `01`、`02`、`03`。
- 理由：同一階段內不等合併是 `kmp-migration-governance` 的既有規則。
- 替代／更佳做法：無。
- 證據：`01`、`02`、`03` 都已封存；PR #27、#28 的 CI 通過。

## 相依套件

### V1 bignum 由 0.3.10 升到 0.4.0

- 決定：`:core-model` 的 `kotlin-multiplatform-bignum` 改用 0.4.0。
- 理由：0.3.10 的除法在捨入造成進位時，結果可能差 10 倍，有效位數設為 0 並指定小數位數時還會得到 0；本 change 的公式都要用除法，不能留在這個版本。0.4.0 修正了這兩項，並重寫指定小數位數時的除法。
- 替代／更佳做法：
  - 留在 0.3.10，自己用整數除法實作：可行，但等於替套件維護一份除法，套件其他的捨入問題也還在。
  - 改用平台的十進位型別 (iOS 的 `NSDecimalNumber`、Android 的 `java.math.BigDecimal`)：兩個平台的除法規則不同，正是這個 change 要消除的差異。
- 證據：上游 0.4.0 的發行說明 (#267、#318、#331、#337)；`LedgerDecimalOracleTest` 以固定種子的隨機數和 `java.math.BigDecimal` 比對 (兩個測試各 20,000 組)。同一組測試在 0.3.10 失敗 (`0.156663021 / 9450900.05590445904` 得到 `0`，應為 `0.0000000166`)，在 0.4.0 全部通過。

## 值型別與共用函式 (`:core-model`)

### M1 照片以 `PhotoRef` 表示，不帶內容

- 決定：`LedgerOrder.photos` 是 `List<PhotoRef>`，`PhotoRef` 只有雜湊與位元組數。
- 理由：共用模組的規則是照片只傳檔案路徑與參照；公式只需要照片的數量與順序。`05` 的資料表也用雜湊當照片的鍵，型別先放在 `:core-model`，之後不必再搬。
- 替代／更佳做法：先放 `ByteArray`，等 `05` 再換。陣列的相等比較是比參照，合併的對照測試會比錯，也要改兩次。
- 證據：`shared/CLAUDE.md` 的「照片等二進位內容只傳檔案路徑」。

### M2 值型別寫成 `data class`，不搬 Swift 的 `rebuilt(...)`

- 決定：訂單值變換以 `copy()` 改欄位，不另外寫一個和 `rebuilt` 對應的函式。
- 理由：Swift 需要 `rebuilt` 是因為欄位都是 `let` 又沒有 `copy`；Kotlin 內建同樣的行為，多包一層沒有用處。`order-mutation` 的 `rebuilt` 案例以 `copy()` 比對。
- 替代／更佳做法：照 Swift 寫一個同名函式。欄位增加時要多改一處，漏改也不會有編譯錯誤。
- 證據：`order-mutation` 的對照測試 (3.4)。

### M3 不認得的列舉保存值回傳 `Result` 失敗

- 決定：`enumFromRawValue<T>(rawValue)` 回傳 `Result<T>`，失敗帶 `UnknownRawValueException` (列舉名稱與讀到的字串)。
- 理由：規格要求解析失敗、不改用預設值，也要求錯誤訊息指出內容；`null` 帶不出讀到的值。
- 替代／更佳做法：直接丟例外。呼叫端容易漏接，沒有接住的例外跨到 Swift 會終止 App。
- 證據：`RawValueEnumTest`。

### M4 `CurrencyCode` 只宣告 `TWD`

- 決定：不搬 Swift 的 `JPY`、`USD` 等常數與預設候選清單。
- 理由：公式只用到新台幣；候選清單屬於畫面，依專案規則由匯率服務動態提供。
- 替代／更佳做法：等畫面搬到共用程式碼 (`10` 之後) 真的需要時再加。
- 證據：`:domain` 的公式沒有用到其他幣別。

### M5 取整函式命名為 `rounded` 與 `roundedUpToTens`

- 決定：design 寫的 `roundToInteger` 改名為 `LedgerDecimal.rounded(amount, rounding)`。
- 理由：`FeeRounding.UNROUNDED` 會原樣保留小數，叫「取整數」不符合實際行為；名稱也和 Swift 的 `FeeRounding.rounded(_:)` 一致。
- 替代／更佳做法：無。
- 證據：`LedgerDecimalTest`。

### M6 去空白的字元集合以系統實際結果為準

- 決定：`trimmedWhitespace()` 採用 `CharacterSet.whitespacesAndNewlines` 實際包含的字元，不照 Apple 文件的描述。規格與 design 的文字一併改掉。
- 理由：文件寫的範圍沒有 U+0009 (tab) 與 U+200B (零寬空格)，實際上兩個都包含；照文件寫會和 Swift 不同。
- 替代／更佳做法：Kotlin 的 `trim()`。它多去掉 U+001C 到 U+001F，也不會去掉 U+200B，實測失敗。
- 證據：iosTest `AppleWhitespaceTest` 逐一比對 65,536 個字元；把實作換成 `trim()` 時 3 個測試失敗。

### M7 iOS 的綁定集中在 `iosPlatformModule()`

- 決定：`LocalizedStandardNameCollator` 註冊在 `:bridge` iosMain 的 `iosPlatformModule()`，`initKoin` 與 `makeSharedEnvironment` 都載入它。
- 理由：`02` 已經為各平台的綁定留了 `platformModules` 參數；兩個入口共用同一個函式，測試環境和正式容器才不會不同。
- 替代／更佳做法：無。
- 證據：`SharedEntryPointsTest` 從全域容器取得 `LocalizedStandardNameCollator`。

### M8 iOS 的 `nameKey` 用分解形式

- 決定：iOS 以 `decomposedStringWithCanonicalMapping` 產生比較用的字串，Android 維持 NFC。
- 理由：原本的組合形式會把韓文音節與「音節加分開的尾音」當成不同名稱，Swift 的 `==` 視為相同，同一位客戶會拆成兩列。結果只用來比較，不顯示也不保存，兩個平台的形式不必相同。
- 已知限制：U+105C9 與 U+105E4 (托德里文字，Unicode 16 新增) 的兩種寫法在 iOS 仍當成不同，Foundation 沒有這兩個字的資料。實務上不會出現在名稱裡，不另外處理。
- 替代／更佳做法：自己帶一份正規化資料表。只為了兩個罕見字元，要維護一整份 Unicode 資料。
- 證據：獨立審查發現。`NameKeyTest.nameKey_韓文音節的三種寫法_結果相同` 改動前在 iOS 失敗、改動後兩個平台通過；另以 2,000,000 組隨機字串和 Swift 的 `==` 比對，分解形式 0 組不同，組合形式 70 組不同。

## 對照測試的載入程式 (`3.3`)

### F1 載入與比對的程式放共用原始碼目錄，不另立模組

- 決定：解析與比對對照檔的程式放 `shared/parity-support/`，由外掛 `buyledger.parity-fixtures` 直接編進各模組的測試。
- 理由：它只給測試用；做成模組時，模組分層表要為「只給測試依賴的模組」多開一個例外，正式模組也有機會誤用。
- 替代／更佳做法：獨立的測試模組。好處是只編譯一次，IDE 也不會提示同一個目錄屬於多個模組；等到使用它的模組變多、編譯時間明顯變長時再改。
- 證據：`:core-model` 與 `:domain` 都套用同一個外掛，兩個平台的測試都通過；`checkModuleLayers` 不必改。

### F2 序列化套件只用在測試

- 決定：`kotlinx-serialization` 的編譯器外掛與套件只加在測試，值型別不標 `@Serializable`；對照檔的欄位另外寫成測試用的型別 (放在 `parity-support`)，再轉成值型別。
- 理由：對照檔的格式是測試格式，正式的值型別不必跟著它走；`05` 的 `:data` 也要用同一份型別。
- 替代／更佳做法：直接把值型別標成可序列化。少寫一層轉換，但正式程式會多出沒有用到的格式約定。
- 證據：`:core-model`、`:domain` 的 `commonMain` 沒有引用 `kotlinx.serialization`。

## 公式 (`:domain`)

### D1 公式的進入點放在結果型別上

- 決定：結果寫成 `data class`，衍生值是它的屬性；計算由型別的 `calculate`、`of`、`batch`、`ranking`、`build` 開始，需要排序的函式另外接收 `NameCollator`。
- 理由：和 Swift 的 `OrderSummary`、`DashboardStats` 等型別一對一，對照時容易找；衍生值跟著輸入一起算好，不會有兩份不一致的合計。
- 替代／更佳做法：每個公式寫一個可注入的計算類別。公式沒有狀態也沒有相依，做成類別只多了建立與註冊的步驟。沒有單一結果型別的 `OrderFeeEntryResolver` 與 `CustomerRows` 寫成 `object`，需要排序的函式同樣以參數接收 `NameCollator`。
- 證據：11 個主題的對照測試直接比對這些屬性。

### D2 只有畫面用到的成員留給搬那個畫面的 change

- 決定：下列 Swift 成員不在本 change 搬，由第一個用到它的畫面所屬的 change 處理。清單已寫進三個暫存 change 的工作項目。
  - `10` (報價、總覽、分析)：費用欄位用的 `OrderFeeEntry.inputValue`、`ratePercentage`、`replacingInputValue`；`QuoteFeature` 對商品金額、三種運費與目標毛利的「不小於 0」限制；成本長條的比例 `costShare(of:)` (總成本不足 1 元時以 1 當分母，和 `displayRatio` 的規則不同)；報價與分析各自的成本明細標題與顏色；近期訂單顯示的 `LedgerOrder.itemSummary`。
  - `11` (開團)：`Campaign` 的 `isSettled`、`reminderTitle`，`CampaignDistributionRow.receiptAccessibilityLabel`，以及存檔後重新排序開團清單的規則 (日期由新到舊，再依編號)；讀取時的同一個排序在 `05`。分貨列顯示的 `LedgerOrder.displayID` 也在這裡。
  - `12` (訂單)：`LedgerOrderItem.subtotal` (單價乘以數量)，`LedgerOrder` 的 `searchableText`、`maxPhotoCount`，以及訂單詳情自己的成本明細標題與顏色。
  - 各列舉的顯示文字 (`title`) 隨畫面搬。
- 理由：多數處理輸入框文字、顯示文字與畫面樣式，搬畫面時才知道共用程式要提供什麼形狀。`subtotal`、輸入下限與開團排序不是顯示文字，現在不搬是因為 11 個主題的公式都沒有用到。公式會用到的部分 (百分比捨入、費用的範圍限制、尾數處理) 已經在 `:domain`。
- 報價公式要求輸入不小於 0，已寫在 `QuoteInput` 的說明：輸入負數時 Swift 的位數截斷會讓建議售價差 10 元，Kotlin 的結果才是精確值；現在的畫面輸入不了負數。
- 替代／更佳做法：現在一起搬。沒有使用者的公開函式，搬畫面時很可能要重寫。
- 證據：`fee-entry-editing` 的 51 個案例涵蓋留在公式裡的三項規則。

### D3 主檔的寫入規則留到 `05`

- 決定：`PaymentMethodFlags` 的合併與 `OrderSourceInfo` 的付款方式增修不在本 change 實作。
- 理由：它們是主檔改名、刪除與存檔時的規則，要和資料庫交易一起驗證。
- 替代／更佳做法：無。
- 證據：11 個主題都沒有用到這兩組函式。

### D4 分貨表同名客戶的先後以字碼順序決定

- 決定：名稱排序比不出先後時 (例如全形與半形)，再依 `compareCodePoints` 比名稱。
- 理由：兩個平台的名稱排序規則不同，最後一鍵要和平台無關，兩邊才會排出相同的結果。
- 替代／更佳做法：依訂單出現的順序。同一批訂單換個順序，畫面上的順序就會跟著變。
- 證據：`campaign-summary` 的對照測試；`CampaignSummaryTest`。

### D5 趨勢與熱度圖以當地日期分組

- 決定：Swift 用「某天零點到隔天零點」的時間區間分組，Kotlin 改用訂單在該時區的日期分組。
- 理由：寫起來較短，也不必處理零點不存在的日子；除了下面的例外，結果和 Swift 相同。
- 例外：格陵蘭的兩個時區 (`America/Nuuk`、`America/Scoresbysund`) 每年三月跳過 23:00 到 24:00，Swift 在切換後的這個時段會算錯：約 29 天內，走勢的某一天會算兩次、漏掉前一天；切換當天到下一個週日 (週一除外)，熱度圖是空的，這段時間下的訂單之後也不會出現在熱度圖。德黑蘭 2021 年的週界線也有同類問題。這些情況以 Kotlin 的結果為準，台灣不受影響。
- 替代／更佳做法：照 Swift 的區間寫法。
- 證據：`dashboard-stats` 與 `insights-stats` 的兩時區、跨月與日光節約案例都通過；另外對 6 個日光節約從零點開始的時區各跑隨機案例 (總覽與分析各 300 個)，沒有差異。

### D6 上一個期間的邊界落在重複的一小時時，不跟著 Swift

- 決定：往回推幾個月剛好落在「日光節約結束而重複的那一小時」時，Kotlin 沿用原本的時差，不模仿 Swift 的選法。
- 影響：只有會調整日光節約的時區，而且現在的時刻往回推 6 或 12 個月 (或再推一次) 剛好是重複的那一小時，成長率的比較期間才會差一小時。台灣沒有日光節約，不受影響。
- 理由：Swift 的選法沒有寫在文件裡，推月和推日的規則也不同；兩種選法都合理，兩個 Kotlin 平台一致比較重要。
- 替代／更佳做法：在 `LedgerCalendar` 加規則去模仿 Swift。多出的程式只為了一個沒有文件的行為，Apple 改版時還可能再變。
- 證據：隨機對照 1,600 個分析案例中只有 1 個因此不同；`LedgerCalendarTest.adding_結果是重複的時刻_沿用原本的時差` 在兩個平台通過。

### D7 訂單編號重複時，客戶列以 Kotlin 的結果為準

- 決定：Kotlin 直接彙總計入營收的訂單，不照 Swift 以「編號在集合內」再篩選一次。
- 影響：只有編號重複時結果才不同。Swift 會把同編號但已取消或報價中的訂單也算進客戶的筆數與消費；Kotlin 只算符合條件的那一筆。
- 理由：Kotlin 的結果比較合理；新增與合併訂單都會擋下重複的編號，正常操作不會發生。資料庫沒有唯一限制，`06` 開工前盤點正式資料時確認重複編號是 0 筆；不是 0 筆時，依 `06` 的規則停下來由使用者決定。`07` 的公式對照不含客戶列，不受影響。
- 替代／更佳做法：照 Swift 的寫法。會把同一個錯誤搬過來。
- 證據：三筆同編號的訂單，Swift 得到 2 筆共 150 元與 1 筆共 70 元，Kotlin 得到 1 筆共 100 元與 0 筆。

### D8 件數合計用 64 位元整數

- 決定：`CampaignSummary.totalItemQuantity` 與 `CampaignDistributionRow.totalQuantity` 是 `Long`，單一商品的數量維持 `Int`。
- 理由：Swift 的 `Int` 是 64 位元；Kotlin 的 `Int` 是 32 位元，相加超過上限時不會報錯，會變成負數。單一商品的數量在畫面限制為 1 到 999。
- 替代／更佳做法：數量也改成 `Long`。每個使用數量的地方都要跟著改，卻沒有實際的好處。`06` 匯入時要檢查數量在 `Int` 範圍內。
- 證據：`CampaignSummaryTest.of_件數合計超過三十二位元_照實相加`，改回 32 位元相加時失敗。

### D9 結果型別的建構子維持公開

- 決定：`CampaignSummary` 等結果型別的建構子不改成 `internal`。
- 理由：之後的畫面測試要直接建立這些值；`:domain` 不對 Swift 公開，誤用的範圍只在共用模組內。
- 替代／更佳做法：改成 `internal`，只能經 `of`、`calculate` 等函式建立。可以保證各欄位一致，但測試要繞路準備資料。
- 證據：無。

### D10 要和資料庫或畫面一起決定的項目，寫進之後的 change

- 決定：下列項目不在本 change 處理，已寫進對應 change 的設計與工作項目。
  - `05`：對照測試把照片的 Base64 文字直接當成 `PhotoRef.sha256`，要檢查雜湊格式時改成真的雜湊。
  - `05`：合併訂單把傳入的現在時間原樣寫進日期，資料庫只存到毫秒，改由註冊的 `Clock` 先捨去。
  - `05`：`LedgerReadOrder` 與資料庫查詢的排序是同一條規則的兩份實作，加一個測試比對兩者。
  - `05`：`:data` 要讀 `:domain` 驗證的對照檔與另一個目錄的黃金向量，對照檔外掛要先擴充。
  - `06`：匯入時檢查商品數量在 `Int` 範圍內 (D8)。
  - `10`：Swift 提供的曆法不能是 `LedgerCalendar`，它帶著 `kotlinx.datetime.TimeZone`，不能出現在 Swift 介面，改成時區識別碼與一週的第一天。
  - `10`：外幣換算的結果進入畫面狀態之前要捨入到幾位，屬於財務規則，由使用者決定。
- 理由：都要和資料庫或畫面一起決定。
- 替代／更佳做法：現在先定。沒有資料庫與畫面可以驗證。
- 證據：架構審查與複查的建議。

### D11 合併進 feature branch 的 PR 由主對話合併

- 決定：CI 與審查都通過的遷移 PR，由主對話依序合併進 `features/kmp-3.0.0`，不再逐次詢問 (使用者決定 (2026-12-23))。下列細節由主對話代選，第一項以外都依收尾 PR 的審查與複查補上：
  - 合併進 `main` 仍由使用者決定；合併時用 merge commit，並鎖定確認過條件的提交。
  - 只限主對話為遷移開的 PR，封存 change 與併入 `main` 的 PR 也要先審查。
  - 要合併的提交就是審查過的提交，或之後只多了審查的修正、該 change 的 `tasks.md` 與 `decisions.md`、封存工具的產出、版號與併入 feature branch。修正改到程式碼、規格或規則時，由沒有寫這個修正的審查者複查差異。
  - CI 要全部跑完並成功；還沒有任何 check 時不算通過。
  - 把 feature branch 目前的提交併進來不會改變檔案樹時可以直接合併；會改變時先併入 feature branch 並重跑 CI。所有 PR 都用這個判準，不限疊在別的 PR 上的。
  - feature branch 因為發版進入凍結時不合併。
- 理由：合併進 `main` 會觸及上架與 Android 發佈，使用者同意時的說明只提到 feature branch，不擴大解讀。merge commit 讓疊在前一個 PR 上的分支不必 rebase。`features/kmp-3.0.0` 沒有分支保護，GitHub 不會擋下沒有 CI 結果的提交，所以條件要正面寫明；鎖定提交只保證合併的是確認過的那一個，有沒有審查過由前一項條件負責。
- 替代／更佳做法：
  - `main` 也一併自動合併。`13` 的上架與 `14`、`15` 的發佈都要使用者先確認，省不了多少步驟。
  - 開啟 GitHub 的 auto-merge。它只看 CI，不知道審查的必修項目是否修完，也要先設定分支保護。
- 影響：規則寫進 `kmp-migration-governance` 的修改與 root `CLAUDE.md`；暫存中的 `05` 至 `13` 已改寫對應的工作項目，`13` 合併進 `main` 的兩處維持由使用者合併。
- 證據：PR #28 至 #30 合併時沒有先併入 feature branch，屬於併入後檔案樹不變的情況。四個 PR 依序合併後，`features/kmp-3.0.0` 的檔案樹與 PR #30 審查過的提交 `2000dc00` 相同 (tree 雜湊 `cfe3ecc7`)。

### D12 體積改比封存檔，App Store Connect 的回報由使用者確認

- 決定：App 體積比較 2.5.0 (422) 與 2.6.0 (423) 的封存檔，不讀 App Store Connect 的下載與安裝大小 (主對話代選)。上傳後有沒有 ITMS-91053 的通知，由使用者在手機上確認 (使用者決定 (2026-12-23))。
- 理由：App Store Connect 要用使用者登入的瀏覽器才看得到，使用者選擇自己在手機上確認。要知道的是 2.6.0 有沒有讓 App 明顯變大，兩份封存檔的差距就能回答。這個差距同時包含 Kotlin、Swift 的改動與 Xcode 版本 (2.5.0 用 27.2，2.6.0 用 27.3)，不能當成 Kotlin 單獨的成本。
- 替代／更佳做法：讀 App Store Connect 的各機型大小，數字最接近使用者實際下載的量。需要時再補，不影響之後的 change。
- 證據：App 主程式由 15,274,976 增為 16,775,552 位元組；需要申報理由的 API 兩版用到的項目相同，預期不會收到通知。

### D13 `06` 的 PR 等 `07` 完成後才一起合併

- 決定：`06` 的 PR 通過審查與 CI 後先不合併，`07` 從它的分支切出 `kmp/phase-2-shadow-07` 接著做，等 `07` 的 PR 只差「`06` 已合併」這項條件時再依序合併 (主對話代選，依收尾 PR 的審查建議)。
- 理由：`06` 合併後、`07` 合併前不能出 build (使用者決定 (2026-12-23) 匯入功能完成才發版)。`06` 若先合併，這段期間 2.6.0 有問題就出不了修正版，只能退回 2.5.0。
- 替代／更佳做法：`06` 照常合併，合併前先告知使用者。少一條並行的分支，但使用者只會知道這段期間不能修，問題沒有解決。
- 影響：`06` 的 6.5 與 `07` 的 1.1、6.5 已改寫。
- 證據：無，到 `06` 才會用到。
