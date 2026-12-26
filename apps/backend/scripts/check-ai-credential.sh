#!/bin/bash
# 請 api 函式重新換一次 AI 供應商的 token 並確認供應商接受，決定部署能不能繼續
#
# 換不到 token 時後端只在有人使用時才回應失敗，部署時不檢查就要等使用者發現
# 檢查失敗也寫進摘要：冒煙測試仍會執行，兩者的結果要能分開判斷

# shellcheck source-path=SCRIPTDIR source=common.sh
source "$(dirname "$0")/common.sh"
require_environment_name

reject() {
  summarize "**AI 供應商的憑證：檢查失敗**，$1"
  fail "AI 供應商的憑證檢查失敗，$1"
}

# 剛更新的權限要過一會兒才生效，只有這種失敗值得重試
for attempt in 1 2 3 4; do
  if [[ $attempt -gt 1 ]]; then
    sleep 5
  fi
  if ! metadata=$(aws lambda invoke --function-name "buyledger-backend-$ENVIRONMENT-api" \
    --cli-binary-format raw-in-base64-out --cli-read-timeout 30 --payload '{"check":"ai-credential"}' "$temporary/response" 2>"$temporary/aws-error"); then
    reject "無法執行 api 函式$(aws_error)"
  fi
  if [[ $(jq -r '.FunctionError // ""' <<<"$metadata") != "" ]]; then
    # 錯誤訊息可能帶有內容，只寫種類
    type=$(jq -r '.errorType | strings | select(test("^[A-Za-z0-9._-]+$"))' "$temporary/response" 2>/dev/null) || type=""
    reject "函式沒有執行完，無法判斷 (${type:-unknown})"
  fi
  # 結果是 ok 或失敗的分類，讀不懂時是空字串；不印出回應的內容
  outcome=$(jq -r 'if .status == "ok" then "ok"
    elif .status == "failed" then .category | strings | select(test("^[A-Za-z0-9._-]+$"))
    else empty end' "$temporary/response" 2>/dev/null) || outcome=""
  if [[ $outcome != access-denied ]]; then
    break
  fi
done

case $outcome in
  ok)
    set_output result ok
    summarize "AI 供應商的憑證：供應商已接受"
    echo "AI 供應商接受後端換到的 token"
    exit
    ;;
  cloud-unavailable | exchange-unavailable | provider-unavailable | timeout | unreachable)
    # 供應商停擺時不擋下不相關的修正；冒煙測試依這個結果決定能不能接受沒有憑證
    set_output result unavailable
    warn "AI 供應商的憑證還沒有驗證：$outcome"
    summarize "**AI 供應商的憑證還沒有驗證**：$outcome"
    exit
    ;;
  "") reject "看不懂函式的回應，無法判斷" ;;
  access-denied) hint="api 函式沒有取得身分 token 的權限，請確認已部署最新的 infra/bootstrap.yaml" ;;
  federation-disabled) hint="AWS 帳戶還沒有開啟 outbound web identity federation" ;;
  session-too-short) hint="函式的憑證剩餘時間不夠，請重新執行這個 job" ;;
  exchange-rejected) hint="請確認 ANTHROPIC_FEDERATION_RULE_ID 與 ANTHROPIC_ORGANIZATION_ID、規則的各欄，以及發放是不是已暫停" ;;
  wrong-scope) hint="規則的權限不是只有 workspace:inference" ;;
  short-lifetime) hint="規則的 token 有效時間不到 3600 秒" ;;
  credential-rejected) hint="供應商不接受剛換到的 token，請確認規則指定的工作區與 service account" ;;
  *) hint="請看 api 函式的 log" ;;
esac
reject "$outcome：$hint；處置見 apps/backend/README.md"
