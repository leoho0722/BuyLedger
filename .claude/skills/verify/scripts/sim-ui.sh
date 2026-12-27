#!/bin/bash
# 在模擬器上操作 BuyLedger 並留下證據；用法見 usage 或同目錄上一層的 SKILL.md。
#
# 環境變數：
#   BL_SIM  模擬器識別碼 (必填)
#   BL_OUT  存放畫面內容與截圖的資料夾 (必填，放在 repo 之外)
set -euo pipefail

readonly BUNDLE_ID="com.leoho.BuyLedger"
# 鑰匙圈項目，存放在 Firebase 登記過的 App Check debug token；建立方式見 apps/ios/README.md
readonly DEBUG_TOKEN_ITEM="com.leoho.BuyLedger.app-check-debug-token"
debug_token=""

usage() {
  cat <<'USAGE'
用法：sim-ui.sh <指令> [參數…]
  launch [啟動參數…]        重新啟動 App，例如 launch -BLUITest -BLUITestSeed fullOrders；
                            沒有 -BLUITest 時帶入鑰匙圈的 App Check debug token
  snap [文字]               列出畫面元素 (ref|動作|角色|標籤|值|identifier)，可只列含該文字的行
  tap <目標>                點擊；目標是 identifier、標籤，或最近一次 snap 列出的 ref
  wait <identifier> [秒數]  等元素出現，預設 15 秒
  swipe <ref> <方向> [距離] 在可捲動的元素內滑動，方向是 up、down、left、right，距離 0 到 1
  shot <名稱>               截圖存成 $BL_OUT/<名稱>.jpg
USAGE
}

die() {
  echo "錯誤：$*" >&2
  exit 1
}

