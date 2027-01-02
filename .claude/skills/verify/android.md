# 驗證 Android

[`scripts/android.py`](scripts/android.py) 開啟既有的模擬器，建置、安裝並操作 App。模擬器以唯讀方式開啟，安裝的 App、帳本與設定在關閉後全部消失，不會改到 AVD，也不影響其他工作。只用模擬器，不安裝到手機。

```bash
A=.claude/skills/verify/scripts/android.py

$A boot                     # BuyLedger_API_36；要驗最新版時用 $A boot BuyLedger_API_37_2
$A build                    # 改了程式就重新執行 build 與 install
$A install
$A seed fullOrders          # 以測試資料取代帳本
$A launch                   # 重新開啟 App，並略過第一次的同意頁
$A snap                     # 列出畫面元素
$A tap 訂單
$A wait BL-2604-018
$A shot 01-orders
$A logs                     # 當機紀錄與 App 的警告
$A stop
```

- 已經有別的模擬器在執行時 `boot` 會拒絕。那是其他工作開的，等它結束，不要關掉它；急著要結果時告訴使用者。
- 第一次 `build` 要編譯 `shared/`，需要幾分鐘，可以和 `boot` 同時進行。建置時不帶入後端與 Firebase 的設定，所以 App 不會連到任何後端。
- 驗證期間又改了程式，要重新建置與安裝，再從頭驗證受影響的項目。

## 選擇情境

- **資料**：`seed` 的名稱和 iOS 的 `-BLUITestSeed` 相同，內容說明在 [`SeedProfile.kt`](../../../shared/debug-support/src/commonMain/kotlin/com/leoho/buyledger/shared/debugsupport/SeedProfile.kt)。日期由模擬器的時間往前推算；要固定時，先以 `clock 2026-04-30T00:00:00Z` 改模擬器的時間再 `seed` (只有 `BuyLedger_API_36` 能改)。空的帳本用 `empty`。
- **第一次安裝的同意頁**：`reset` 之後以 `launch --keep-consent` 開啟。
- **重新開啟後資料仍在**：再執行一次 `launch`，帳本不會改變。
- **語言**：`$A language en`，再 `launch`；看完以 `$A language zh-TW` 改回，後面的步驟都以中文找元件。
- **深色外觀**：`$A adb shell cmd uimode night yes`。
- **字級**：`$A adb shell settings put system font_scale 1.5`。
- **旋轉**：`$A adb shell settings put system accelerometer_rotation 0`，再 `settings put system user_rotation 1`；直向是 `0`。

## 找到畫面與元件

畫面還在開發，版面會改變，所以每一步都先 `snap` 再決定要點什麼，不照記下來的座標或順序操作：

- 每個功能的畫面在 `apps/android/app/src/main/kotlin/com/leoho/buyledger/ui/<功能>/`，分頁的名稱與順序在 `ui/navigation/AppTab.kt`。由哪裡進入一個畫面，看 `ui/navigation/` 的 Coordinator，或 `app/src/androidTest/` 裡同名功能的測試。
- 按鈕與欄位以畫面上的文字或無障礙說明來找，文字在 `app/src/main/res/values/strings.xml`，和 iOS 相同。只有圖示的按鈕也有說明，例如「返回」。
- 同樣的文字有多個時，`tap` 會列出它們，改用 `ref` 指定；每次操作之後 `ref` 會重新編號，要先 `snap` 再使用。
- 沒有列出的元素多半在畫面外：對標示 `scrollable` 的元素執行 `swipe <ref> up`，再 `snap`。
- 種子的訂單編號、客戶與開團名稱見 `app/src/androidTest/` 的 `SeedFixtures.kt`。

輸入時先點欄位。數字用 `type` 逐鍵輸入，文字 (含中文) 用 `fill` 取代整個欄位，最後以 `key back` 收起鍵盤。

`snap` 的第 6 欄是狀態，訂單列與卡片的金額在這裡。它和畫面顯示的文字來自不同的程式，所以改到金額時兩邊都要看：截圖裡的數字，以及 `snap` 的數字。截圖有、`snap` 沒有的內容，TalkBack 也可能讀不到，列為要回報的發現。

## 沒有辦法從外面操作的情況

注音的組字、照片挑選與讀寫失敗，改跑 `app/src/androidTest/` 對應的測試，並在回報寫明是以測試確認。

## 做不到的部分

- 匯率、幣別清單與 AI 摘要的真實內容：需要後端與登記過的 App Check token。這裡只能確認沒有資料時的畫面，有資料的畫面以 instrumented 測試的替身確認。
- Play Integrity、實體相機與指紋感測器：沒有 Android 實體機。
- 縮減過的 Release 才有的問題：依 [`apps/android/README.md`](../../../apps/android/README.md) 執行 `:optimized-test`。

## 遇到問題

| 狀況 | 處理 |
| --- | --- |
| `建置失敗`，訊息指出 `VerifySeed.kt` | 測試的工具 (`TestInstallation`、`withMockPlatform`) 改了參數，跟著更新它 |
| `種子沒有寫入` | 先確認 `install` 裝的是同一次 `build` 的產物，再看列出的測試失敗原因 |
| 點擊後畫面沒有變化 | 目標可能被分頁列或鍵盤蓋住，截圖確認，先捲動或 `key back` 再點 |
| `讀不到畫面` | 畫面有持續的動畫時常見，稍後再試；仍然讀不到時以 `shot` 確認畫面 |
| `logs` 列出 `hiddenapi` 或 `Verification of` | 系統的訊息，不是 App 的問題 |
| `logs` 列出 App 沒有回應 | 先以 `uptime` 看電腦的負載，負載降低後重做同一步；仍然發生才是缺陷 |
