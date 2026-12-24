#!/bin/bash
# 檢查或寫入兩把供應商的 Key
#
# 用法：provider-keys.sh check|write
# Key 只經過環境變數與權限受限的暫存檔：指令列參數會被同一台機器的其他程式看到，錯誤訊息只寫 secret 的名稱

# shellcheck source-path=SCRIPTDIR source=common.sh
source "$(dirname "$0")/common.sh"
require_environment_name

# 只接受可列印的 ASCII，並排除 JSON 的符號；規則和後端讀取時相同，這裡先擋下才不會蓋掉能用的 Key
check_key() {
  local LC_ALL=C value=${!1:-}
  local unusable='[^!-~]|[{"]'
  if [[ -z $value ]]; then
    fail "$1 沒有值，請在 GitHub 的 environment secrets 輸入"
  fi
  if [[ $value =~ $unusable ]]; then
    fail "$1 含有空白、換行或不該出現的字元，請重新輸入"
  fi
}

# write_key 環境變數名稱 secret 的最後一段：寫入並把版本識別碼存進 version_id
write_key() {
  local file="$temporary/key"
  printf '%s' "${!1}" >"$file"
  if ! version_id=$(aws secretsmanager put-secret-value --secret-id "buyledger/backend/$ENVIRONMENT/$2" \
    --secret-string "file://$file" --query VersionId --output text 2>"$temporary/aws-error") || [[ -z $version_id ]]; then
    fail "寫入 $1 失敗$(aws_error)"
  fi
  rm -f "$file"
}

# confirm_anthropic_key：以不計費的模型清單確認供應商接受這把 Key
#
# 後端只負責發放，發出錯誤的 Key 時仍回應 200，沒有任何警報；匯率的 Key 由部署後的匯率更新確認
# 重試會照供應商要求的時間等待，所以另外限制總時間
confirm_anthropic_key() {
  local status
  printf 'x-api-key: %s\n' "$ANTHROPIC_API_KEY" >"$temporary/header"
  status=$(curl --silent --output /dev/null --write-out '%{http_code}' --max-time 20 --retry 2 --retry-max-time 60 \
    --header "@$temporary/header" --header 'anthropic-version: 2023-06-01' 'https://api.anthropic.com/v1/models?limit=1') || true
  rm -f "$temporary/header"
  case $status in
    200)
      echo "Anthropic 接受這把 Key"
      summarize "Anthropic 的 Key：供應商已接受"
      ;;
    401 | 403)
      fail "Anthropic 不接受 ANTHROPIC_API_KEY ($status)，請確認後重新輸入"
      ;;
    *)
      # 供應商停擺時不擋下不相關的修正
      warn "無法確認 Anthropic 是否接受這把 Key (${status:-沒有回應})"
      summarize "**Anthropic 的 Key 還沒有驗證** (${status:-沒有回應})"
      ;;
  esac
}

# 兩把都合格才寫入，不會只換掉其中一把
check_key ANTHROPIC_API_KEY
check_key EXCHANGE_RATE_API_KEY

case ${1:-} in
  check)
    echo "兩把 Key 的格式正確"
    confirm_anthropic_key
    ;;
  write)
    write_key ANTHROPIC_API_KEY anthropic
    write_key EXCHANGE_RATE_API_KEY exchange-rate
    set_output exchange_rate_version_id "$version_id"
    summarize "兩把 Key 已寫入這個環境"
    echo "兩把 Key 已寫入"
    ;;
  *)
    fail "用法：provider-keys.sh check|write"
    ;;
esac
