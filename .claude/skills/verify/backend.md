# 驗證後端

[`scripts/backend.sh`](scripts/backend.sh) 在本機編譯並執行 `cmd/api` 與 `cmd/refresh-rates`，以 HTTP 接收請求。路由、驗證、資料讀寫、換取 token 與加密都是正式的程式；DynamoDB、Secrets Manager、STS、Anthropic、Firebase 的公鑰與匯率服務是替身，資料放在記憶體。只需要 Go、`jq` 與 `curl`，不需要帳號。

```bash
B=.claude/skills/verify/scripts/backend.sh

$B start                                  # 編譯並啟動；改了程式就重新執行一次
$B call GET /v1/exchange-rates/TWD        # 還沒有資料，應回 503 rates_unavailable
$B refresh                                # 執行一次匯率更新
$B call GET /v1/exchange-rates/TWD        # 200
$B smoke                                  # 走完四條路由，並解開 AI 摘要的憑證
$B stop
```

路由、欄位與錯誤代碼以 [`shared/backend-contract/README.md`](../../../shared/backend-contract/README.md) 為準。

## 依改動選擇要驗的情況

| 改動 | 至少要驗 |
| --- | --- |
| 身分驗證 | `call GET /v1/currencies <token>` 的 `none` 是 401 `app_check_required`；`expired`、`other-app`、`other-project`、`forged` 都是 401 `app_check_invalid`，回應不說明哪一項檢查沒過，原因只在 `log` |
| 匯率 | 更新前後各讀一次；`fault rates-down` 之後 `refresh '{"force":true}'` 失敗，但原本的資料仍讀得到 |
| AI 摘要的憑證 | `smoke`；重新 `start` 之後先 `fault ai-provider` 再送請求，應回 503 (已經換到的 token 會留在記憶體，不重新啟動看不出失敗) |
| 請求內容的檢查 | `call POST /v1/ai-credentials valid '<內容>'`，可以用的內容見契約的 `ai-credentials-request.json` |
| 錯誤處理 | `fault database` 之後讀取，應回 500 `internal`；以 `fault none` 恢復 |

`refresh` 預設的 `{}` 和排程相同，資料沒有到期就不查詢匯率服務；要觀察查詢的結果時用 `{"force":true}`。

每一項都留下請求、完整的回應 (狀態碼、標頭、內容) 與對應的 log，例如 `$B call … | tee "$BL_OUT/01-rates.txt"`。log 與回應不可以出現 token、Key 或雲端資源的名稱。替身的 Key 與資源名稱都以 `example-` 或 `arn:` 開頭，App Check token 以 `eyJ` 開頭，所以下面的指令應該沒有輸出；存下來的回應也同樣檢查，只有 AI 摘要換到的憑證例外：

```bash
$B log | grep -E 'example-|arn:|eyJ'
```

`app-check-keys`、`identity` 與 `ai-provider` 換到的公鑰和 token 會留在記憶體，這三種失敗要在 `start` 之後、第一次請求之前設定，否則看不出效果。

## 做不到的部分

- API Gateway 的速率限制、Lambda 的逾時、IAM 權限與 `infra/` 的模板：只有部署到測試環境才看得到，在回報標「無法驗證」，不為了驗證而推送會觸發部署的分支。
- 真的 App Check、Anthropic 與匯率服務是否接受我們的請求：替身依目前的程式與契約撰寫，外部服務改變時看不出來。
- App 連到這個後端：App 只用 HTTPS 連線，也需要真的 App Check token。App 的匯率與 AI 摘要畫面用各平台的替身驗證。

## 遇到問題

| 狀況 | 處理 |
| --- | --- |
| 編譯失敗，訊息指出 `.claude/skills/verify/backend/` | 後端的組裝函式或測試替身改了參數，跟著更新那裡的進入點 |
| `沒有啟動` | 訊息是 API 的 log；設定不完整時會指出環境變數的名稱，新增的變數要加進 `backend/api_main.go` |
