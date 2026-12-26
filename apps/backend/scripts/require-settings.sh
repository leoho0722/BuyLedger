#!/bin/bash
# 檢查需要的設定都有值而且格式正確，在動到任何資源之前執行
#
# 用法：require-settings.sh 名稱...
# GitHub 對沒有設定的 secret 會給空字串，不檢查就會部署出不完整的設定

# shellcheck source-path=SCRIPTDIR source=common.sh
source "$(dirname "$0")/common.sh"

# 字元範圍的意義會隨語系改變，固定成 C 才只包含 ASCII
export LC_ALL=C

unusable=()
for name in "$@"; do
  # 供應商只公布了規則識別碼的開頭，所以其餘部分只排除空白與非 ASCII 字元
  case $name in
    ANTHROPIC_FEDERATION_RULE_ID) format='^fdrl_[!-~]+$' ;;
    ANTHROPIC_ORGANIZATION_ID) format='^[0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}$' ;;
    *) format='^[!-~]+$' ;;
  esac
  if [[ ! ${!name:-} =~ $format ]]; then
    unusable+=("$name")
  fi
done
if [[ ${#unusable[@]} -gt 0 ]]; then
  fail "這些設定沒有值，或格式不對：${unusable[*]}"
fi
echo "設定齊全"