# 執行 CLI 並檢查結果；模擬器服務沒有回應時指令會一直等，所以限制在 90 秒內
cli() {
  local output status=0
  output=$(perl -e 'alarm 90; exec @ARGV' mobilebuildmcp "$@" --output json 2>&1) || status=$?
  # debug token 等同通行證，錯誤訊息也不能印出
  [ -z "$debug_token" ] || output=${output//"$debug_token"/<token>}
  [ "$status" -ne 142 ] || die "90 秒沒有回應：模擬器可能卡住，或正被其他工作使用"
  jq -e '.didError == false' >/dev/null 2>&1 <<<"$output" || die "$1 $2 失敗：$(head -c 800 <<<"$output")"
  printf '%s\n' "$output"
}

# 讀取畫面並存成 screen.txt；剛開機或電腦忙碌時偶爾會逾時，讀取沒有副作用，所以最多試三次
capture() {
  local output attempt
  for attempt in 1 2 3; do
    if output=$(cli ui-automation snapshot-ui --simulator-id "$BL_SIM" 2>"$BL_OUT/error.txt"); then
      break
    fi
    [ "$attempt" -lt 3 ] || die "連續三次讀不到畫面：$(cat "$BL_OUT/error.txt")"
    sleep 2
  done
  jq -r '.data.capture | (.targets[]?, .scroll[]?, .text[]?)' <<<"$output" >"$BL_OUT/screen.txt"
  [ -s "$BL_OUT/screen.txt" ] || die "畫面讀不到任何元素"
}

# 等畫面不再變動；有持續動畫的畫面等不到，不當成失敗
settle() {
  (cli ui-automation wait-for-ui --simulator-id "$BL_SIM" --predicate settled --timeout-ms 5000) >/dev/null 2>&1 || true
}

launch() {
  local payload output log
  # 測試模式不連後端，只有正式模式需要 token
  if [[ " $* " != *" -BLUITest "* ]]; then
    debug_token=$(security find-generic-password -s "$DEBUG_TOKEN_ITEM" -w 2>/dev/null) \
      || echo "注意：鑰匙圈沒有 App Check debug token，後端可能拒絕這台模擬器的請求" >&2
  fi
  payload=$(DEBUG_TOKEN=$debug_token jq -cn --arg sim "$BL_SIM" --arg bundle "$BUNDLE_ID" \
    '{simulatorId: $sim, bundleId: $bundle, launchArgs: $ARGS.positional}
      + if env.DEBUG_TOKEN == "" then {} else {env: {AppCheckDebugToken: env.DEBUG_TOKEN}} end' --args -- "$@")
  output=$(cli simulator launch-app --json "$payload")
  settle
  # App 對無法辨識的啟動參數只印警告並改用預設值，不擋下來會驗到錯的情境
  log=$(jq -r '[.. | strings | select(test("BuyLedger_[0-9].*\\.log$"))][0] // empty' <<<"$output")
  log=${log/#\~/$HOME}
  if [ -f "$log" ]; then
    echo "執行紀錄：$log"
    ! grep -F '[BuyLedger][UITest]' "$log" | sort -u | grep . || die "啟動參數有誤，見上面的警告"
  else
    echo "注意：找不到執行紀錄，請自行確認啟動參數有生效" >&2
  fi
}

tap() {
  local target=$1 matches count ref payload before failed=""
  if [[ $target =~ ^e[0-9]+$ ]]; then
    ref=$target
    [ -f "$BL_OUT/screen.txt" ] || die "先執行 snap，才能用 ref 點擊"
  else
    capture
    # 只取完全相同的 identifier 或標籤；同時符合多個時不猜，交給呼叫端以 ref 指定
    matches=$(TARGET=$target awk -F'|' '($2 == "tap" || $2 == "typeText") && ($NF == ENVIRON["TARGET"] || $4 == ENVIRON["TARGET"])' "$BL_OUT/screen.txt")
    [ -n "$matches" ] || die "畫面上沒有可點的「$target」，以 snap 確認，或先捲動"
    count=$(wc -l <<<"$matches" | tr -d ' ')
    [ "$count" -eq 1 ] || die "「$target」有 $count 個，改用 ref 指定："$'\n'"$matches"
    ref=${matches%%|*}
  fi
  before=$(cksum <"$BL_OUT/screen.txt")
  # 用 touch 不用 tap：tap 可能回報成功但畫面沒有反應
  payload=$(jq -cn --arg sim "$BL_SIM" --arg ref "$ref" \
    '{simulatorId: $sim, elementRef: $ref, down: true, up: true, delay: 0.15}')
  # 點擊逾時時可能其實已經點到，重試會點兩次，所以只看畫面有沒有變化
  (cli ui-automation touch --json "$payload") >/dev/null 2>"$BL_OUT/error.txt" || failed=1
  settle
  capture
  if [ "$before" = "$(cksum <"$BL_OUT/screen.txt")" ]; then
    [ -z "$failed" ] || die "點擊失敗，畫面沒有變化：$(cat "$BL_OUT/error.txt")"
    echo "注意：點擊後畫面內容沒有變化" >&2
  elif [ -n "$failed" ]; then
    echo "注意：點擊指令回報失敗，但畫面已經改變；先以 snap 確認結果，不要直接重點" >&2
  fi
}

wait_for() {
  cli ui-automation wait-for-ui --simulator-id "$BL_SIM" --predicate exists \
    --identifier "$1" --timeout-ms "$((${2:-15} * 1000))" >/dev/null
}

swipe() {
  local payload
  payload=$(jq -cn --arg sim "$BL_SIM" --arg ref "$1" --arg direction "$2" --argjson distance "${3:-0.6}" \
    '{simulatorId: $sim, withinElementRef: $ref, direction: $direction, distance: $distance}')
  cli ui-automation swipe --json "$payload" >/dev/null
  settle
  capture
}

shot() {
  local output source
  output=$(cli ui-automation screenshot --simulator-id "$BL_SIM" --return-format path)
  source=$(jq -r '.data.artifacts.screenshotPath // empty' <<<"$output")
  [ -f "$source" ] || die "截圖沒有產生檔案"
  cp "$source" "$BL_OUT/$1.jpg"
  echo "$BL_OUT/$1.jpg"
}

command=${1:-}
[ $# -eq 0 ] || shift
case "$command" in
  launch | snap | tap | wait | swipe | shot) ;;
  *) usage; exit 2 ;;
esac
[ -n "${BL_SIM:-}" ] || die "沒有設定 BL_SIM"
[ -n "${BL_OUT:-}" ] || die "沒有設定 BL_OUT"
mkdir -p "$BL_OUT"

case "$command" in
  launch) launch "$@" ;;
  snap)
    capture
    if [ $# -gt 0 ]; then
      grep -F -- "$1" "$BL_OUT/screen.txt" || die "畫面上沒有「$1」"
    else
      cat "$BL_OUT/screen.txt"
    fi
    ;;
  tap) [ $# -eq 1 ] || { usage; exit 2; }; tap "$1" ;;
  wait) [ $# -ge 1 ] || { usage; exit 2; }; wait_for "$@" ;;
  swipe) [ $# -ge 2 ] || { usage; exit 2; }; swipe "$@" ;;
  shot) [ $# -eq 1 ] || { usage; exit 2; }; shot "$1" ;;
esac
