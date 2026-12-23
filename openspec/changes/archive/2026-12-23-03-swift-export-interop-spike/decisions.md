# 代選決定紀錄：03-swift-export-interop-spike

主對話在實作期間代使用者做的決定，做決定的當下就寫入。設計內容見 `design.md`，這裡只寫選擇的理由與沒有採用的做法。

每項的欄位：**決定**、**理由**、**替代／更佳做法**、**證據**。

## 流程

### P1 不等前面的 PR 合併，從 `02` 的分支接著做

- 決定：`kmp/phase-1-shared-foundation-03` 自 `ca820c91` 切出，PR 開向 `features/kmp-3.0.0` 並寫明先合併 `01`、`02`。
- 理由：使用者要求不停下來等合併；規則已寫在 `kmp-migration-governance` 與 root `CLAUDE.md`。
- 替代／更佳做法：無。
- 證據：PR #28 兩次 CI 都通過。

## 需要你留意的決定

### K1 Kotlin 2.5.0 不會釋放交給 Swift 的物件，在建置時補上標註

- 決定：維持 Kotlin 2.5.0，由 `FixSwiftRuntimeHeader` 在產生的 `KotlinBase.h` 補上所有權標註，Kotlin 發佈含修正的版本後刪除。
- 理由：這是 Kotlin 的已知錯誤 (KT-90382)。不處理時，畫面每更新一次狀態就多留一份資料，App 用越久占用的記憶體越多。上游的修正只有加標註，沒有改變執行期的行為，照樣補上就有同樣效果。
- 替代／更佳做法：
  - 改用 2.5.20-Beta1：已含修正，但測試版會進入 TestFlight 的 App。
  - 等 2.5.10：最乾淨，但發佈時間未知，後面的 change 都要停下來。2.5.10-RC 已包含修正，發佈後應盡快升級；出 2.7.0 的 build 與 App Store 送審之前各查一次，屆時還沒有就要由你決定是否帶著這個修正發佈。
  - 退回 Objective-C 匯出：沒有這個問題，但失去 `async`、`Flow` 與 sealed 的對應，前面的工作要重做。
- 證據：200 個各 1 MB 的物件，修正前記憶體由 43 MB 升到 237 MB 且回收後不降、一個都沒有釋放；修正後回到 43 MB，全部釋放。反覆讀取狀態 100 次，修正前留下全部 100 份，修正後只留目前的一份。拿掉修正時 `lifetime_*` 三項都失敗。上游 PR 為 JetBrains/kotlin #9152 (主線) 與 #10650 (2.5.0 分支，2026-12-15 併入，晚於 2.5.0 發佈)。拿掉修正時，`embed-kotlin-shared.sh` 的檢查也會讓建置失敗；封存 (archive) 建置通過這項檢查。

### K2 只處理一次的輸出改由 Swift 取走

- 決定：`09` 的一次性輸出 (例如儲存後關閉畫面) 留在 Kotlin，Swift 以同步呼叫取走；不用 `Channel` 型 `Flow` 直接送。
- 理由：取消收集與送出同時發生時會遺失，結果是畫面沒有關閉，而且很難重現。
- 替代／更佳做法：處理後再確認。取走與確認之間重新收集會重複處理，還要替輸出編號。
- 證據：取消與送出並行 500 次，389 次遺失一個值，0 次重複；依序執行時不遺失。

## 介面規則

### I1 Swift 實作的非同步成員用 `suspend`，不用回呼

- 決定：規劃時的預設是「Kotlin 傳入回呼物件，Swift 回傳可取消的工作」，改為 `suspend` 成員；要送一串值時，由 Kotlin 提供只有 `emit` 的物件，Swift 送完就返回。
- 理由：實測 `suspend` 的結果、錯誤與取消都會正確傳遞；每個介面少兩個型別，也不會有取消後仍然回呼的情況。
- 替代／更佳做法：回呼形式也可行，保留為 Kotlin 改變行為時的退路，由 `crossLanguageCallback_*` 持續驗證。
- 證據：`crossLanguageSuspend_*` 與 `swiftToKotlinStream_*`。

### I4 Kotlin 收到取消後仍會等 Swift 結束，寫入前要再確認

- 決定：Swift 收到取消後要盡快返回；Kotlin 取得平台結果後先確認自己沒有被取消才寫入；一定要記錄的呼叫連同記錄放在同一個不可取消的範圍；Swift 自行拋出的取消算失敗。
- 理由：審查時從產生的程式碼發現 Kotlin 不會中途離開。照原本的假設寫，已關閉的畫面仍可能寫入資料，Swift 誤拋取消則會讓畫面停在載入中。
- 替代／更佳做法：Kotlin 取消後立刻離開並丟棄結果。Swift 可能已經做完 (例如行事曆事件已建立)，丟棄會讓兩邊不一致。
- 證據：`crossLanguageSuspend_Swift不理會取消_*`、`crossLanguageSuspend_Swift自行拋出取消_*`、`crossLanguageSuspend_不可取消的範圍_*`；拿掉對應的處理時後兩項失敗。

### I5 Swift 實作的同步成員可以在主執行緒被呼叫

- 決定：同步成員不限定在背景執行緒呼叫，改為要求 Swift 的實作不等待、不切換 actor；會阻塞的讀寫才由 Kotlin 移到背景。
- 理由：規劃時寫成一律在背景呼叫，但 App 啟動時組裝物件與畫面送出操作都在主執行緒進入 Kotlin，照做就得把這些呼叫全部改成非同步。
- 替代／更佳做法：無。
- 證據：`crossLanguageSync_從主執行緒呼叫_留在主執行緒並收到結果`。

