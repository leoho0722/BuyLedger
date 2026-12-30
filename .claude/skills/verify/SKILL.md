---
name: verify
description: 在模擬器或實機上實際建置、啟動並操作 BuyLedger，確認改動的行為正確，留下截圖與畫面內容當證據。使用者要求驗證、實測、確認畫面或流程，或改動會影響 iOS／iPadOS 上看得到的行為、需要在提交或回報完成前驗收時使用。只改文件、測試或看不出差異的重構不需要。
argument-hint: "[要驗證的行為或畫面]"
---

# 驗證 BuyLedger

以執行中的 App 確認行為。單元測試、型別檢查、推論與「系統元件本來就會這樣」都不能代替實測。目前只涵蓋 iOS 與 iPadOS。

`ui-automation` 的已知限制見 [`apps/ios/CLAUDE.md`](../../../apps/ios/CLAUDE.md) 的「`ui-automation` 實測」，開始前先讀。iPhone Duo 另讀 `ios-iphone-duo-simulator` skill。

## 1. 列出要驗證的行為

從使用者的要求與 diff 列出 1 至 5 項，每項寫明操作、預期看到什麼、用哪個版面。至少一項是最可能壞掉的情況，例如空資料、載入失敗、取消或重複操作。

- 只驗改動影響到的畫面，不順便巡過整個 App，也不加跑 UI 測試全集。
- 沒有任何看得到的行為時，直接說明不需要實測與理由，不要硬找一個畫面截圖。

## 2. 確認裝置可用

- 預設用 iPhone 17 (iOS 27.2)；改動影響並排版面或 iPad 專屬畫面時，再加 iPad Air 11-inch (M4) (iPadOS 27.2)。
- 使用者指定實機，或行為與硬體有關時，用 iPhone 12，改走「實機」一節。指定的模擬器被佔用時，可以問使用者要不要改用實機。
- 模擬器識別碼以 `.mobilebuildmcp/config.yaml` 的 `simulatorId` 為準，再用 `mobilebuildmcp simulator list` 確認存在。同名裝置有多台而無法判斷時問使用者，不自行改用其他裝置。
- 同一台模擬器一次只給一個工作使用。先查有沒有其他工作：

  ```bash
  ps -axo pid,etime,command | grep -E 'xcodebuild|simctl|cli\.js (simulator|ui-automation)' | grep -v grep
  ```

  有其他工作正在使用時停下來告訴使用者，不結束別人的程序，也不 erase 或關機。其他 session 在兩個指令之間不會出現在清單上，所以模擬器已經開機而不是你開的時，也先問使用者能不能用。

## 3. 建置並安裝 (模擬器)

從要驗證的 checkout 根目錄執行，專案路徑一律明寫：session defaults 可能指向另一個 checkout，會驗到別的分支。

```bash
mobilebuildmcp --log-level error simulator build-and-run \
  --project-path "$PWD/apps/ios/BuyLedger.xcodeproj" \
  --scheme BuyLedger \
  --simulator-id <模擬器識別碼>
```

- 第一次建置要編譯 `shared/`，需要幾分鐘，放在背景執行。
- 新的 worktree 沒有 `Config.xcconfig` 與 `GoogleService-Info.plist`，建置會失敗。只用測試模式驗證時，以範本補上即可；`-n` 避免蓋掉既有的真實設定：

  ```bash
  cd apps/ios/BuyLedger/Resources
  cp -n Config.example.xcconfig Config.xcconfig
  cp -n GoogleService-Info.example.plist GoogleService-Info.plist
  ```

- 驗證期間又改了程式，要重新建置，再從頭驗證受影響的項目。

## 4. 操作並留下證據 (模擬器)

操作一律用 [`scripts/sim-ui.sh`](scripts/sim-ui.sh)，不要另外寫一份。先設定兩個環境變數；`BL_OUT` 放在 repo 之外：

```bash
export BL_SIM=<模擬器識別碼> BL_OUT=<暫存資料夾>
UI=.claude/skills/verify/scripts/sim-ui.sh

$UI launch -BLUITest -BLUITestSeed fullOrders -BLUITestLanguage traditionalChinese
$UI tap 訂單
$UI wait orders.list.root
$UI snap orders.list.row
$UI shot 01-orders
```

**啟動情境**：測試模式 (`-BLUITest`) 使用獨立的測試資料，時間固定，不連外部服務，預設都用它。可用的值以程式碼為準：

```bash
grep -hE '^ +(///|case )' apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedProfile.swift
sed '/static let all/,$d' apps/ios/BuyLedger/App/Testing/Configuration/BLUITestLoadFailure.swift | grep -E '^ +(///|static let )'
grep -nE '"-BLUITest' apps/ios/BuyLedgerUITests/Support/LaunchOptions.swift
```

