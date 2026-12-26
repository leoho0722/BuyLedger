#!/bin/bash
# 檢查或寫入匯率供應商的 Key；AI 供應商沒有 Key，由 check-ai-credential.sh 確認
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

check_key EXCHANGE_RATE_API_KEY

case ${1:-} in
  check)
    echo "ExchangeRate-API 的 Key 格式正確"
    ;;
  write)
    write_key EXCHANGE_RATE_API_KEY exchange-rate
    set_output exchange_rate_version_id "$version_id"
    summarize "ExchangeRate-API 的 Key 已寫入這個環境"
    echo "ExchangeRate-API 的 Key 已寫入"
    ;;
  *)
    fail "用法：provider-keys.sh check|write"
    ;;
esac
