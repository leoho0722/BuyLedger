#!/bin/bash
# 執行一次一定查詢供應商的匯率更新，確認用的是這次寫入的 Key，並決定部署能不能繼續
#
# 平常的執行在資料還沒到期時不查詢供應商，錯誤的 Key 也會顯示成功，所以這裡指定 force

# shellcheck source-path=SCRIPTDIR source=common.sh
source "$(dirname "$0")/common.sh"
require_environment_name

# 重試會再查詢一次供應商，由下面的迴圈決定要不要重試
export AWS_MAX_ATTEMPTS=1

for attempt in 1 2 3; do
  if [[ $attempt -gt 1 ]]; then
    sleep 10
  fi
  if ! metadata=$(aws lambda invoke --function-name "buyledger-backend-$ENVIRONMENT-refresh-rates" \
    --cli-binary-format raw-in-base64-out --cli-read-timeout 90 --payload '{"force":true}' "$temporary/response" 2>"$temporary/aws-error"); then
    fail "無法執行匯率更新$(aws_error)"
  fi
  failed=false
  report=$(cat "$temporary/response")
  if [[ $(jq -r '.FunctionError // ""' <<<"$metadata") != "" ]]; then
    failed=true
    type=$(jq -r '.errorType // "unknown"' <<<"$report")
    if [[ $type != RefreshFailed ]]; then
      fail "匯率更新沒有執行完：$type"
    fi
    # 函式失敗時，報告放在錯誤訊息裡
    report=$(jq -r '.errorMessage' <<<"$report")
  fi
  version=$(jq -r '.keyVersionId // ""' <<<"$report")
  # 沒有讀到 Key 就失敗時沒有版本，等待也不會改變
  if [[ $version == "$EXPECTED_VERSION_ID" || ($failed == true && -z $version) ]]; then
    break
  fi
done

categories=$(jq -r '[.items[] | select(.outcome == "failed") | "\(.id) \(.category)"] | join("、")' <<<"$report")
if [[ $version != "$EXPECTED_VERSION_ID" ]]; then
  fail "匯率更新用的不是這次寫入的 Key 版本${categories:+：$categories}"
fi

if [[ $failed == false ]]; then
  set_output rates confirmed
  summarize "匯率更新：成功，ExchangeRate-API 的 Key 已驗證"
  echo "匯率更新成功"
elif jq -e '.items | map(select(.outcome == "failed"))
  | all(.hasStoredData and (.category == "provider-unavailable" or .category == "quota-reached"))' <<<"$report" >/dev/null; then
  # 供應商停擺時 App 照樣讀得到舊匯率，擋下部署會連不相關的修正都不能上線
  set_output rates unconfirmed
  warn "匯率沒有更新，ExchangeRate-API 的 Key 還沒有驗證：$categories"
  summarize "**匯率沒有更新，ExchangeRate-API 的 Key 還沒有驗證**：$categories"
else
  fail "匯率更新失敗：$categories"
fi
