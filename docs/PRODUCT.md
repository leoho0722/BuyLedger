# 產品原則

這份文件說明 BuyLedger 給誰用、取捨時什麼優先、刻意不做什麼。決定要不要做一項功能，或兩種做法都合理時，先看這裡；功能的細節以連結的規格為準。視覺與互動見 [`DESIGN.md`](DESIGN.md)，安全與隱私見 [`SECURITY.md`](SECURITY.md)。

文中的「使用者」是使用 App 的人；要由人決定的事寫「repo 擁有者」。

## 給誰用、解決什麼問題

給[自己做代購的個人](../README.md)：帳本在自己的裝置上，[不需要註冊帳號](../apps/website/public/privacy.html)。

一輪代購是**開團 → 接單 → 收單 → 收款與對帳 → 結團**。一團開始之後，App 主要回答三件事：這一團進行到哪裡、誰還沒付款、扣掉成本後賺多少。開團的進度、分貨與結算都[由訂單算出](../openspec/specs/campaign-management/spec.md)，不要求使用者把同一件事輸入兩次。接單前則用匯率與報價試算決定售價。

## 取捨時什麼優先

### 保住帳本，優先於讓 App 繼續使用

- 帳本打不開時，寧可擋住畫面並說明，也不顯示空的帳本讓使用者繼續記。原本的檔案移開保留、不刪除，而且由使用者確認。見 [`persistence-failure-recovery`](../openspec/specs/persistence-failure-recovery/spec.md)、[`android-app`](../openspec/specs/android-app/spec.md)。
- 分不出哪一份資料才對時，兩份都留著，讓使用者選，不自動清空或合併。見 [iOS 資料遷移規則](../.claude/rules/ios-data-migration.md)、[`legacy-store-import`](../openspec/specs/legacy-store-import/spec.md)。
- 畫面要等寫入成功才改變，不先顯示成已經存好。見 [`order-write-ordering`](../openspec/specs/order-write-ordering/spec.md)。
- 會改變或刪除既有資料的做法由 repo 擁有者決定；資料遷移的提案要寫明資料怎麼保全、怎麼退回。見[儲存庫指引](../CLAUDE.md)、[`kmp-migration-governance`](../openspec/specs/kmp-migration-governance/spec.md)。

### 數字正確，優先於畫面完整

- 算不出來就顯示「—」或說明原因，不以 0 或寫死的數字代替。見[產品政策](../CLAUDE.md)、[`content-truthfulness`](../openspec/specs/content-truthfulness/spec.md)。
- 讀不懂的金額當成資料毀損回報，不猜。見[共用模組規則](../shared/CLAUDE.md)。
- 財務公式由 repo 擁有者決定。覺得公式不合理時，列出現在的算法與影響再問，不自行修改。見[共用模組規則](../shared/CLAUDE.md)的「公式」。

### 使用者輸入的內容，優先於 App 的判斷

- 兩個金額互相矛盾時 (例如折抵大於收款)，說明並擋下儲存，不替使用者改其中一個。其他欄位的處理依各規格。見 [`order-financial-formula`](../openspec/specs/order-financial-formula/spec.md)、[導覽規則](../.claude/rules/ios-navigation.md)。
- 費用在訂單上保存當時的內容，之後改費用項目或訂單來源的設定，不改變已經記下的訂單的金額。更正付款方式的分類是例外：先說明影響幾筆訂單，確認後才重算。見 [`order-fee-items`](../openspec/specs/order-fee-items/spec.md)、[`lookup-management`](../openspec/specs/lookup-management/spec.md)。
- 結團與合併之後仍可以修改訂單，接受數字因此有差異，不鎖住帳本。見 [`campaign-management`](../openspec/specs/campaign-management/spec.md)、[`order-merge`](../openspec/specs/order-merge/spec.md)。
- App 自動改資料是例外，要有明確的規則，而且不蓋掉使用者剛做的選擇。目前的例子是[過了結單日自動收單](../openspec/specs/campaign-management/spec.md)。

### 記帳不依賴外部服務

