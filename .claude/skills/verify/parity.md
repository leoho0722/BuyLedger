# 確認兩個平台的結果一致

兩個 App 的資料庫由同一個共用模組讀寫，檔案格式相同。做法是把 iOS 的測試帳本原封不動放進 Android，兩邊固定在同一個時間，再比對同一個畫面的文字與數字。公式本身由 `shared/` 的測試與對照檔確認，這裡確認的是畫面實際顯示的結果。

兩台模擬器不同時操作，先做 iOS，停止 App 之後才開 Android。

## 1. iOS：記錄畫面並取出帳本

依 [`ios.md`](ios.md) 確認裝置、建置與啟動，時間明確指定：

```bash
$UI launch -BLUITest -BLUITestSeed campaignsWithOrders -BLUITestLanguage traditionalChinese \
  -BLUITestNow 2026-04-30T00:00:00Z
```

在要比對的畫面各執行一次 `snap` 與 `shot`，`snap` 的輸出另存成檔案，例如 `$UI snap >"$BL_OUT/ios-overview.txt"`。要比對修改後的結果時，在這裡先做完修改。

再停止 App，取出帳本：

```bash
mobilebuildmcp simulator stop --simulator-id "$BL_SIM" --bundle-id com.leoho.BuyLedger
find "$HOME/Library/Developer/CoreSimulator/Devices/$BL_SIM/data/Containers/Data/Application" \
  -path '*BuyLedgerUITest*' -name BuyLedger-shared.db -exec ls -lT {} +
# 目的地已經存在時不複製，兩份帳本會混在一起；換一個名稱
[ ! -e "$BL_OUT/ios-ledger-1" ] && cp -R <最新的那一個所在的目錄>/ "$BL_OUT/ios-ledger-1"
```

`.db` 只有幾 KB 是正常的，內容多半還在旁邊的 `-wal`，所以要複製整個目錄。路徑一定要含 `BuyLedgerUITest`：沒有的那一份是正式模式的帳本，不可以取出。iOS 的模擬器不關機，原因見 `SKILL.md`。

## 2. Android：放進同一份帳本

```bash
$A boot BuyLedger_API_36                # 只有它能固定時間
$A install
$A clock 2026-04-30T00:00:00Z
$A import "$BL_OUT/ios-ledger-1"
$A launch
$A snap >"$BL_OUT/android-overview.txt"
```

第一次要先 `build`，步驟見 [`android.md`](android.md)。iOS 的測試模式固定在 GMT，`boot` 也把 Android 設成 UTC，兩邊的時區相同。

## 3. 比對

每個畫面各列一張表，逐項寫出兩邊的原文：

| 畫面與項目 | iOS | Android | 相同 |
| --- | --- | --- | --- |

- 至少比對：總覽的金額與筆數、訂單清單的順序與每筆金額、一筆訂單詳情的成本明細、一個開團的應收與已收、分析的總計與排行。只改到其中一部分時，比對改到的部分。
- 金額、百分比、筆數、名稱與排序要逐字相同。日期也要相同；只有列在 `formatting-cases.json` 的 `androidDifferences` 的差異才允許。
- `snap` 只列出畫面上看得到的部分，兩邊都要捲動到相同的內容；`snap` 沒有列出的數字以截圖比對。
- 版面、圖示與操作方式可以不同。一邊沒有的欄位寫「沒有」，不當成不一致，但要在回報列出。
- 不一致時，先確認兩邊的時間、時區、語言與篩選條件相同，再判斷是缺陷。

反過來要確認 Android 寫入的內容時，在 Android 操作之後以 `export` 取出帳本，用 `sqlite3` 讀取改到的那幾筆，和在 iOS 做相同操作之後的帳本比對。
