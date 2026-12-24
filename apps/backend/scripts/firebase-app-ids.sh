#!/bin/bash
# 檢查每個 App ID 的平台，組成後端接受的清單
#
# 用法：firebase-app-ids.sh 清單檔的路徑
# iOS 的 App ID 漏掉或填錯時，所有 iPhone 的請求都會被拒絕，而正式環境的冒煙測試看不出來

# shellcheck source-path=SCRIPTDIR source=common.sh
source "$(dirname "$0")/common.sh"
require_environment_name

ids=()
platforms=()

# add_app_id 環境變數名稱 App ID 內的平台 顯示的名稱
add_app_id() {
  local value=${!1:-} existing
  if [[ ! $value =~ ^1:[0-9]+:($2):[0-9a-f]+$ ]]; then
    fail "$1 沒有值，或不是 $3 的 App ID"
  fi
  for existing in ${ids[@]+"${ids[@]}"}; do
    if [[ $existing == "$value" ]]; then
      fail "$1 和另一個 App ID 相同"
    fi
  done
  ids+=("$value")
  platforms+=("$3")
}

add_app_id FIREBASE_IOS_APP_ID ios iOS
if [[ -n ${FIREBASE_ANDROID_APP_ID:-} ]]; then
  add_app_id FIREBASE_ANDROID_APP_ID android Android
fi
# 部署測試用的 App 使用 debug token，Firebase 沒有提供分辨它的欄位，所以只有測試環境能接受
if [[ $ENVIRONMENT == test ]]; then
  add_app_id SMOKE_APP_ID 'ios|android|web' 部署測試
elif [[ -n ${SMOKE_APP_ID:-} ]]; then
  fail "SMOKE_APP_ID 只能設定在測試環境"
fi

(IFS=, && printf '%s' "${ids[*]}") >"$1"
accepted=$(IFS=、 && printf '%s' "${platforms[*]}")
echo "接受的平台：$accepted"
summarize "接受的平台：$accepted"