匯率、AI 摘要與使用紀錄是附加的功能。它們失敗、停用或使用者不同意時，帳本照常使用。新功能不可以讓記帳變成需要連線或同意收集資料才能用。見 [`SECURITY.md`](SECURITY.md)、[隱私權政策](../apps/website/public/privacy.html)、[Android README](../apps/android/README.md) 的「後端主機與 Firebase」。

## iOS 與 Android

兩個平台是同一個產品：**功能、計算結果與文字相同，操作方式可以不同**。

- 新功能兩個平台都做，不在單一平台多加另一邊沒有的功能；計算與規則放在共用模組，不各寫一份。見[產品政策](../CLAUDE.md)、[Android 規則](../apps/android/CLAUDE.md)。
- 預設以 iOS 的行為與文字為準。Android 的做法比較好時，列出來由 repo 擁有者決定，再兩邊一起改。見 [Android 規則](../apps/android/CLAUDE.md)，例子見 [`13-finalize-ios-3-0-0` 的決策](../openspec/changes/archive/2027-01-02-13-finalize-ios-3-0-0/decisions.md)的「使用者的回覆」。
- 只因平台的歷史或裝置而存在的畫面可以例外，例如 iOS 的舊資料遷移與 iPad 雙欄。目前的差異見 [Android README](../apps/android/README.md)。

## AI 摘要的定位

AI 摘要把目前篩選出來的商品明細整理成好讀的文字，是輔助，不是帳本的一部分。規格見 [`ai-order-summary`](../openspec/specs/ai-order-summary/spec.md)。

- **預設關閉，使用者要求時才執行**：使用者在設定看過送出什麼、送給誰，開啟之後才能使用；失敗時只影響摘要畫面。見 [`telemetry-transparency`](../openspec/specs/telemetry-transparency/spec.md)。
- **不交給 AI 計算金額、毛利與匯率**，[一開始就不在範圍內](../openspec/changes/archive/2026-05-28-ai-product-summary/proposal.md)；結果不保存，也[不寫回帳本](SECURITY.md)。
- **只送出整理所需的欄位**。摘要要更豐富時，也不送客戶姓名、備註和照片，見[隱私權政策](../apps/website/public/privacy.html)與 [`SECURITY.md`](SECURITY.md) 的「送到第三方的資料」。

## 刻意不做

- **帳號與網頁版**：曾經做過，產品方向改變後[移除](../openspec/changes/archive/2026-07-10-remove-web-backend/proposal.md)。[現在的後端](../openspec/changes/archive/2026-12-25-01-backend-service/proposal.md)不做帳號，也不接收帳本的內容。
- **macOS 版**：已經[移除](../openspec/changes/archive/2026-07-10-remove-macos/proposal.md)，以減少維護的範圍。
- **廣告、追蹤與出售資料**：[隱私權政策](../apps/website/public/privacy.html)的承諾。
- **重做系統已經有的設定**，例如外觀切換與自己的密碼。見 [`system-setting-deference`](../openspec/specs/system-setting-deference/spec.md)；App 內的[語言設定](../openspec/specs/app-localization/spec.md)是例外。

**還沒決定**：App 內的匯出、備份與雲端同步在 3.0.0 不提供，備份交給系統；之後的版本再討論，不算刻意不做，也還沒有規劃 (repo 擁有者 2027-01-02 決定)。見 [iOS 規則](../apps/ios/CLAUDE.md)的「已裁定的產品決策」與 [`android-backup-and-transfer`](../openspec/specs/android-backup-and-transfer/spec.md)。

## 新功能要符合的條件

先看值不值得加，符合一種就可以 (repo 擁有者 2027-01-02 決定)：

- repo 擁有者自己的代購流程真的遇到過。
- 上架後有其他使用者要求。

值得加的功能，下面的條件仍然都要成立：

1. 兩個平台都能提供。
2. 沒有資料、失敗或離線時，畫面能誠實說明，記帳不受影響。
3. 不會遺失或悄悄改變既有的帳本。
4. 新的財務公式、外部服務，或改變與刪除既有資料的做法，已經由 repo 擁有者決定；送出裝置的資料寫進[隱私權政策](../apps/website/CLAUDE.md)與 [`SECURITY.md`](SECURITY.md)。
