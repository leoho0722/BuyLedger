## Context

- KMP 遷移第 3 個 change (Phase 1 第二段)，分支 `kmp/phase-1-shared-foundation-03` 從 `02-kmp-shared-skeleton` 的 PR 分支切出，合併順序是 `01`、`02`、本 change。
- 官方文件已寫明的部分 (以 Context7 查 `kotlin-web-site`)：`suspend` 匯出成 `async throws`，取消回報成 `CancellationError`；`Flow<T>` 匯出成可用 `asAsyncSequence()` 迭代的 `AsyncSequence` 並保留元素型別；sealed 型別有 `sealedType()`；可為 null 的基本型別直接成為 Swift optional；跨語言繼承讓 Swift 能實作 Kotlin 介面。
- 文件沒寫明而後續 change 會依賴的部分由本 change 實測：例外、取消、Swift 以 `async` 實作 `suspend` 成員、Swift 往 Kotlin 的串流、一次性輸出、`Sendable`、同名型別、其他模組的宣告、物件釋放、二進位內容與大集合的成本、字串來回。
- 依賴這些結果的 change：`06-legacy-store-import` (匯入的錯誤與取消、批次大小)、`07`、`08` (Swift adapter 的錯誤處理)、`09-shared-store-core-and-pilot` (外觀類別、一次性輸出、寫回)、`10` 至 `13` (Swift 實作的平台介面)、`14`、`15` (共用 API 形狀相同)。
- **實測後的修訂 (2026-12-23)**：規劃時假設 Swift 不一定能實作 `suspend` 成員，所以把 sink 形式列為預設；實測可行，改以 `suspend` 為預設。實測另外發現三個規劃時沒有列出的問題：Kotlin 2.5.0 交給 Swift 的物件都不會釋放 (KT-90382)；取消收集與送出同時發生時會遺失一個元素；Kotlin 取消對 Swift 實作的呼叫後，仍會等它結束並收到它回傳的值。

## Goals / Non-Goals

**Goals:**

- 後段 change 依賴的每一種互通能力都在 Phase 1 有結論，不留到用到時才發現。
- 每個驗證項目都有可重跑的證據 (測試或記錄下來的手動實驗步驟與結果)。
- 結果轉成邊界規則，能自動檢查的規則由建置或測試檢查。
- Kotlin 升級時能重跑同一組驗證，發現行為改變。

**Non-Goals:**

- 不為了驗證而改 production 的共用 API 形狀 (正式 API 在 `04` 起照本 change 的規則設計)。
- 不評估 SKIE 或 Objective-C 匯出的細節；沒有任何項目擋住計畫，不需要退回。
- 不量測執行期效能 (清單重畫成本屬 `09` 試點 feature 的 Instruments 量測)。

## Decisions

### 驗證模組只在 Debug 建置連結

- 驗證用的型別與實作放在獨立 Gradle 模組 `:interop-probe` (只有 iOS)，進入點放在 `:bridge` 的 `src/iosDebugMain/kotlin`；兩者只在 Gradle 屬性 `buyledger.debugBridge=true` 時加入。`embed-kotlin-shared.sh` 在 `CONFIGURATION` 為 `Debug` 時傳入這個屬性，Release 不包含驗證模組。
- 驗證模組照正式模組的走法對 Swift 公開：`:bridge` 以 `implementation` 依賴它，由進入點函式提到它的型別。每一項探測因此也驗證「其他模組的宣告經 `:bridge` 的 API 走得到」，與 `:capabilities`、`:data`、`:presentation` 之後的用法相同。未採用「`:bridge` 以 `api` 依賴、整個匯出」：測試好寫，但證明不了正式模組的走法。
- 屬性與目錄不以 `interopProbe` 命名：`09` 也需要只給 Debug 使用的入口，共用同一套機制。這套機制只有 iOS；Android 需要時，以只給 Debug 使用的模組加 `debugImplementation` 達成，所以分層表以 `isDebugOnly` 標記模組，不寫死 `:interop-probe`。
- `ModuleLayers` 的分層表加上平台欄，`buyledger.shared-module` 依它決定要編譯的平台；`:interop-probe`、`:migration` 只有 iOS，`:network` 只有 Android。
- 驗證完不刪測試：Swift Export 是 Beta，留著同一組測試才能在升級 Kotlin 時重跑。
- 決策來源：主對話代選。

