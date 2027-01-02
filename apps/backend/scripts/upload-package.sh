#!/bin/bash
# 上傳一個函式的 zip，檔名是內容的 SHA-256
#
# 用法：upload-package.sh 函式名稱 zip 的路徑 建置時記下的 SHA-256
# 已經存在的檔案不覆寫：復原時 CloudFormation 要取回上一版，它的內容不能改變

# shellcheck source-path=SCRIPTDIR source=common.sh
source "$(dirname "$0")/common.sh"

hash=$(shasum -a 256 "$2" | cut -d ' ' -f 1)
if [[ $hash != "$3" ]]; then
  fail "$1 的執行檔和建置時的內容不同"
fi
key="functions/$hash.zip"

uploaded=false
for attempt in 1 2 3; do
  if aws s3api put-object --bucket "$ARTIFACT_BUCKET" --key "$key" --body "$2" --if-none-match '*' \
    >/dev/null 2>"$temporary/aws-error" || grep -q PreconditionFailed "$temporary/aws-error"; then
    uploaded=true
    break
  fi
  # 同時有另一個上傳時 S3 要求重試，其他錯誤重試也不會成功
  grep -q ConditionalRequestConflict "$temporary/aws-error" || break
  sleep "$attempt"
done
if [[ $uploaded != true ]]; then
  fail "上傳 $1 的執行檔失敗$(aws_error)"
fi
set_output "$(tr - _ <<<"$1")_package_key" "$key"
summarize "$1 的 SHA-256：$hash"
echo "$1 已上傳"
