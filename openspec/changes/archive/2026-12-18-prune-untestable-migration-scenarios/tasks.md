從 `schema-migration-plan` 主規格移除現行計畫 (floor V16 → target V19) 驗證不了的內容。規格的改動已寫在本 change 的 delta spec，archive 時套用；本檔的任務只負責確認沒有其他地方依賴被移除的內容，以及 delta 套用後的結果。使用者 2026-12-18 要求開本 change，並指定從 `main` (`8fab7828`) 開分支 `features/prune-untestable-migration-scenarios` (已建立，尚未推上遠端)。

平行組與分工 (本 change 不改程式碼、測試或規則檔，沒有實作派工)：

- **組 A (確認依賴)**：1.1、1.2 由主對話執行，都不改檔、互不依賴，可同時進行。
- **組 B (套用結果與審查)**：2.1 在組 A 之後，理由是 1.1 或 1.2 不通過時要先回頭改 delta，2.1 檢查的是改完後的 delta；2.2 在 2.1 之後，理由是審查對象為套用預覽確認過的最終內容。2.2 的審查者依當下 `hc ls` 挑選未參與本 change 的 agent，沒有時派 `opus-xhigh-reviewer` 子代理；主對話同時審查。

## 1. 確認沒有其他地方依賴被移除的內容

- [x] 1.1 確認除了主規格、archive 與本 change 目錄之外，repo 內沒有任何測試、規則檔、SKILL、README 或其他主規格以名稱引用需求「Type-changing migrations preserve values through a custom stage」、情境「Relocating binary payloads preserves them byte for byte」、「Stage kind is settled by test evidence」、「Single-select values migrate into lists」、「On-disk regression covers the custom stage」，也沒有 `spectra-scenario` 標註指向它們。驗證：`git grep --untracked -n -e 'Type-changing migrations' -e 'Relocating binary payloads' -e 'Stage kind is settled' -e 'Single-select values migrate' -e 'On-disk regression covers the custom stage'` 的結果只落在 `openspec/specs/schema-migration-plan/spec.md`、`openspec/changes/archive/` 與 `openspec/changes/prune-untestable-migration-scenarios/` (`git grep` 依 `.gitignore` 略過 `.spectra/` 的規格快照)。命中其他位置時記錄位置並回報，不在本任務內修改。
- [x] 1.2 確認從規格移除的作業規則與作法仍寫在 `.claude/rules/ios-data-layer.md`：「Schema 與遷移」有「改欄位名」、「改既有欄位型別」、「改 `@Model` 類別名」三條與「stage 種類拿不準時，用 `SchemaMigrationTests` 的落地 store 遷移測試判定」，「照片位元組不隨訂單列常駐」有「`@Attribute(.externalStorage)` 對 `[Data]` 陣列不生效」。驗證：內容審視，五處都找得到；任一處不在時回報，補寫規則檔不在本 change 範圍內。

## 2. 規格套用結果與審查

- [x] 2.1 [after: 1.1, 1.2] 確認 delta spec 套用後，「Data preservation across retained migrations」只剩「Opening a store at any retained version…」、「No retained migration stage SHALL drop or corrupt existing rows.」、「When a field is replaced by a new representation…」三句，以及「Orders survive floor-to-target migration」情境與其 V16 → V19 範例，「Type-changing migrations preserve values through a custom stage」整條移除。驗證：`spectra validate prune-untestable-migration-scenarios` 通過；`spectra archive prune-untestable-migration-scenarios --preview --json` 沒有 blocker，套用計畫只列出上述 1 條 MODIFIED 與 1 條 REMOVED；內容審視 delta 的 MODIFIED 區塊與主規格原文，差異只有被刪的欄位改名、儲存位置搬移、階段種類三句與兩條情境；`spectra coverage prune-untestable-migration-scenarios --json` 顯示保留的情境與範例都有測試標註。
- [x] 2.2 [after: 2.1] 審查 delta spec 與 proposal：移除的理由與 proposal「Motivation」逐條對得上，REMOVED 的 **Migration** 指到的需求與規則檔條目確實存在，MODIFIED 沒有漏抄或改動保留的文字。驗證：審查者與主對話各自讀 `openspec/changes/prune-untestable-migration-scenarios/` 全部檔案並比對主規格原文，合併取捨後的處理結果記在本檔尾端，標明每項由誰提出、由誰決定。

