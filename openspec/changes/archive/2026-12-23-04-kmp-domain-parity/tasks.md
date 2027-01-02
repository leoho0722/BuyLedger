KMP 遷移第 4 個 change (Phase 1 最後一段)，接在 `03` 之後，分支 `kmp/phase-1-shared-foundation-04` 自 `03` 的分支切出，依賴 `01`、`02`、`03`。合併後 Phase 1 結束，依固定收尾順序從 feature branch 出 2.6.0。

**task 數超過 15 的理由**：19 個。收尾依 `kmp-migration-governance` 的固定順序拆成 4.5 到 4.8，每一步各有使用者確認或外部系統的結果 (PR 的 CI、App Store Connect、實機)，合成一個 task 會讓勾選對不到單一驗證；Kotlin 實作 (3.x) 依主題分段，每段都要接上對照測試並做變異驗證。不另拆 change：收尾必須與實作在同一個 change 內，archive 才排得在實機確認之後。

**分工**：實作者為主對話；審查者規則同 `01` tasks 開頭 (Herdr 內先 `hc ls` 找審查終端，否則派 `opus-xhigh-reviewer` 與 `fable-arch-reviewer` 子代理，主對話同時審查)。

**平行組**：組 A (2.x，改 `apps/ios/BuyLedgerTests/Parity/` 與 `shared/fixtures/parity/`) 與組 B 的 3.1 至 3.3 (改 `shared/core-model/`、`shared/domain/`、`shared/build-logic/`、`shared/bridge/build.gradle.kts`、`shared/bridge/src/iosMain/` (3.2 註冊名稱排序)、`shared/settings.gradle.kts`、`shared/build.gradle.kts`、`shared/gradle/libs.versions.toml`、`.github/workflows/ci.yml`) 改的檔案不重疊，可以平行；3.4 起要讀組 A 錄好的 JSON。熱點檔 `shared/settings.gradle.kts`、`shared/gradle/libs.versions.toml` 與 `shared/bridge/build.gradle.kts` 只在 3.1 改，`shared/build.gradle.kts` 與 `.github/workflows/ci.yml` 只在 3.3 改。4.x 依賴兩組。

**測試命名**：Kotlin 測試依 `<方法>_<情境>_<預期>` (反引號名稱不用)，Given／When／Then，預期值寫字面值。

## 1. 開工閘門

- [x] 1.1 核對前提：分支自 `03` 已 archive 的提交切出 (同一階段內不等前面的 PR 合併)；`01`、`02`、`03` 都已 archive；`shared/fixtures/parity/` 有 `01` 的 10 個 JSON (含 `decimal-arithmetic` 與 `campaign-auto-close`)，且 `01` 的 Swift 公式捨入已合併 (`decimal-arithmetic` 的 `2/3` 為 `0.6666666667`，`quote-pricing` 的 `fee rounded down on a whole converted amount` 費用為 `1`、`whole fee rounded down on a conversion that does not terminate` 費用為 `50`，`insights-stats` 有 `campaigns with equal profits follow the name`)；`03` 的結果表已寫進 `shared/README.md`。讀 `03` 的結果表確認兩項結論：`HIDDEN` 是否生效，以及沒被 `:bridge` 公開 API 提到的宣告不會匯出 (任一不成立時先以 `/spectra-ingest` 改本 change 的 design「值型別在 :core-model，公式在 :domain」與 `02`)。確認 `01` 盤點後，使用者對 15 位以上長小數費率的決定已有紀錄，或盤點筆數為 0 (它是 `07` 公式對照零不符的前提；未決定時照常開工，但寫進紀錄並提醒使用者)。依 spec「Every rollback target build stays installable」記錄回退目標 2.5.0 (422) 的上傳日與到期日，預計 Phase 2 結束前會過期時先續期。驗證：紀錄列出 commit、`spectra list` 結果、`03` 的相關結論、2.5.0 (422) 的兩個日期與判斷。

## 2. 新的 fixture 主題 (Swift 端)