### 會讓行程終止的行為以手動實驗驗證

- 「非 `suspend` 函式拋出未接住的例外」與「呼叫提到隱藏模組的進入點」都會終止行程，放進常駐測試會讓整個測試行程崩潰，所以各做一次手動實驗，記錄結果、Kotlin 版本與日期，實驗程式不留在 repo。
- 決策來源：主對話代選。

### 驗證結果決定介面形狀

Kotlin 2.5.0、iPhone 17 模擬器 (iOS 27.2)、Debug 建置的結果，以及採用的規則：

| 驗證項目 | 結果 | 採用的規則 |
| --- | --- | --- |
| Swift 以 `async` 實作 Kotlin `suspend` 成員 | 可行；錯誤與取消都會傳到另一端 | Swift 實作的非同步成員一律用 `suspend` |
| Kotlin 取消對 Swift 實作的呼叫 | Kotlin 等 Swift 結束才繼續，而且仍收到回傳的值；放在 `NonCancellable` 時 Swift 不會收到取消 | Swift 收到取消後盡快返回；Kotlin 寫入前先確認自己仍在執行；一定要記錄的呼叫連同記錄放在同一個不可取消的範圍 |
| Swift 自行拋出 `CancellationError` | Kotlin 收到取消例外，但自己沒有被取消 | 以同一個輔助函式分辨，算成失敗 |
| Swift 從主執行緒呼叫 Kotlin，Kotlin 再呼叫 Swift 的同步成員 | 全程在主執行緒，直接取得結果 | 同步成員可以從任何執行緒呼叫，Swift 實作不可等待或切換 actor |
| Swift 以回呼交回結果 | 可行，取消也傳得到 | 不採用，保留作為 `suspend` 失效時的退路 |
| Swift 取消 `Task` | coroutine 收到取消，Swift 收到 `CancellationError` | 長工作仍另提供 `cancel()`／`close()` (保守) |
| 取消 `Task` 與 `suspend` 函式回傳同時發生 | 函式切換 dispatcher 時，500 次有 2 次 Swift 只收到取消 | 給 Swift 的 `suspend` 函式不回傳要釋放的物件 |
| 取消收集 `Channel` 型 `Flow` 後重新收集 | 依序執行時不遺失；取消與送出同時發生時 500 次有 389 次遺失一個元素 | 一次性輸出留在 Kotlin，由 Swift 以同步呼叫取走 |
| `StateFlow` | `.value` 可讀，收集時先收到目前的值 | 仍宣告成 `Flow` 並另給讀取目前值的函式 (保守) |
| data class 的 `==`、列舉與 sealed 的窮舉 | 都可用；Kotlin 新增 case 時 Swift 編譯失敗 | Swift 可以直接比較與窮舉 |
| 匯出的型別是不是 `Sendable` | 類別、data class、列舉都不是 | 長期物件經包裝型別跨併發邊界，資料先轉成 App 型別 |
| 非 `:bridge` 模組的型別 | 可以實作、建立與比較，但沒有短名稱 (`rootPackage` 只有 `:bridge` 設定) | App 為每個模組宣告一個命名空間別名 |
| 短名稱與 App 型別同名 | 編譯失敗 (`ambiguous use`) | 頂層名稱不可相同，由守門測試檢查 |
| 沒有接住的例外 | 非 `suspend` 函式會終止行程 | Swift 可見的 API 在 Kotlin 端接住例外、回傳結果型別 |
| Kotlin 陣列 | 可以讀取，但每個元素各跨一次語言；由 Swift 建立時終止行程 | 介面檢查禁止；清單用 `List`，二進位內容以檔案路徑傳遞 |
| 迴圈裡大量讀取物件 | 沒有 `await` 也沒有 `autoreleasepool` 時，讀過的物件在迴圈結束後都還沒釋放 | 每一批包進 `autoreleasepool` |
| 參數預設值 | 不匯出，Swift 必須傳全部參數 | 需要省略參數時另外宣告函式 |
| 5,000 筆訂單 (每筆 22 個欄位、3 個品項) | Kotlin 傳到 Swift 約 23 毫秒；Swift 建立並傳到 Kotlin 約 125 毫秒 | 批次大小不必為跨界成本縮小 |

