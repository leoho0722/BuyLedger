## Summary

從 `schema-migration-plan` 主規格移除現行遷移計畫 (V16 → V19) 驗證不了的內容：整條 V10 → V11 型別轉換需求 (含兩條情境)，以及「資料保存」需求內的二進位資料搬移、階段種類兩條情境與欄位改名、儲存位置搬移、階段種類三句。只改規格，不改程式碼。

## Motivation

`raise-schema-floor-to-v16` 把 floor 提高到 V16 後，`spectra coverage` 列出 V10 → V11、二進位資料搬移與階段種類共四條情境沒有任何測試，而且在現行計畫下也寫不出測試。該 change design.md 的 Non-Goals「不清理主規格中 V10 → V11 的既有殘留需求與情境 (V10 早已不在計畫內)，只在改到的需求內不再往上加內容」只限制它自己的範圍，tasks.md 的 verify 紀錄把其中 V10 → V11 的殘留記為「未處理，待使用者決定」；二進位資料搬移與階段種類兩條情境則已被先前的 change 排除過或列為缺口 (見 Alternatives 的 `spectra-exclude`)。使用者 2026-12-18 要求開本 change 處理。

- **「Type-changing migrations preserve values through a custom stage」**：第一句是通用的型別變更規則，其餘條文與兩條情境都在描述 V10 → V11 階段，情境要求以 V10 store 開啟並斷言轉換結果。V10 在 floor 升到 V13 時 (`campaign-calendar-reminder`) 就移出計畫，現在的測試沒辦法以計畫建出並遷移 V10 store。第一句要求保留值的部分已由「Data preservation across retained migrations」的「被取代欄位」句與「Carried values stay in the store between migration closures and stages」涵蓋；要求經 custom stage 則是挑選階段種類，與下方階段種類句同理，各步驟該用哪種階段寫在規則檔「Schema 與遷移」的「改既有欄位型別」與其後的階段對照。
- **二進位資料搬移的句子與情境「Relocating binary payloads preserves them byte for byte」**：這是 `schema-v17-storage-cleanup` 為照片改走外部儲存而寫的。該 change 的 design D3 實測後發現 `@Attribute(.externalStorage)` 對 `[Data]` 陣列不生效，所以 V17 沒有加這個屬性選項，計畫裡沒有任何階段搬移過儲存位置，情境的前提在現行計畫建不出來。句中的「位元組不變」已由「資料保存」第一句 (保留每筆紀錄與欄位值) 涵蓋，照片位元組在遷移後不變也已由 V16 → V19 範例驗證；「不必重寫既有列」只在搬移儲存位置的階段有意義，之後真要搬移時由引入它的需求自己規範。
- **階段種類的句子與情境「Stage kind is settled by test evidence」**：這是挑選階段種類的作業規則，不是 store 的可觀察行為，沒有測試能驗證它。同一條規則已寫在 `.claude/rules/ios-data-layer.md`「Schema 與遷移」(「stage 種類拿不準時，用 `SchemaMigrationTests` 的落地 store 遷移測試判定，不憑文件推測」)，連同各類改動該用哪種階段的對照。
- **欄位或主檔改名的句子**：計畫內已沒有執行改名的階段 (規則檔「改欄位名」條目)，這句沒有情境也測不到；改名後保留值已由「資料保存」第一句涵蓋，改欄位名與改 `@Model` 類別名的作法寫在規則檔。

規格裡留著驗證不了的內容，會讓之後每個修改這條需求的 change 在 verify 時回報同樣的覆蓋缺口，也讓讀者誤以為計畫仍有這些階段。

## Proposed Solution

在本 change 的 `schema-migration-plan` delta spec：

- 以 REMOVED 移除「Type-changing migrations preserve values through a custom stage」整條需求，**Migration** 指向涵蓋通用規則的兩條需求與規則檔。
- 以 MODIFIED 改寫「Data preservation across retained migrations」：刪除欄位改名、儲存位置搬移、階段種類三句與「Relocating binary payloads preserves them byte for byte」、「Stage kind is settled by test evidence」兩條情境。保留的「Opening a store at any retained version…」、「No retained migration stage…」、「When a field is replaced by a new representation…」三句，以及「Orders survive floor-to-target migration」情境與 V16 → V19 範例逐字不改，既有測試上的 `spectra-scenario` 標註不受影響。

archive 時這份 delta 套用到主規格。

## Non-Goals

- 不改程式碼、測試、規則檔、SKILL 或 README：被移除的作業規則、改名作法與外部儲存對 `[Data]` 不生效的實測結論都已在規則檔。
- 不處理其他規格內同類的殘留，例如 `order-photo-attachments` 的「Order photo bytes live outside the order row」(同樣源自外部儲存的構想，但它有「框架不支援時讀取路徑仍要排除照片」的退路條款)，也不清理本規格其他沒有測試標註的情境 (如「CloudKit sync invalidates per-device removal safety」需求的「Enabling sync requires re-evaluation」、「A later release can still open the preserved store」)。這些需要逐條判斷，另開 change。
- 不更新 `schema-migration-plan` 的 Purpose 樣板文字。

## Alternatives Considered

- **把四條情境改寫成通用、未來適用的規則**：例如把 V10 → V11 需求改成「任何型別轉換都要保留值」。否決：改寫後仍沒有現行階段可測，覆蓋缺口不會消失，而且「保留值」與「資料保存」第一句、「被取代欄位」句重複，型別變更的作法已在規則檔「改既有欄位型別」。(主對話決定)
- **把階段種類改寫成「計畫內每個階段都有落地 store 測試跨越」**：這是可驗證的，但「On-disk migration regression coverage」已要求從 floor 開到 target 的落地測試，等於跨越每個階段，再加一條是重複。(主對話決定)
- **只刪情境、保留改名與儲存位置搬移兩句，作為之後改名或搬移時要守的約束**：否決，兩句都沒有現行階段可測，約束內容已由「資料保存」第一句與規則檔涵蓋。(使用者 2026-12-18 選定兩句都刪)
- **以 `spectra-exclude` 排除，不改規格**：`02-fee-items-and-lookups` 的 tasks.md 已用 `spectra-exclude` 排除過二進位搬移與階段種類兩條情境，但排除只對當次 change 有效，`04-remove-legacy-fee-fields` 修改同一條需求時又把它們列為缺口。否決：每個修改這條需求的 change 都得重記一次。(主對話決定)

## Impact

- Affected specs: schema-migration-plan
- Affected code: none (只改規格)