- 驗證載入失敗用每次都失敗的值 (例如 `orders`)；只失敗一次的值可能在進入目標畫面之前就用掉了。
- 驗證轉場或動畫時加 `-BLUITestKeepViewAnimations`。
- 驗證重開後資料仍在，用 `-BLUITestPersistence persistent`；設定值不會跨啟動保留，要用正式模式驗證。
- 正式模式會讀寫模擬器上的真實資料庫。需要用到時先說明原因，不清除既有資料。
- 匯率、幣別清單、AI 摘要的憑證與模型選單都要連後端，只有正式模式會連。`launch` 會帶入鑰匙圈裡登記過的 App Check debug token，所以清除模擬器後不必重新登記；沒有這個項目時依 [`apps/ios/README.md`](../../../apps/ios/README.md) 的「App Check debug token」請使用者建立，不讀取也不印出內容。

**找元素**：identifier 定義在 `apps/ios/BuyLedgerAccessibilityIDs/`。分頁列的項目在畫面內容裡不一定有 identifier，用標籤點，例如 `tap 訂單`；英文介面用英文標籤。進入某個畫面的路徑，先看 `apps/ios/BuyLedgerUITests/Screens/` 對應的 Page Object。

**每一項都要**：

1. 操作前後各讀一次畫面，以畫面上的文字或數值判斷，不以指令回報成功判斷。
2. 在能看出結果的時間點截圖，並實際打開圖片檢查：文字截斷、重疊與顏色只有圖片看得出來。
3. 結果不符時，用同樣步驟重做一次，再判斷是缺陷還是環境問題。

出現「—」或「尚無可用匯率資料」這類空狀態，代表那段資料沒有載入。不是要驗的情境時，視為失敗訊號。

## 實機

`ui-automation` 與 `sim-ui.sh` 只支援模擬器。實機以暫時的 XCUITest 操作，取代第 3 與第 4 節的指令；選擇情境、檢查截圖與重做的要求相同。

1. 補上第 3 節說的兩個設定檔，再把 [`templates/DeviceVerifyUITests.swift`](templates/DeviceVerifyUITests.swift) 複製到 `apps/ios/BuyLedgerUITests/Tests/`，內容改成這次要驗證的操作。沿用 `Screens/` 的 Page Object，每一步都呼叫 `record` 留下截圖。
2. 以 `mobilebuildmcp device list` 取得 iPhone 12 的識別碼，確認已解鎖，再於背景執行：

   ```bash
   mobilebuildmcp device test \
     --project-path "$PWD/apps/ios/BuyLedger.xcodeproj" \
     --scheme BuyLedgerUITests \
     --device-id <實機識別碼> \
     --extra-args -allowProvisioningUpdates \
     --extra-args -allowProvisioningDeviceRegistration \
     --extra-args -only-testing:BuyLedgerUITests/DeviceVerifyUITests
   ```

3. 從輸出結尾的 `Result Bundle` 匯出截圖，檔名與步驟的對應在 `manifest.json`。測試通過也要打開圖片檢查：

   ```bash
   xcrun xcresulttool export attachments --path <Result Bundle> --output-path <暫存資料夾>
   ```

4. 刪除複製過去的測試檔，以 `git status` 確認沒有留下。

測試模式會清空機上 BuyLedger 的偏好設定，不會動到帳本。只在開發用的 iPhone 12 執行，不裝到使用者存放正式資料的手機，也不裝資料結構比機上更舊的版本。

## 5. 回報

先寫結論：通過、不通過或無法驗證。再用表格列出每一項：

| 行為 | 操作 | 預期 | 實際 | 證據 |
| --- | --- | --- | --- | --- |

- 寫明裝置名稱、系統版本、驗證的 commit，以及有沒有未提交的改動。
- 沒做到的項目標「無法驗證」並寫原因，不改寫成較弱的條件，也不算通過。
- 發現缺陷時附重現步驟。使用者只要求驗證時，不順手修改程式。

## 遇到問題

| 狀況 | 處理 |
| --- | --- |
| 指令逾時或讀不到畫面 | 剛開機或電腦忙碌時常見，用 `uptime` 看負載，稍後重做；已送出的點擊先以 `snap` 確認結果 |
| 指令 90 秒沒有回應 | 先查是否有其他工作在用；沒有時回報模擬器服務卡住，由使用者決定是否重開 |
| 點擊後畫面沒有變化 | 目標可能被分頁列蓋住，先捲動再點；`List` 最後一列仍無反應時，改寫暫時的 XCUITest |
| 要輸入文字或數字 | 數字逐一點軟體鍵盤的按鍵；中文與 iPad 數字改寫暫時的 XCUITest，用完刪除 |
| 只回傳一個元素，但截圖正常 | 模擬器的無障礙服務異常，請使用者同意後再重開模擬器 |
| 需要橫向畫面 | 依 `apps/ios/CLAUDE.md` 使用 Xcode MCP 的 `orientation` |

這份流程寫錯或漏了步驟，導致驗證走錯方向時，在回報中指出要改哪一句，由使用者決定是否更新。
