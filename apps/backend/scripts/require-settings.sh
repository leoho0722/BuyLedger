#!/bin/bash
# 檢查需要的設定都有值，在動到任何資源之前執行
#
# 用法：require-settings.sh 名稱...
# GitHub 對沒有設定的 secret 會給空字串，不檢查就會部署出不完整的設定

# shellcheck source-path=SCRIPTDIR source=common.sh
source "$(dirname "$0")/common.sh"

unusable=()
for name in "$@"; do
  value=${!name:-}
  if [[ -z $value || $value =~ [[:space:]] ]]; then
    unusable+=("$name")
  fi
done
if [[ ${#unusable[@]} -gt 0 ]]; then
  fail "這些設定沒有值，或含有空白：${unusable[*]}"
fi
echo "設定齊全"