### I2 名稱規則只限制頂層名稱

- 決定：只有 `:bridge` 的型別不可和 App 型別同名；其他模組可以沿用 App 的名稱，App 用命名空間別名區分。
- 理由：實測只有頂層宣告有短名稱。原本的規則 (走得到的宣告都不可同名) 會讓 `:presentation` 的列舉先取別的名稱、之後再改回來。
- 替代／更佳做法：無。
- 證據：`:bridge` 宣告 `LedgerOrder` 時編譯失敗 (`ambiguous use of 'LedgerOrder'`)；驗證模組宣告 `OrderStatus` 時，不限定的名稱解析到 App 的型別，編譯通過。

### I3 Kotlin 物件經一個包裝型別跨併發邊界

- 決定：`KotlinReference` 以計算屬性提供物件；資料型別先轉成 App 的型別。
- 理由：匯出的類別、data class 與列舉都不是 `Sendable`。集中在一個型別，審查時只要看一個地方。
- 替代／更佳做法：替每個型別加 `@unchecked Sendable`，會散在各處，也會把會變動的物件一起標成安全。
- 證據：`@MainActor` 類別以屬性持有包裝時，儲存屬性版本呼叫 `async` 函式編譯失敗，計算屬性版本通過。

## 建置與檢查

### B1 平台寫在模組分層表

- 決定：`ModuleLayers` 記錄每個模組的平台，外掛依它建立 target。
- 理由：`:interop-probe` 只有 iOS，之後的 `:migration`、`:network` 也只有單一平台；和分層放同一張表，新增模組只改一處。
- 替代／更佳做法：每個模組自己宣告 target，會讓設定分散。
- 證據：`ModuleLayersTest` 兩個新測試；`:interop-probe` 沒有 Android 任務。

### B2 只給 Debug 使用的入口用通用的名稱

- 決定：屬性名 `buyledger.debugBridge`，目錄 `src/iosDebugMain`，取代規劃的 `buyledger.interopProbe` 與 `src/interopProbeMain`。
- 理由：`09` 也需要只給 Debug 使用的入口，不必再做第二套。
- 替代／更佳做法：無。
- 證據：不帶屬性時編譯與連結的依賴都沒有 `:interop-probe`，介面摘要不含驗證模組。

### B3 介面摘要的套件模組只列型別名稱，並禁止 Kotlin 陣列與 `SharedFlow`

- 決定：標準函式庫與 coroutines 只列型別名稱；公開宣告出現 Kotlin 陣列或 `SharedFlow` 時檢查失敗。
- 理由：標準函式庫的一百多行宣告會在升級 Kotlin 時掩蓋自己模組的差異；Kotlin 陣列逐元素跨界，由 Swift 建立時可以編譯、執行才終止 App；`SharedFlow` 沒有目前值，重新收集會錯過通知。
- 替代／更佳做法：完整列出可以看到套件的每個改變，但那些宣告不是我們能決定的。
- 證據：`SwiftInterfaceTest` 的新測試先失敗再通過；自己模組的摘要沒有改變。

### B4 每個進入點與方法都要有 Swift 測試呼叫

- 決定：新增守門測試，比對介面摘要的進入點、`:bridge` 型別的方法與 `SharedBridge/` 的測試。
- 理由：提到隱藏模組型別的進入點可以編譯，呼叫時才終止 App；建置檢查看不出來。
- 替代／更佳做法：在介面檢查比對隱藏模組的型別，但產生的介面沒有標出哪些是隱藏的。
- 證據：摘要加入沒有測試的函式與方法、名為 `LedgerOrder` 的型別時，兩項測試各自失敗並列出名稱；還原後通過。

### B5 維持 Xcode 直接整合

- 決定：不改用 Swift Export 產生的 Swift package。
- 理由：每次改 Kotlin 都要重新匯出，Debug 與 Release 各一份，容易編到舊的內容。
- 替代／更佳做法：App 之外的專案也要使用共用模組時再評估。
- 證據：Kotlin 官方文件 (以 Context7 查詢)。

### B6 Android App 以 composite build 使用共用模組

- 決定：`14` 採用 `includeBuild("../../shared")`，不把共用模組發佈成套件。
- 理由：在 repo 外的副本實際組出 Debug 與 Release；改共用程式碼後不必先發佈。
- 替代／更佳做法：無。代價是 `apps/android` 的 AGP 版本必須和 `shared` 相同。
- 證據：`:app:assembleDebug` 與 `assembleRelease` 成功；`:app` 沒有宣告 Kotlin 2.5.0 時，AGP 內建的 Kotlin 2.2.10 讀不了共用模組，建置失敗。

### B7 `rootPackage` 只有 `:bridge` 設定

- 決定：從共用外掛移除，只寫在 `:bridge`。
- 理由：這個設定會產生不必寫完整路徑的短名稱。其他模組目前設定了也沒有作用，但那是產生器沒有處理，不是保證；之後的版本若開始處理，`:core-model` 的 `LedgerOrder` 就會和 App 相撞。
- 替代／更佳做法：無。
- 證據：移除後介面摘要沒有改變。

### B8 CI 的每個 job 設時限

- 決定：依目前耗時的兩倍左右設定 (iOS 單元測試最近四次 24 至 32 分鐘，時限 60 分鐘)。
- 理由：取消沒有傳到另一端時，Swift Testing 的時間上限只記錄失敗，不一定能讓測試結束；GitHub 的預設時限是 6 小時。
- 替代／更佳做法：無。
- 證據：拿掉回呼測試的取消處理時，測試在一分鐘記錄失敗。
