#!/usr/bin/env bash
# 部署網站：更新 AWS 的資源，再上傳頁面；第一次部署的步驟見 ../README.md
#
# 用法：AWS_PROFILE=<設定檔名稱> apps/website/scripts/deploy.sh

set -euo pipefail
cd "$(dirname "$0")/.."

readonly region=us-east-1
readonly stack=buyledger-website

# 電腦上可能有其他帳戶的設定，所以不使用預設的，也不使用環境變數裡的金鑰
if [[ -z ${AWS_PROFILE:-} ]]; then
  echo "請以 AWS_PROFILE 指定要使用的 AWS 設定檔" >&2
  exit 1
fi
unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN

# 公開的頁面要找得到對應的提交
changes=$(git status --porcelain -- .)
if [[ -n $changes ]]; then
  echo "apps/website 有未提交的變更，請先提交" >&2
  exit 1
fi

# stack_output 名稱：印出 stack 的輸出值
stack_output() {
  aws cloudformation describe-stacks --region "$region" --stack-name "$stack" \
    --query "Stacks[0].Outputs[?OutputKey=='$1'].OutputValue | [0]" --output text
}

# upload 檔案 網址的路徑 內容類型：不含副檔名的路徑要自己指定類型，瀏覽器才會當成網頁
#
# 瀏覽器與 CloudFront 都只保存 5 分鐘，更新後不必另外清除快取
upload() {
  aws s3 cp "public/$1" "s3://$bucket/$2" --region "$region" --only-show-errors \
    --content-type "$3" --cache-control "public, max-age=300"
}

aws cloudformation deploy --region "$region" --stack-name "$stack" \
  --template-file infra/site.yaml --no-fail-on-empty-changeset --tags Project=BuyLedger

bucket=$(stack_output BucketName)
upload style.css style.css "text/css; charset=utf-8"
upload icon.png icon.png image/png
upload not-found.html not-found "text/html; charset=utf-8"
upload privacy.html privacy "text/html; charset=utf-8"

echo "頁面已上傳，5 分鐘內生效"
echo "buyledger.leoho.app 的 CNAME 指向：$(stack_output DistributionDomainName)"