- 「保守」的意思：即使驗證可行也維持計畫原本的寫法，因為 Beta 的行為可能在修補版改變，而保守寫法在兩種結果下都正確。
- 回呼形式 (Swift 保留 Kotlin 傳入的物件，回傳可取消的 job) 也可行，由 `crossLanguageCallback_*` 持續驗證，但不採用：同樣的工作 `suspend` 少兩個型別，取消由語言機制處理，不會有「取消後仍回呼」的情況。
- 決策來源：主對話代選。

### Kotlin 2.5.0 不會釋放交給 Swift 的物件，建置時補上標註

- 現象：Kotlin 物件只要交給 Swift 一次就不會被回收；Kotlin 呼叫過成員的 Swift 實作也不會釋放。以 200 個各 1 MB 的物件測試，記憶體從 43 MB 升到 237 MB 且回收後不降。
- 原因是已知問題 KT-90382：建立包裝的兩個方法把保留的參照交給呼叫端，標頭檔 `KotlinBase.h` 卻沒有標註 `NS_RETURNS_RETAINED`。上游修正在 2.5.0 發佈後才併入，2.5.10-RC 起包含；2026-12-23 時 Maven Central 只有含修正的 2.5.20-Beta1。
- 做法：`FixSwiftRuntimeHeader` 接在 Xcode 建置與 `checkSwiftInterface` 產生 Swift package 的任務之後，補上和上游相同的標註。Kotlin 自己標註之後，或標頭檔格式改變時，建置直接失敗並說明要刪除或確認什麼；標註不論寫在宣告的哪個位置都認得。Kotlin 改了任務名稱時修正不會套用，所以 `embed-kotlin-shared.sh` 在最後檢查 App 實際使用的標頭檔。
- 出 2.7.0 的 build 與 App Store 送審之前各查一次 2.5.10 是否發佈。常駐測試 `lifetime_*` 檢查兩個方向都會釋放，而且還在使用時不會提早回收。
- 未採用：改用 2.5.20-Beta1 (測試版會進入發佈的 App，還要重新確認 AGP 與 Koin 的相容性)；等下一個修補版再繼續 (發佈時間未知，後面每個 change 都受影響)；規定只能交換和 App 同壽命的物件 (狀態每次更新都會產生新物件，做不到)。
- 決策來源：主對話代選。

### 一次性輸出留在 Kotlin，由 Swift 以同步呼叫取走

- `Channel.receiveAsFlow()` 在收集者取消的同時送出元素，元素可能已離開 `Channel` 卻沒有交到 Swift。畫面關閉要求這類只處理一次的輸出不能遺失，所以共用物件保留輸出，直到 Swift 呼叫取走的函式；串流只用來通知有輸出，而且要有目前值，重新收集時才不會錯過。
- 未採用：Swift 處理後再呼叫確認函式。取走與確認之間重新收集會重複處理，還要替每個輸出編號。
- 影響 `09`：一次性輸出的介面照這個形式設計。
- 決策來源：主對話代選。

### Swift 往 Kotlin 的串流與併發邊界

- Swift 建不出 Kotlin 的 `Flow`。介面宣告一個 `suspend` 成員，參數是 Kotlin 提供的推送物件 (只有 `emit`)；Swift 送完就返回，Kotlin 以 `channelFlow` 轉成 `Flow`。不另外提供 `finish()`：函式返回就是結束，不會有忘記呼叫的情況。
- App 宣告一個包裝型別 `KotlinReference`，以計算屬性提供被包裝的物件；用儲存屬性時，以屬性持有它的 `@MainActor` 型別無法呼叫 `async` 函式。它只包裝可以在任何執行緒使用的物件，畫面的 Store 由 `@MainActor` 型別直接持有，因此只提供同步函式與 `Flow` (直接持有的物件呼叫 `suspend` 函式時編譯失敗)。目前只有測試使用，`04` 起 App 需要時移到 App target。
- 未採用：替每個匯出型別加 `@retroactive @unchecked Sendable`，會散在各處，也會把 data class 誤標成安全；在 `KotlinBase` 加一次遵循，子類別仍要逐一重寫。
- 決策來源：主對話代選。

### Kotlin 呼叫平台成員時的取消與失敗