- [x] 2.1 [after: 1.1] (前提成立才開工) 依 design「新增 order-mutation 與 fee-entry-editing 主題」與「去空白經共用函式」在 `apps/ios/BuyLedgerTests/Parity/` 加入 `order-mutation` 的錄製與比對：先讀 `LedgerOrder.merged(with:now:isCardless:)`、`rebuilt(...)` 與各 `renaming*`／`removingCampaign`／`applyingPaymentMethodFlags` 的現行實作列出分支，再為每個分支寫至少一個案例，含備註合併的四個分支 (備註帶頭尾空格、`\t`、`\n`、U+3000 與只有空白的備註)、照片串接順序、比例費用合併後的費率捨入 (含 P 10,000,001 × 3.66% 與 S 9,999,999 × 3.67% 得 `0.0366` 的二次捨入案例，以及兩筆費率都是 3.666% 與只有一筆有計費基準時沿用 `0.03666` 的案例)、頭尾有空格的對帳狀態；名稱只用 ASCII，`now` 與 `isCardless` 改以 `nowEpochMillis` 與 `cardlessPaymentMethods` 輸入。讓 spec「Order mutation and fee editing rules have recorded fixtures」的訂單部分成立。驗證：錄製後產生 `order-mutation.json`；比對模式 0 失敗；變異驗證：暫時改動同名費用的合併規則與備註的分隔行，`order-mutation` 測試各自失敗，還原後 `shasum` 一致。
- [x] 2.2 [after: 2.1] (同一組檔案，依序) 加入 `fee-entry-editing`：`combined(with:on:)`、`replacingValue(withPercentage:)` (含 `4.565`、`-4.565` 這類小數第三位為 5 的值)、`clampedToValidRange()`，以及 `-12.5`、`-12.4`、`12.5` 套用 `FeeRounding` 每個 case 的結果。驗證：比對模式 0 失敗；檢視 JSON 確認負數捨入案例齊全。
- [x] 2.3 [after: 2.2] (同一個 README 要列兩個新主題) 更新 `shared/fixtures/parity/README.md`：主題清單加入兩個新主題、主題對模組的對應 (`decimal-arithmetic` 對 `:core-model`，其餘對 `:domain`)、Kotlin 端的執行指令 (`./gradlew :core-model:allTests :domain:allTests`) 與比對規則 (`Decimal`、比例與月目標百分比完全相等、以匯率換算的金額比到小數 4 位、顯示用比例相對誤差 `1e-12`)。驗證：主對話內容審查，README 的指令實際執行一次。

## 3. Kotlin 實作

