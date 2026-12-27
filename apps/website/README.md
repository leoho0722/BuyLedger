# BuyLedger 網站

放在 <https://buyledger.leoho.app> 的靜態網頁，目前只有隱私權政策 (`/privacy`)，App 與商店頁面會連到它。首頁也顯示同一頁，其他路徑顯示「找不到頁面」。

頁面存在 S3 的私有 bucket，由 CloudFront 提供。`leoho.app` 的 DNS 在 Cloudflare，只有 CNAME 指向 CloudFront，流量不經過 Cloudflare 的代理。

## 專案結構

```text
apps/website/
├── public/              # 頁面與樣式；檔名和網址的對應寫在 scripts/deploy.sh
│   ├── privacy.html     # 隱私權政策，中文在前、英文在後，英文的網址是 /privacy#en
│   ├── not-found.html
│   ├── style.css        # LeoKit 的 token 與元件樣式，只放用到的部分
│   └── icon.png         # 由 iOS 的 App 圖示縮小
├── infra/site.yaml      # CloudFormation 模板：憑證、bucket、CloudFront 與安全性標頭
└── scripts/deploy.sh    # 更新 AWS 資源並上傳頁面
```

## 修改頁面

在本機預覽，開啟 <http://localhost:8000/privacy.html>：

```bash
uv run --no-project python -m http.server 8000 --directory apps/website/public
```

改到模板或腳本時檢查：

```bash
uvx cfn-lint --regions us-east-1 -- apps/website/infra/site.yaml
shellcheck apps/website/scripts/deploy.sh
```

提交並合併之後部署，5 分鐘內生效：

```bash
aws login --profile buyledger
AWS_PROFILE=buyledger apps/website/scripts/deploy.sh
```

## 第一次部署

1. 執行上面的部署指令。它會停在建立憑證，等 DNS 有驗證用的記錄。
2. 在另一個終端機查出那筆記錄：

   ```bash
   arn=$(aws cloudformation describe-stack-resource --profile buyledger --region us-east-1 \
     --stack-name buyledger-website --logical-resource-id Certificate \
     --query StackResourceDetail.PhysicalResourceId --output text)
   aws acm describe-certificate --profile buyledger --region us-east-1 --certificate-arn "$arn" \
     --query 'Certificate.DomainValidationOptions[0].ResourceRecord'
   ```

3. 在 Cloudflare 的 `leoho.app` → DNS → Records 新增它：Type 選 CNAME，Proxy status 選 DNS only。AWS 驗證通過後，第 1 步會繼續執行。這筆記錄要一直留著，憑證靠它自動續期。
4. 部署完成時會印出 CloudFront 的網域。再新增一筆 CNAME：Name 填 `buyledger`，Target 填那個網域，Proxy status 選 DNS only。

- 部署指令最多等 1 小時。時間到了只有指令結束，AWS 會再等一段時間；憑證驗證通過、stack 建立完成後，再執行一次部署指令來上傳頁面。
- 太久沒有新增驗證用的記錄時，stack 會建立失敗 (狀態是 `ROLLBACK_COMPLETE`)。刪除它之後從第 1 步重來，已經加到 Cloudflare 的記錄不用刪：

  ```bash
  aws cloudformation delete-stack --profile buyledger --region us-east-1 --stack-name buyledger-website
  aws cloudformation wait stack-delete-complete --profile buyledger --region us-east-1 --stack-name buyledger-website
  ```

## 部署後確認

```bash
curl -sI https://buyledger.leoho.app/privacy          # 200，content-type 是 text/html，並有安全性標頭
curl -sI http://buyledger.leoho.app/privacy           # 301 轉到 https
curl -so /dev/null -w '%{http_code}\n' https://buyledger.leoho.app/none   # 404
```

## 停用網站

App 與商店頁面都連到這裡，上架期間不可停用。確定要停用時，先刪除 Cloudflare 的 `buyledger` CNAME，再刪除 stack；bucket 會留下，清空後自己刪除。