- 產生的橋接程式讓 Kotlin 不能中途離開：取消會傳到 Swift 的 `Task`，但 Kotlin 要等 Swift 的實作返回，返回的值照樣交到 Kotlin。因此 Swift 收到取消後要盡快返回，Kotlin 把結果寫進資料或狀態前要先 `ensureActive()`。
- Swift 拋出 `CancellationError` 時，Kotlin 一律看成取消例外，即使自己沒有被取消。沒有分辨的話，coroutine 會無聲結束，畫面停在載入中。所以平台呼叫統一經過一個輔助函式：自己被取消就往外傳，其餘一律轉成失敗結果。輔助函式由 `09` 建立，本 change 以 `loadFailureMessage` 驗證做法。
- 結果一定要記錄的呼叫 (例如 `11` 建立行事曆事件後要存識別碼) 連同記錄放進同一個 `NonCancellable`，裡面不再確認是否被取消；分開放時，取消會讓事件已建立、識別碼卻沒有存。
- 未採用：在 Kotlin 端以可取消的方式等待，取消後立刻離開並丟棄結果。Swift 的工作可能已經完成 (例如事件已建立)，丟棄結果會讓兩邊不一致。
- 決策來源：主對話代選，依架構審查的建議。

### 二進位內容以檔案路徑跨界

- 照片等二進位內容一律以檔案路徑跨過邊界：Swift 把正規化後的位元組寫到照片目錄下的暫存檔並交出路徑；Kotlin 分段讀取、計算 SHA-256 後原子搬移到內容定址位置。讀取時 Kotlin 回傳路徑，由平台自己讀。Kotlin 的表現層狀態只放照片參照，不放位元組。
- 實測：500 KB 以路徑交接約 1 毫秒，記憶體沒有明顯增加；`NSData` 可以當參數，但仍是整份內容留在記憶體。
- 未採用：`ByteArray` (逐元素跨界，由 Swift 建立時終止行程)、`List<Byte>` (逐元素裝箱)、Base64 字串 (多三分之一記憶體)。
- 決策來源：主對話代選，架構審查後各 change 一致採用。

### 名稱不與 App 型別相撞

- 只有 Swift 可以直接寫出的短名稱會相撞：`:bridge` 自己宣告的型別有短名稱，其他模組的型別只能用完整套件路徑。因此規則只限制頂層名稱，`:core-model`、`:domain` 可以沿用 `LedgerOrder`、`OrderStatus` 等名稱，App 用命名空間別名區分 (例如 `typealias SharedInteropProbe = ExportedKotlinPackages.com.leoho.buyledger.shared.interopprobe`)。短名稱來自 `rootPackage`：目前其他模組設定了也沒有作用，但官方文件說明它會移除套件開頭，所以只有 `:bridge` 設定。
- 未採用：所有走得到的宣告都不可同名 (規劃時的規則)。實測不會相撞，照做會讓 `:presentation` 的列舉另外取名再改回來。
- 守門測試放在 `apps/ios/BuyLedgerTests/Guards/`，比對介面摘要與 App 原始碼的型別名。同一組測試檢查 `:bridge` 的每個進入點與它的型別的方法都有 Swift 測試呼叫：提到隱藏模組的宣告可以編譯，呼叫時才終止行程，只有真的呼叫過才會發現。
- 決策來源：主對話代選。

### 介面摘要與檢查規則

- 套件模組 (標準函式庫與 coroutines) 在摘要裡只列型別名稱，自己的模組列出完整宣告。`sharedClock()` 一個函式就帶進標準函式庫一百多行宣告，升級 Kotlin 時會掩蓋真正要看的差異。
- `checkSwiftInterface` 增加兩條規則：公開宣告不可出現 Kotlin 陣列與 `SharedFlow`。檢查什麼由 `kmp-shared-module` 規格規定。
- 決策來源：主對話代選。

### 維持直接整合，不改用 Swift package

- 查證結果：Swift Export 產生的 Swift package 可以用在 App target (iOS 18 以上)，但每次改 Kotlin 都要重新匯出，Debug 與 Release 也要各一份目錄。維持 `02` 的直接整合，Xcode 建置時自動更新。
- 決策來源：主對話代選。

### Android App 以 composite build 使用共用模組