- [x] 3.1 [after: 1.1] (前提成立才開工) 依 design「值型別在 :core-model，公式在 :domain」建立 `:domain` 模組與相依：`shared/settings.gradle.kts` 加入 `:domain` (`includeBuild("build-logic")` 在 `02` 已有)；version catalog 加 `kotlinx-datetime` (以 Context7 查最新穩定版與 `Instant` 的現行型別) 與測試用的 `kotlinx-serialization-json`；`:bridge` 以 `implementation` 依賴 `:domain` 並設為 `HIDDEN` (`:core-model` 不設，公開 API 不提到它)；`build-logic` 的 `SwiftInterface` 把 `BuyLedgerSharedDomain` 列為不可產生的模組，並加單元測試 (依 design「`02` 審查移交的項目」)。讓 spec「Domain values and formulas live in separate modules」的模組結構成立。驗證：`./gradlew :domain:dependencies` 只列出 `:core-model` 一個共用模組；`./gradlew checkModuleLayers :bridge:checkSwiftInterface` 通過，`git diff --exit-code shared/bridge/api/` 沒有差異；`./gradlew check` 成功。
- [x] 3.2 [after: 3.1] (`:core-model` 要先有 3.1 的相依) 依 design「值型別在 :core-model，公式在 :domain」、「十進位運算以公式層的捨入為準」、「名稱排序經注入的 NameCollator」、「名稱比對採 Unicode 正規等價」、「去空白經共用函式」與「日曆與時區以值傳入」在 `:core-model` 寫值型別、列舉 (raw value 與 Swift 相同，未知值解析失敗)、`CurrencyCode` (包字串的 value class)、`LedgerDecimal` (`ratio`、`quotient`、`rateFromPercent`、`wholePercent` 與取整函式，回傳值不帶 `DecimalMode`)、去空白函式 (字元集合以 Xcode MCP 的 `DocumentationSearch` 查證並寫進註解)、`LedgerCalendar`、`NameCollator`、`compareCodePoints` 與 `nameKey` (`expect`／`actual`)；iosMain 另寫 `LocalizedStandardNameCollator`，並在 `:bridge` iosMain 的 Koin 模組註冊。讓 spec「Kotlin decimal arithmetic follows one mode aligned with Swift Decimal」、「Shared formulas compare names by canonical equivalence」與「Shared formulas take calendar and time zone as input」的基礎成立。驗證：`:core-model` 單元測試涵蓋每個列舉的 raw value 來回轉換、`archived` 解析失敗、`CurrencyCode` 讀入 `HKD` 照常建構、`ratio(2, 3)` 乘 `123456789012.3456` 等於 `82304526012.34562630041152` (除法結果沒有帶著模式)、`compareCodePoints` 對 U+FF21 與 U+1F600 前者在前、`nameKey` 在兩種 target 把「が」的兩種寫法視為相同；iosTest 斷言 `LocalizedStandardNameCollator` 把 `Item 2` 排在 `Item 10` 之前、`item` 排在 `Item` 之前；`./gradlew :core-model:allTests` 與 `:bridge:checkSwiftInterface` 0 失敗，介面摘要沒有變化 (`LedgerDecimal` 其餘的期望值在 3.4 由 `decimal-arithmetic` 提供)。
- [x] 3.3 [after: 3.2] (要 3.1 的 `includeBuild` 與 `:domain`，以及 3.2 的 `NameCollator` 與 iosMain 實作；兩者都改 `:core-model`) 依 design「fixture 在建置時轉成測試原始碼」在 `shared/build-logic/` 寫 convention plugin `buyledger.parity-fixtures` 與 `generateParityFixtures` 任務 (JSON 依行切成每段不超過 30,000 位元組的字串常數，載入時接回)，在 `shared/build-logic/` 寫主題對模組的對應表與 `checkParityFixtures` 任務 (有單元測試，根專案只註冊並掛在 `check`)，在 `:core-model` 與 `:domain` 套用 plugin，寫 `commonTest` 的載入程式 (解析、欄位比較、失敗訊息)；`commonTest` 另提供 `NaturalAsciiCollator` 給 Android host 使用，`iosSimulatorArm64` 的對照測試改用正式的 `LocalizedStandardNameCollator`；`.github/workflows/ci.yml` 的 `shared-tests` 把 `checkParityFixtures` 加進 ubuntu job 的任務。讓 spec「Fixtures are embedded into the Kotlin test sources at build time」成立。驗證：載入 `insights-stats` 的測試在 Android host 與 `iosSimulatorArm64` 都能編譯執行，接回的文字長度與原檔相同，產生的檔案沒有超過 30,000 位元組的字串常數；連續執行兩次 `./gradlew :domain:generateParityFixtures`，第二次為 up-to-date；改一個 fixture 的空白後再執行，任務重新執行；在 `shared/fixtures/parity/` 暫放一個沒有對應的 JSON，`checkParityFixtures` 失敗並指出檔名；還原後以 `git status --short shared/fixtures` 確認沒有殘留。
- [x] 3.4 [after: 2.1, 2.2, 3.2, 3.3] (2.1、2.2：`order-mutation.json` 與 `fee-entry-editing.json` 由它們錄製；3.2：要用 `LedgerDecimal` 與值型別；3.3：要用 fixture 載入程式) 接上 `:core-model` 的 `decimal-arithmetic`，接上後移除 `:bridge` 的 `normalizeDecimalString` 與只為它存在的測試 (依 design「`02` 審查移交的項目」，更新介面摘要)，讓 spec「The Kotlin decimal normalisation matches the Swift conversion」(MODIFIED) 成立，並在 `:domain` 實作費用與訂單值變換：`FeeBaseAmounts`、費用金額 (`amount(on:)`，取整前先捨入到小數 10 位)、費用編輯 (`combined`、`replacingValue(withPercentage:)`、`clampedToValidRange`)、`OrderFeeEntryResolver`，以及 `merged`、`rebuilt`、各改名、`removingCampaign`、`applyingPaymentMethodFlags`，接上 `fee-entry-resolution`、`fee-entry-editing` 與 `order-mutation`。排在訂單摘要之前，因為 `order-summary` 與 `revenue-attribution` 的案例含合併後與套用付款方式旗標後的訂單。合併的費率：兩筆相同或只有一筆有計費基準時沿用，其餘以 `quotient` 算出加權值後交給 `rateFromPercent`；同名費用與改名的比對經 `nameKey`。驗證：四個主題在 Android host 與 `iosSimulatorArm64` 0 失敗；變異驗證：暫時把 `LedgerDecimal.ratio` 依序改成截斷、10 位有效數字、中點取偶數，`decimal-arithmetic` 的 `2/3`、`7/3`、`12345678905/100000000000` 案例依序失敗；暫時讓加權費率經 `ratio`，二次捨入的案例失敗；暫時拿掉「費率相同時沿用」，3.666% 的案例失敗；新增一個測試斷言基準金額 200 ÷ 3、費率 0.015 的費用以三種取整方式都是 1，暫時拿掉取整前的捨入會失敗；還原後轉綠。一個費用名稱為「が」兩種寫法的合併測試得到一筆費用；暫時把共用去空白函式換成 Kotlin 的 `trim()` 並重跑，記錄 `order-mutation` 是否失敗 (結果寫進紀錄，供判斷兩組字元集合的差異)，還原後轉綠。
- [x] 3.5 [after: 3.4] (`:domain` 依序；案例要用 3.4 的 `merged`、`rebuilt` 與 `applyingPaymentMethodFlags`) 實作 `OrderSummary`、收入歸屬、`isCountedInCategoryBreakdown`、`CampaignSummary` 與開團自動收單 (`Campaign.evaluatingAutoClose`)，接上 `order-summary`、`revenue-attribution`、`campaign-summary` 與 `campaign-auto-close`。驗證：四個主題在兩種 target 0 失敗；變異驗證：暫時讓 `OrderSummary` 少加一項成本，`order-summary` 測試失敗並指出 `totalCost`，還原後轉綠；`grep -rn "DecimalMode(\|\.divide(\|\.trim()" shared/domain/src/commonMain` 沒有結果。
- [x] 3.6 [after: 3.5] (`:domain` 依序) 實作 `DashboardStats` 與 `InsightsStats` (趨勢、成本結構、類別、熱度圖、開團排名)，熱度圖固定週一為一週第一天並以註解寫明，月目標百分比經 `LedgerDecimal.wholePercent`，類別依獲利降冪、同分時以注入的 `NameCollator` 比較名稱 (比較為 0 時經 `compareCodePoints`)，開團毛利排行同分時同樣比較名稱、再比編號的 UTF-8 位元組，分組經 `nameKey`，近期訂單依日期降冪、日期相同時依編號的 UTF-8 位元組順序，接上 `dashboard-stats` 與 `insights-stats`。讓 spec「Shared formulas take calendar and time zone as input」的兩時區、跨月往回推與日光節約案例成立。驗證：兩個主題在兩種 target 0 失敗；`grep -rn "currentSystemDefault\|Clock.System" shared/domain/src/commonMain shared/core-model/src/commonMain` 沒有結果。
- [x] 3.7 [after: 3.6] (`:domain` 依序) 依 design「報價與客戶列從呈現層抽成純函式」實作 `QuotePricing` (外幣只除以匯率一次，不用匯率倒數；國外刷卡支付金額先把商品與當地運費相加再換算，依 `quote-pricing-formula`) 與 `CustomerRows` (含 `CustomerTier`，依消費總額降冪、同分時以注入的 `NameCollator` 比較名稱，比較為 0 時經 `compareCodePoints`，分組經 `nameKey`)，接上 `quote-pricing` 與 `customer-rows`。讓 spec「The Kotlin implementation is verified against the committed fixtures on every target」與「Name ordering in shared formulas is supplied by the platform」完整成立。驗證：12 個主題全部在兩種 target 0 失敗；客戶名為「が」兩種寫法的兩筆訂單合成一列；`:core-model` 的執行案例數等於 `decimal-arithmetic` 的案例數，`:domain` 等於其餘 11 個主題的案例總數 (以測試報告的數字與 `jq '[.cases[]] | length'` 加總比對)。若在未經捨入、`01` 的錄製規則沒涵蓋的除法中間值上不符，依 design「十進位運算以公式層的捨入為準」停下來，紀錄案例與兩端的值，請使用者決定後再勾選。

