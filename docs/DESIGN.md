# 設計原則

這份文件說明 iOS、Android 與官網共用的設計原則，以及原則互相衝突時怎麼選。元件、token 與數值以各平台的規則和 `openspec/` 的規格為準：

- iOS：[Design System](../.claude/rules/ios-design-system.md)、[無障礙與本地化](../.claude/rules/ios-accessibility-localization.md)、[導覽](../.claude/rules/ios-navigation.md)
- Android：[平台指引](../apps/android/CLAUDE.md)的「畫面與字串」
- 官網：[網站指引](../apps/website/CLAUDE.md)

做什麼、不做什麼見 [`PRODUCT.md`](PRODUCT.md)。

## 視覺

- **外觀來自 LeoKit，三個地方看起來是同一個產品**：顏色、字級、間距與圓角優先用它的 token，畫面不自己寫數值。LeoKit 不提供的顏色與元件 (例如分類色與圖表) 用 App 的設計系統；它的元件不足或有缺陷時，回 LeoKit 修正再升版，不在 App 內複製一份。見 [`leokit-adoption`](../openspec/specs/leokit-adoption/spec.md)。
- **狀態色只表達狀態**：成功、警告與危險不拿來分辨類別或名次。正常進行中的狀態不用警告色。見 [`interface-consistency`](../openspec/specs/interface-consistency/spec.md)、[`leokit-adoption`](../openspec/specs/leokit-adoption/spec.md)、[iOS Design System](../.claude/rules/ios-design-system.md)。
- **主次用字級與字重區分，不自己降低文字的不透明度**：次要文字用設計系統的次要文字色，有資訊的文字對比都要達到 4.5:1。見 [`color-system-foundation`](../openspec/specs/color-system-foundation/spec.md)、[`design-system-color-contrast`](../openspec/specs/design-system-color-contrast/spec.md)。

## 互動

- **操作方式照各平台的習慣**：sheet 或全螢幕、滑動刪除或按鈕、返回的方式都可以不同；文字與行為要相同。見[產品政策](../CLAUDE.md)。
- **系統已經提供的能力不重做**，除非它確實做不到需求：自製的版本常常少了聽寫、鍵盤操作或朗讀，而且看畫面不會發現。LeoKit 或 App 的設計系統有對應的元件時用那一個，兩邊都有時依各平台的規則；要改外觀時用系統的樣式擴充點。見 [`system-component-preference`](../openspec/specs/system-component-preference/spec.md)。
- **不讓使用者重打**：儲存失敗時表單留在原地並保留輸入；有還沒儲存或套用的修改時，先問再關。例外以規格與決策紀錄寫明的為準，例如 iOS 從訂單表單推入的新增選項頁，以及輸入 AI 金鑰的畫面按取消時。見 [`shared-presentation-store`](../openspec/specs/shared-presentation-store/spec.md)、[`sheet-dismissal-safeguard`](../openspec/specs/sheet-dismissal-safeguard/spec.md)、[`sheet-nested-presentation`](../openspec/specs/sheet-nested-presentation/spec.md)、[`13-finalize-ios-3-0-0` 的決策](../openspec/changes/archive/2027-01-02-13-finalize-ios-3-0-0/decisions.md)。
- **打斷的程度和後果相稱**：無法復原的刪除與狀態改變先確認；在還沒儲存的草稿裡移除內容 (例如照片) 不問。表單以外的單次操作失敗，用要按掉的視窗；成功需要告知時只短暫提示，不多一次點擊。見 [`destructive-action-safeguard`](../openspec/specs/destructive-action-safeguard/spec.md)、[`irreversible-action-safeguard`](../openspec/specs/irreversible-action-safeguard/spec.md)、[`order-write-ordering`](../openspec/specs/order-write-ordering/spec.md)、[`campaign-write-ordering`](../openspec/specs/campaign-write-ordering/spec.md)、[PR #103](https://github.com/leoho0722/BuyLedger/pull/103)。
- **畫面只說真的事**：讀取中、失敗與沒有資料是三種不同的狀態；失敗時在同一個畫面說明原因，再試可能成功就提供重試，不可能就說明可以怎麼做；沒有作用的開關不顯示。見 [`honest-state-feedback`](../openspec/specs/honest-state-feedback/spec.md)、[`content-truthfulness`](../openspec/specs/content-truthfulness/spec.md)。

## 無障礙

- **字級放大時改變排列，不把字縮回去**：並排改成上下、多欄改成單欄。見 [`dynamic-type-adaptation`](../openspec/specs/dynamic-type-adaptation/spec.md)。
- **手勢都有看得見的替代入口**，可以點的範圍也要夠大。見 [`gesture-and-target-affordance`](../openspec/specs/gesture-and-target-affordance/spec.md)、[`control-touch-target`](../openspec/specs/control-touch-target/spec.md)。
- **朗讀和畫面說同一件事**：一列讀成一句，裝飾不讀，圖表要有摘要。見 [`assistive-element-grouping`](../openspec/specs/assistive-element-grouping/spec.md)、[`chart-accessibility`](../openspec/specs/chart-accessibility/spec.md)。
- **動畫遵循系統的「減少動態效果」**。見 [`motion-preference-adaptation`](../openspec/specs/motion-preference-adaptation/spec.md)。

## 文案

- **用使用者看得懂的詞**：說「帳本」，不說資料庫；錯誤訊息說明發生什麼、使用者可以做什麼，技術細節只寫進 log。見[產品政策](../CLAUDE.md)、[`content-truthfulness`](../openspec/specs/content-truthfulness/spec.md)。
- **兩個平台用同一份文字**，正體中文與英文一起寫；使用者輸入的名稱照原文顯示。見 [`app-localization`](../openspec/specs/app-localization/spec.md)、[Android 規則](../apps/android/CLAUDE.md)。
- **會傳出資料的功能，在動作發生的地方說明送出什麼、送到哪裡**，不只寫在政策裡。見 [`telemetry-transparency`](../openspec/specs/telemetry-transparency/spec.md)。

## 官網

官網目前的用途是讓人讀隱私權政策，內容要和 App 實際的行為一致。不加腳本、cookie、表單與外部資源：政策沒有說明的事，網站自己也不做。見[網站指引](../apps/website/CLAUDE.md)。

## 互相衝突時怎麼選

| 衝突 | 選擇 | 依據 |
| --- | --- | --- |
| 兩個平台一致，或符合平台習慣 | 呈現與手勢選平台習慣；文字、數字與結果選一致 | [產品政策](../CLAUDE.md) |
| 平台的設計指南，或 repo 擁有者已經決定的做法 | 已經決定的做法，不以指南為由改回來 | [Design System](../.claude/rules/ios-design-system.md) 的「系統元件與互動」(清單選取的列) |
| LeoKit 的外觀，或讀得清楚 | 讀得清楚。LeoKit 的顏色組合也要通過對比檢查 | [Design System](../.claude/rules/ios-design-system.md) 的「LeoKit」 |
| 文字不縮小，或金額不斷行 | 先改排列；獨占一行仍放不下時，只有金額可以縮小，因為斷開的數字更容易讀錯 | [無障礙與本地化](../.claude/rules/ios-accessibility-localization.md) |
| 少一個步驟，或避免遺失 | 無法復原，或會失去還沒儲存或套用的修改時多問一次 | 上面「互動」的規格 |
| 畫面好看，或內容屬實 | 內容屬實。沒有資料時不畫空的圖表 | [產品政策](../CLAUDE.md) |