- 在 repo 外的副本實際執行過：`apps/android` 以 `includeBuild("../../shared")` 納入，`:app` 依賴 `:bridge` 可以組出 Debug 與 Release。條件是 AGP 版本與 `shared` 相同、根專案以 `apply false` 宣告 Kotlin 2.5.0，且 `apps/android` 有自己的 `gradle.properties` 與 daemon JDK 設定；`checkModuleLayers` 要另外執行。設定寫進 `14-android-app-foundation`，本 change 不建立 `apps/android`。
- 決策來源：主對話代選。

### 結果的三個落點

- `swift-export-interop` 規格：邊界規則，不寫實驗數據。
- `shared/README.md`「Swift Export 互通實測」：每個項目的結果、證據、Kotlin 版本與日期。
- `shared/CLAUDE.md`：寫 API 與 Swift 端使用時一定要遵守的規則；`apps/ios/CLAUDE.md` 只放指向它的一條。
- 決策來源：主對話代選，分工依 root `CLAUDE.md`「歸屬依受眾分工」。

## Implementation Contract

- **驗證項目與證據** (測試都在 `apps/ios/BuyLedgerTests/SharedBridge/` 的 `SwiftExport*Tests`)：

| 項目 | 證據 |
| --- | --- |
| `suspend` 函式與串流中途拋出例外 | `suspendThrow_*`、`flowThrow_*` |
| Swift 取消 `Task`、離開迴圈、離開後重新收集 | `taskCancel_*`、`flowCancel_*`、`flowResume_*` |
| 取消與送出、取消與回傳同時發生 | 手動實驗 (各 500 次) |
| `@Sendable` 閉包捕捉 | `sendable_*`；編譯不過的寫法記錄錯誤訊息 |
| `StateFlow` | `stateFlow_*` |
| Swift 實作同步成員，含從主執行緒呼叫 | `crossLanguageSync_*` |
| Swift 實作 `suspend` 成員，含錯誤、逾時取消、取消後的回傳值、自行拋出取消與不可取消的範圍 | `crossLanguageSuspend_*` |
| Swift 以回呼交回結果，含取消 | `crossLanguageCallback_*` |
| Swift 送出一串值，含 Kotlin 停止收集 | `swiftToKotlinStream_*` |
| 物件釋放：Swift 用完 Kotlin 物件、反覆讀取狀態、Kotlin 用完 Swift 物件 | `lifetime_*`；沒有 `autoreleasepool` 的情況以手動實驗確認 |
| 欄位型別、data class、sealed、列舉、字串來回 | `typeMapping_*`、`dataClass_*`、`sealed_*`、`enumMapping_*`、`stringRoundTrip_*` |
| 二進位內容與 5,000 筆集合 | `binaryTransfer_*`、`collectionCopyCost_*` (只輸出時間，不設門檻) |
| 同名型別、Kotlin 新增 case、隱藏模組、非 `suspend` 函式拋例外 | 手動實驗 |
| App 體積 | 由 `04-kmp-domain-parity` 在 2.6.0 上傳後比較安裝大小，補進同一張表 |
| Swift package 產生方式 | Context7 查證 |

- **Release 不含驗證模組**：以 Release 設定對實機目標建置成功，產物找不到 `BuyLedgerSharedInteropProbe`，而且 `KotlinBase.h` 有補上的標註。
- **單一 Kotlin runtime**：測試 bundle `import` 兩個產生模組之後，沒有自己定義 Kotlin runtime 的符號。
- **守門**：目前程式碼通過；摘要加入名為 `LedgerOrder` 的頂層型別時失敗，加入沒有測試呼叫的進入點時失敗。
- **範圍外**：正式共用 API、資料、畫面、`apps/android`。

## Risks / Trade-offs

- [補上的標註和 Kotlin 內部實作不一致，造成過早釋放] → 標註和上游修正相同；`lifetime_*` 檢查 Swift 持有期間物件仍存在。
- [Gradle 外掛改了任務名稱，修正沒有套用] → `embed-kotlin-shared.sh` 檢查標頭檔，沒有標註時建置失敗；`lifetime_*` 也會失敗。
- [模擬器與實機行為不同] → 執行緒與時間項目在結果表註明是模擬器結果；體積以 App Store Connect 的數字為準。
- [驗證項目變多，測試時間變長] → 整組約 2 秒。取消沒有傳到另一端時，一分鐘的時間上限會記錄失敗，但不一定能讓測試結束，所以 CI 的每個 job 都設時限。

## Migration Plan

無資料遷移。回退方式：revert 本 change 的 PR。
