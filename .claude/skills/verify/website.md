# 驗證官網

[`scripts/website.py`](scripts/website.py) 在本機提供 `apps/website/public/`，網址、找不到頁面的處理與安全性標頭讀自 `deploy.sh` 與 `site.yaml`，和部署後相同；再用電腦的 Chrome 以暫時的設定檔開啟、點連結與截圖，結束時全部關閉。直接開啟檔案，或用一般的靜態伺服器，看不出 Content-Security-Policy 擋下的內容與失效的網址。

```bash
W=.claude/skills/verify/scripts/website.py

$W /privacy 01-zh
$W /privacy 02-en --click English           # 點右上角的語言，應捲到英文
$W '/privacy#en' 03-en-direct               # App 與商店使用的網址
$W /none 04-not-found --click 查看隱私權政策
```

第一次執行會下載 Python 套件。其他參數見 `--help`；改到樣式時另外驗 `--dark`、`--width 1280` 與 `--text-scale 200`，要看整頁時加 `--full`。

輸出的每一項都要確認：

- 請求的狀態碼：頁面是 200，不存在的網址是 404。
- `problems` 是空的：主控台的錯誤、被安全性標頭擋下的內容，以及頁面要求的外部網址都會列在這裡。
- `horizontalOverflow` 是 0，`brokenAnchors` 是空的。
- `fragment` 與 `headingsInView` 是預期的語言。
- 打開截圖檢查版面。

隱私權政策改了內容時，另外對照中英文兩份的段落與生效日期是否一致，以及內容是否符合 App 實際的行為。

做不到的部分：CloudFront、DNS 與憑證要部署之後才看得到，在回報標「無法驗證」。部署由使用者決定，不為了驗證而執行 `deploy.sh`。