## 4. 文件與 Phase 1 收尾

- [x] 4.1 [after: 2.3, 3.7] (兩組都完成才寫得完整) 更新 `shared/README.md` (模組結構加 `:domain`、主題對模組的對應、對照測試指令) 與 `shared/CLAUDE.md` (硬規則：除法只經 `LedgerDecimal`、公式不自建 `DecimalMode`、去空白只經共用函式、名稱排序經 `NameCollator`、同名比對經 `nameKey`、同分的最後一鍵經 `compareCodePoints`、日曆與時區以值傳入、新 fixture 檔要加進對應表、Swift 公式改動須同 PR 重錄 fixture 並讓 Kotlin 測試轉綠)。驗證：主對話內容審查；`grep -n "NameCollator\|DecimalMode\|LedgerDecimal" shared/CLAUDE.md` 有結果。
- [x] 4.2 [after: 4.1] (文件定稿後才跑全部驗證) 主對話跑本 change 影響的測試：`cd shared && ./gradlew check` (含 `checkModuleLayers`、`checkSwiftInterface`、`checkParityFixtures`)、iOS 的 `ParityFixtureTests` 與 `TestSuiteIntegrityTests`。驗證：全部 0 失敗且執行數大於 0。
- [x] 4.3 [after: 4.2] (審查已驗證的版本) 審查 (分工見本檔開頭)，範圍為本 change 全部 diff；審查重點包含每個 Kotlin 公式與對應 Swift 實作的分支是否一一對應，以及 `BigDecimal` 的 `/` 運算子沒有出現在 `LedgerDecimal` 以外、以名稱分組或比對的地方都經 `nameKey`。驗證：審查結果與取捨寫進紀錄，必修項目修正後重跑 4.2 受影響的部分。
- [x] 4.4 [after: 4.3] (審查修正後才定稿) 依 root `CLAUDE.md`「文件同步」對照 `git status --short` 逐列檢查。驗證：紀錄逐列寫明結論。
- [x] 4.5 [after: 4.4] (版號提交是 PR 的最後一個提交) 依 design「Phase 1 收尾與 2.6.0」與 spec「Each phase closes in a fixed order」：在 phase branch 把 `MARKETING_VERSION` 改為 `2.6.0`、`CURRENT_PROJECT_VERSION` 改為最大的 build tag 加 1 (先 `git fetch --tags`；App 與兩個測試 target 同步)；4.2 與 4.3 都通過後直接提交、推送並開 PR (`kmp/phase-1-shared-foundation-04` → `features/kmp-3.0.0`)，寫明要先合併的 PR，經使用者同意後由主對話合併，合併後刪除 Phase 1 的分支。驗證：PR 的 CI (含 `shared-tests` 與 `iOS Unit Tests`) 全部通過並合併；`git branch -r` 不再有 `origin/kmp/phase-1-shared-foundation` 開頭的分支。
- [x] 4.6 [after: 4.5] (只從合併後的 feature branch 出 build) 使用者確認後，在 `features/kmp-3.0.0` 執行 `apps/ios/scripts/upload-testflight.sh`，在該提交標腳本印出的 `ios-v2.6.0-b<build>` tag 並推送；App Store Connect 處理完成後，由使用者確認有沒有收到缺少 API 申報 (ITMS-91053) 的通知信，有的話依回報更新 `PrivacyInfo.xcprivacy`，走 `kmp/phase-1-fix-1` 出新 build 號後再進下一步。驗證：`upload-testflight.sh` 以 0 結束；`git tag --points-at HEAD` 列出新 tag；紀錄寫明使用者回報的結果。
- [x] 4.7 [after: 4.6] (要安裝已上傳的 build) 2.6.0 不需要安裝前的裝置備份 (spec「A device backup precedes every build that changes the data flow」的 2.6.0 情境)；使用者安裝 2.6.0 後確認各分頁資料與 2.5.0 相同 (使用者回報)。同時量測：2.5.0 (422) 與 2.6.0 封存檔的 App 大小 (`decisions.md` D12)；`LaunchPerformanceTests` 在同一台 iPhone 17 模擬器上對 `ios-v2.5.0` (以 `git worktree add` 取出) 與 2.6.0 提交各跑一次的啟動時間平均值。實機確認失敗時修正走 `kmp/phase-1-fix-<m>`，確認通過前不進 4.8。驗證：紀錄有使用者的確認、兩個版本的體積 (含 build 號) 與啟動時間。
- [x] 4.8 [after: 4.7] (archive 排在實機確認之後) 從 `features/kmp-3.0.0` 切出短命分支，把 4.7 的量測補進 `shared/README.md`「Swift Export 互通實測」表 (含日期)，直接提交、執行 archive 並開 PR，CI 通過後由主對話合併 (依 spec「Decisions made on the user's behalf are recorded for later review」的修改)。驗證：PR 的 CI 通過並合併；`spectra list` 不再列出本 change；表中有兩個版本的體積、啟動時間、build 號與日期。
  - spectra-exclude: kmp-migration-governance / The earlier pull request changed after the later branch was created | 開發流程規則，沒有可執行的程式
  - spectra-exclude: kmp-migration-governance / No check has been reported yet | 開發流程規則，沒有可執行的程式
  - spectra-exclude: kmp-migration-governance / A change that leaves a behavior incomplete | 開發流程規則，沒有可執行的程式
  - spectra-exclude: kmp-migration-governance / A change of a phase is completed | 開發流程規則，沒有可執行的程式
  - spectra-exclude: kmp-migration-governance / The next change of the same phase starts | 開發流程規則，沒有可執行的程式
  - spectra-exclude: kmp-migration-governance / The next change of the same phase starts / phase branch names | 開發流程規則，沒有可執行的程式
  - spectra-exclude: kmp-migration-governance / The previous pull request is still open | 開發流程規則，沒有可執行的程式
  - spectra-exclude: kmp-migration-governance / The next change of a phase starts while the previous one is open | 開發流程規則，沒有可執行的程式
  - spectra-exclude: kmp-migration-governance / The next phase has an unmet entry gate | 開發流程規則，沒有可執行的程式
  - spectra-exclude: kmp-migration-governance / A fix is needed on main during the migration | 開發流程規則，沒有可執行的程式
  - spectra-exclude: kmp-migration-governance / A stacked pull request is ready to merge | 開發流程規則，沒有可執行的程式；PR #27 至 #30 是第一次照它合併
  - spectra-exclude: kmp-migration-governance / A pull request into main is ready to merge | 開發流程規則，沒有可執行的程式
  - spectra-exclude: kmp-migration-governance / Reviewing the decisions of a change | 同上，`01` 已有的情境
  - spectra-exclude: kmp-migration-governance / A decision that changes a financial formula | 同上，`01` 已有的情境

## 紀錄

代選的決定寫在 `decisions.md`，這裡只記驗證結果。

- **1.1 (2026-12-23)**：前提都成立。
  - 分支自 `03` 的封存提交 `d70f8556` 切出；`01`、`02`、`03` 都在 `openspec/changes/archive/`。
  - `shared/fixtures/parity/` 有 10 個 JSON；`decimal-arithmetic` 的 `2/3` 是 `0.6666666667`；`quote-pricing` 的兩個案例費用分別是 `1` 與 `50`；`insights-stats` 有 `campaigns with equal profits follow the name`。
  - `03` 的兩項結論：`HIDDEN` 生效 (進入點提到這種模組的型別時，呼叫才終止 App)；沒被 `:bridge` 公開 API 提到的宣告不會匯出 (介面摘要沒有 `:core-model` 的段落)。不必改 design。
  - 15 位以上長小數費率：`01` 盤點的是開發機，筆數為 0，但正式記帳資料在另一台手機，要在 `06` 開工前以它的備份再盤點一次。不影響本 change。
  - 回退目標 2.5.0 (422) 的 tag 建於 2026-12-19，以這天為上傳日，90 天後的到期日是 2027-03-19；Phase 2 結束 (2.7.0) 前預計不會過期，`07` 開工時再檢查一次。
- **3.1 (2026-12-23)**：`:domain` 只依賴 `:core-model`，Swift 介面沒有變化。
  - 先寫的測試在改動前失敗 (`SwiftInterfaceTest` 8 個測試中 1 個)，改動後通過；`./gradlew :domain:dependencies --configuration androidCompileClasspath` 列出的共用模組只有 `:core-model`。
  - `checkModuleLayers`、`:bridge:checkSwiftInterface` 與 `./gradlew check` 通過，`shared/bridge/api/` 沒有差異。
  - 套件版本：`kotlinx-datetime` 0.9.1、`kotlinx-serialization-json` 1.13.0 (只給測試)、`kotlin-multiplatform-bignum` 0.4.0。`kotlinx-datetime` 使用標準函式庫的 `kotlin.time.Instant`。
- **3.2 (2026-12-23)**：值型別、列舉與共用函式完成，兩個平台都通過。
  - `:core-model` 在 Android host 與 iOS 模擬器各 32 個測試，`:bridge` 各 3 與 5 個，0 失敗；介面摘要沒有變化。
  - 變異：把 `trimmedWhitespace()` 換成 Kotlin 的 `trim()`，iOS 3 個測試失敗，還原後通過。
- **2.1、2.2 (2026-12-23)**：`order-mutation` 63 個案例、`fee-entry-editing` 51 個案例，錄製後比對 0 失敗。
  - 變異：改動同名費用的合併規則、備註的分隔行，`order-mutation` 各自失敗；還原後檔案雜湊一致。
  - `-12.5`、`-12.4`、`12.5` 對四種尾數處理都有案例。
- **2.3 (2026-12-23)**：README 的 Kotlin 指令 `./gradlew :core-model:allTests :domain:allTests` 實際執行通過；`checkParityFixtures` 沒有列出問題。
- **3.3 (2026-12-23)**：對照檔在建置時轉成測試原始碼，兩個平台讀到同一份內容。
  - `insights-stats` 切成 5 段，最大 29,999 位元組，接回後和原檔相同。
  - 連續執行第二次 `generateParityFixtures` 是 up-to-date；改一個空白後會重新執行。
  - 暫放一個沒有對應的 JSON，`checkParityFixtures` 失敗並指出檔名；移除後通過，`shared/fixtures` 沒有殘留。
  - `NaturalAsciiCollator` 與 `LocalizedStandardNameCollator` 對全部對照檔的名稱兩兩比較，順序相同 (iosTest)。
- **3.4 (2026-12-23)**：四個主題在兩個平台 0 失敗；`normalizeDecimalString` 已移除，介面摘要少了對應的 2 行。
  - 變異：`ratio` 改成截斷、10 位有效數字、中點取偶數，`decimal-arithmetic` 依序在 `2/3`、`7/3`、`12345678905/100000000000` 失敗；加權費率經 `ratio` 時二次捨入的案例失敗；拿掉「費率相同時沿用」時 3.666% 的案例失敗；拿掉取整前的捨入時 `OrderFeeEntryFormulasTest` 失敗。
  - 把共用的去空白函式換成 `trim()`，`order-mutation` 沒有失敗：對照檔用到的空白字元兩者都會去掉。差異由 `:core-model` 的 iOS 測試守 (3.2)。
- **3.5 到 3.7 (2026-12-23)**：12 個主題在兩個平台都是 0 失敗。
  - 執行案例數和對照檔相同：`:core-model` 59，`:domain` 251 (`jq` 加總 310)。
  - 變異：38 個變異全部有測試失敗。第一次有 4 個沒被抓到，補了 2 個對照案例 (同名開團依編號、成本不影響累計消費) 與 2 個 Kotlin 測試 (報價的換算順序) 後都會失敗。
  - `grep` 檢查 `DecimalMode(`、`.divide(`、`.trim()`、`currentSystemDefault` 與 `Clock.System`，都沒有結果。
- **隨機對照 (2026-12-23，額外驗證)**：以固定種子產生 38,100 個隨機案例，先由 Swift 算出結果，再由 Kotlin 在兩個平台計算並逐欄比對，只有 1 個不同 (原因與處理見 `decisions.md` 的 D6)。
  - 涵蓋 12 個主題、14 個時區 (含日光節約從零點開始的 6 個)、負數與 12 位整數的金額；產生案例的程式不提交。
- **沒有自動測試的規格情境 (2026-12-23)**：下列 8 個情境描述的是建置工具的行為或文字搜尋，由指令或既有的檢查驗證，不另寫測試。
  - spectra-exclude: financial-formula-parity / Every case is executed on both targets | 測試報告的案例數，3.7 以 `jq` 加總比對 (59 與 251)
  - spectra-exclude: financial-formula-parity / A fixture file changes | Gradle 的增量建置行為，3.3 實際改檔驗證
  - spectra-exclude: financial-formula-parity / Nothing changed | Gradle 的增量建置行為，3.3 連續執行兩次驗證
  - spectra-exclude: financial-formula-parity / Searching for ad hoc decimal modes | 原始碼搜尋，3.5 與 4.3 執行，沒有結果
  - spectra-exclude: financial-formula-parity / Searching for a fixed ordering rule | 原始碼搜尋，4.3 執行，排序名稱的地方都用 `LookupNameOrdering`
  - spectra-exclude: financial-formula-parity / The Swift merge rule changes without re-recording | 要改動正式程式才能驗證，2.1 的變異驗證執行過
  - spectra-exclude: kmp-shared-module / Inspecting module dependencies | Gradle 的依賴清單，3.1 執行過；依賴方向由 `checkModuleLayers` 持續檢查
  - spectra-exclude: kmp-shared-module / Searching for system time zone access | 原始碼搜尋，4.3 執行，沒有結果
- **4.2 (2026-12-23)**：審查修正之後重跑，全部 0 失敗。
  - `./gradlew check`：`:core-model` 兩個平台各 48 個測試，`:domain` 是 34 (Android host) 與 35 (iOS)，`:bridge` 是 3 與 4；執行的對照案例共 310 個。介面摘要只少了移除的 2 行。
  - iOS：對照檔、`SharedBridge` 與 `SwiftExport*` 的測試，加上 `TestSuiteIntegrityTests` 與 `LayerBoundaryTests`，共 88 個。之後的修改只有 Kotlin 測試、對照測試的共用程式與文件，沒有再跑 iOS。
- **4.3 (2026-12-23)**：範圍為 `d70f8556` 之後的全部改動，審查者都沒有參與實作，每一組的發現再由另一位查證。
  - 第一輪分成 7 組：5 組逐一比對 Swift 與 Kotlin 的公式 (合併與改名、費用帶入與摘要、開團與總覽、分析與客戶、報價與數值)，1 組以 `/code-review` 審查完整 diff，1 組由 `fable-arch-reviewer` 審查架構。
  - 必修 1 項 (3 組各自發現)：iOS 的 `nameKey` 用 Foundation 的 NFC，不會合併韓文「音節加終聲」，同名的客戶與費用會被當成兩個。改用分解形式 (`decisions.md` 的 M8)。
  - 建議修正 5 項：對照測試遇到例外或沒有案例時的處理、根目錄 README 的結構、超過 38 位有效數字的值、系統時區的搜尋字樣、費用帶入與合併付款方式缺少兩種寫法的測試，都已處理。
  - 其餘是低風險的項目：件數改用 64 位元相加、`LedgerDecimal` 的回傳值不帶精度設定、名稱與文件改正；和 Swift 不同但保留的行為寫在 D5、D7、D9，留給之後 change 的寫在 D2、D8、D10。一項「介面檢查可能擋不下 `:domain` 型別」經查證不成立，仍在 `07` 加一個實驗。
  - 複查分 2 組，看修正與第一輪的差異：程式與測試 4 項、文件與規格 7 項，沒有必修。補上兩個 `nameKey` 測試，結果是 NaN 時也會指出案例，三個情境的標記移到真正驗證它的主題；文件改正 D1、D2、D5、D7、D10 與 design。
  - 複查後的變異：兩處名稱比對改回 `==`、拿掉到貨比例的零值保護，在兩個平台都有測試失敗，還原後檔案雜湊一致。
  - 原始碼搜尋：`:domain` 的 `/` 只用在熱度圖的週數與到貨比例，都不是金額；`DecimalMode(`、`.divide(`、`.trim()` 與系統時區、時鐘都沒有結果；分組與比對名稱都經 `nameKey`。
  - 留給之後 change 的項目已寫進暫存中的 `05`、`06`、`07`、`09` 至 `12`，每個 `spectra validate` 通過；`12` 仍有原本就在的 archive 順序提示。
- **4.4 (2026-12-23)**：有影響，已同步。
  - 規則：`shared/CLAUDE.md` 新增公式與對照測試的規則；`.claude/rules/ios-data-layer.md` 補上「改 Swift 公式時一起改 Kotlin」。
  - 結構與指令：根目錄 `README.md`、`shared/README.md` 加入新模組、`checkParityFixtures` 與對照測試的說明；`shared/fixtures/parity/README.md` 加入兩個主題與對應方式。`apps/ios/README.md` 的 `Parity/` 說明仍然正確。
  - 技術棧、外部服務與環境設定沒有變動；CI 只多一個檢查，寫在 `shared/README.md`。
- **4.5 (2026-12-23)**：PR #27 至 #30 依序以 merge commit 合併，每個都鎖定 CI 通過的提交。
  - 合併後 `features/kmp-3.0.0` 的檔案樹與 PR #30 的 `2000dc00` 相同；`origin` 已沒有 `kmp/phase-0-` 與 `kmp/phase-1-shared-foundation` 開頭的分支。
  - `02` 原訂把 feature branch 併進階段分支，這次不需要：四個 PR 一次合併完，沒有還在進行的階段分支。
- **4.6 上傳前的演練 (2026-12-23)**：在合併後的 `features/kmp-3.0.0` (`cc2b3235`) 執行 `upload-testflight.sh --export-only`，以 0 結束，約 7 分鐘；還沒上傳。
  - ipa 是 2.6.0 (423)、只有 arm64、簽章驗證通過，沒有混入對照檔；打包後 App 原始碼與 `shared/` 沒有變動。
  - 隱私申報：比對 2.5.0 (422) 與 2.6.0 的 App 主程式，需要申報理由的系統函式與 Objective-C API 用到的項目相同，Kotlin runtime 沒有新增。App Store Connect 的回報仍要等上傳後確認。
- **4.7 已先量的部分 (2026-12-23)**：
  - 啟動時間 (`LaunchPerformanceTests`，iPhone 17 模擬器 iOS 27.2、Debug、各 5 次)：2.5.0 平均 3.204 秒，2.6.0 (`2000dc00`) 平均 3.202 秒，單次 3.13 到 3.31 秒，沒有差別。
  - 封存檔的大小：App 主程式由 15,274,976 增為 16,775,552 位元組 (約 1.5 MB)，整個 App (所有檔案的位元組加總) 由 18,253,565 增為 19,754,072 位元組。兩份封存檔用同一支腳本、同一種 Release 設定產生，但 2.5.0 用 Xcode 27.2、2.6.0 用 Xcode 27.3，差距不全是 Kotlin 造成的。
- **4.6 上傳 (2026-12-23)**：使用者確認後，從 `features/kmp-3.0.0` (`cc2b3235`) 上傳 2.6.0 (423)，`upload-testflight.sh` 以 0 結束；tag `ios-v2.6.0-b423` 已推送。TestFlight 到期日是 2027-03-23。
  - 上傳前 feature branch 的 CI 全部通過。Shared Tests (Android host) 第一次失敗，原因是 Maven Central 回 429 (請求過多，feature branch 還沒有快取)，不改程式重跑後通過。
  - 上傳時有 4 個缺少 dSYM 的警告，都是 Google 的預編譯框架，2.5.0 (422) 也有同樣的 4 個；App 主程式的 dSYM 與執行檔 UUID 相同。
- **4.6、4.7 使用者回報 (2026-12-23)**：使用者在有正式資料的手機上使用 2.6.0 (423)，回報沒有問題，不需要回退。
  - 事前請使用者確認三項：五個分頁的資料和 2.5.0 相同、新增或編輯的訂單在重開 App 後還在、有沒有收到 ITMS-91053 通知信。使用者整體回報沒有問題，沒有逐項回覆；之後若收到通知信，走 `kmp/phase-1-fix-1` 修正隱私清單。
- **4.8 量測表 (2026-12-23)**：`shared/README.md`「Swift Export 互通實測」補上 App 體積與啟動時間；體積以 1 MB = 1,000,000 位元組四捨五入到小數一位，上傳的封存檔和演練的大小相同。排錯表另補 CI 遇到 429 的處理方式。
- **4.8 收尾 PR 的審查 (2026-12-23)**：範圍為 `cc2b3235` 到第一次封存的 `6d9b20b6`，由沒有參與的 `opus-xhigh-reviewer` 以 `/code-review` 審查。改動只有文件與規格，沒有動到模組、介面、資料歸屬或共用的檔案格式，不需要架構審查。
  - 必修 3 項都是合併規則，已修正 (`decisions.md` D11)：CI 沒有結果時也會符合條件、疊在前一個 PR 上的分支要不要先併入 feature branch 前後矛盾、沒有限制合併的是審查過的提交。
  - 建議 4 項都採用：合併規則限定 PR 的來源並涵蓋封存用的 PR、`06` 等 `07` 一起合併 (D13)、體積註明 Xcode 版本、實測表寫明最後兩列的量法。
  - 低 4 項：使用者回報的寫法、`02` 的 5.4、合併規則在 `CLAUDE.md` 的層級已改；封存檔的 `archived_by` 帶有作者 email，是工具對所有封存檔的固定寫法，和 git 的作者資訊相同，不在本 change 處理。
  - 修正規格時還原第一次的封存，改完再重新封存，沒有直接改正式規格。
  - 複查 (同一位審查者，範圍是上面的修正 `6d9b20b6..e1933a5f`)：再找到必修 2 項、建議 1 項、低 2 項，全部採用。必修是 `06` 與 `07` 的合併條件互相等待，以及「檔案樹和分支切出時相同」的判準會漏掉過期的 CI 結果；建議是審查後的修正沒有複查；低的兩項是 root `README.md` 與 `05` 的說明沒跟上 D13、條件沒寫到發版凍結。
  - 複查的修正同時改正式規格與本 change 的差異檔，沒有重做封存；以腳本比對兩邊的需求內容一致。暫存中的 `05`、`06`、`07`、`13` 一併改寫。
  - 第二次複查 (同一位審查者，範圍 `e1933a5f..5a87ea15` 與暫存中的四處改寫)：沒有必修，建議 5 項。`13` 的合併條文和它的凍結、出版分支衝突，以及 `05` 至 `08` 沒有「審查過的提交」可以比對，這兩項直接改暫存中的計畫；複查的停止條件、`07` 併入 `06` 的分支、檢查前先 `git fetch` 三項由 `05` 修改規格與 `CLAUDE.md`。
- **4.8 合併 (2026-12-23)**：PR #31 的 CI 全部成功 (`UI Regression` 依條件略過)，feature branch 併進來不改變檔案樹，以 `38b5bbe2` 合併；`spectra list` 不再列出本 change。這一條由 `05` 的分支補上。