## 規劃審查 (2026-12-18)

`opus-xhigh-reviewer` 子代理唯讀審查 proposal、delta spec 與 tasks (使用者指定)，主對話同時審查並逐項查證。使用者選定「全部照修」，並對下方 A 選定「兩句都刪」。

- **必修 1** (審查者提出)：proposal 稱階段種類情境的 THEN 沒涵蓋 V18 → V19 採 `.custom` 的理由，但 THEN 寫了「or when the stage must backfill data derived from existing rows」，而 V18 → V19 的 `willMigrate` 呼叫 `FeeBackfillRecords.fillMissing(in:)` 補完回填，主張不成立。主對話刪除該句。
- **必修 2** (審查者提出)：`[after:]` 沒寫理由、開頭沒寫平行組。主對話補上組 A、組 B 與各 `[after:]` 的理由。
- **建議 A** (審查者提出)：proposal 把二進位搬移寫成「做不到」太廣 (外部儲存只對 `[Data]` 陣列實測不生效)，且刪儲存位置句、留改名句的標準不一致。使用者選定兩句都刪；主對話改寫 Motivation，並把改名句一併移出 MODIFIED。
- **建議 B** (審查者提出)：1.1 的 `grep` 在 harness 內是 shell function，換成 `/usr/bin/grep` 會多命中 `.spectra/snapshots/` 下 8 份規格快照。主對話改用 `git grep --untracked`。
- **建議 C** (審查者提出)：Alternatives 沒列 `spectra-exclude` 前例。主對話補上並寫明否決理由。
- **建議 D** (審查者提出)：決策來源要寫明。主對話在 proposal 與本檔寫明本 change 由使用者要求、各取捨由誰決定。
- **建議 E** (審查者提出)：2.1「三句」實為四句；`spectra coverage` 只列 delta 內的情境，證明不了移除。主對話改列保留的三句 (改名句移除後)，移除與否改以 `archive --preview` 與內容審視確認。
- **建議 F** (審查者提出)：分支狀態過時、REMOVED **Reason** 說整條需求都描述 V10 → V11 不精確。主對話更新分支說明，**Reason** 改寫為第一句是已被涵蓋的通用規則、其餘條文與情境描述 V10 → V11。

## 實作審查 (2.2，2026-12-18)

`hc ls` 沒有 BuyLedger 的審查終端，主對話依開頭分工派 `opus-xhigh-reviewer` 子代理唯讀審查本 change 全部檔案並比對主規格，主對話同時審查；審查前後檔案雜湊一致。兩邊都沒有必修，五項驗收條件都成立。使用者選定「全部照修」，以下由主對話改寫。

- **建議 1** (審查者提出)：被移除需求的第一句還要求型別變更經 custom stage，「資料保存」與「Carried values」只涵蓋保留值，沒涵蓋階段種類。主對話在 REMOVED **Reason** 補上「要求 custom stage 是挑選階段種類，由 **Migration** 指的作法決定」，**Migration** 補上作法含各步驟的階段種類，proposal Motivation 第一項同步補半句。
- **建議 2** (審查者提出)：Alternatives 第一條說改寫後與規則檔「同名欄位不能一步改型別」重複，實際重複的是「資料保存」第一句與「被取代欄位」句。主對話改正重複的對象。
- **建議 3** (審查者提出)：Non-Goals 把需求名稱「CloudKit sync invalidates per-device removal safety」當成情境名稱。主對話補上它的情境「Enabling sync requires re-evaluation」。
- **建議 4** (審查者提出 verify 紀錄的範圍，主對話提出引文出處)：raise-schema-floor-to-v16 的 verify 紀錄只記了 V10 → V11 的殘留，引用的 Non-Goals 出自它的 design.md。主對話在 Motivation 寫明兩者的出處，另說明二進位搬移與階段種類兩條情境由先前的 change 排除或列為缺口。
