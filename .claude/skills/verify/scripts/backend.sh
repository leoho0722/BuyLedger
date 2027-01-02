#!/bin/bash
# 在本機執行後端並送出請求；AWS、Anthropic、Firebase 與匯率服務都是替身，不需要帳號，也不連到外部服務
#
# 環境變數：
#   BL_OUT  存放執行檔、log 與回應的資料夾 (必填，放在 repo 之外)
set -euo pipefail

usage() {
  cat <<'USAGE'
用法：backend.sh <指令> [參數…]
  start                        編譯目前的程式並啟動；已經啟動時先停止舊的，資料從空的開始
  refresh [事件]               執行一次匯率更新，預設是排程的 {}，'{"force":true}' 一定查詢匯率服務
  call <方法> <路徑> [token] [內容]
                               送出請求，印出狀態碼、標頭與內容；token 是 valid (預設)、none、expired、
                               other-app、other-project、forged
  smoke                        以部署後使用的檢查走完四條路由，包含解開 AI 摘要的憑證
  fault <種類>                 讓一個替身失敗：database、identity、ai-provider、app-check-keys、
                               rates-down、rates-quota、rates-malformed，none 恢復正常
  log                          印出 API 與匯率更新的 log
  stop                         停止並刪除執行檔
USAGE
}

die() {
  echo "錯誤：$*" >&2
  exit 1
}

command=${1:-}
[ $# -eq 0 ] || shift
case "$command" in
  start | refresh | call | smoke | fault | log | stop) ;;
  *) usage; exit 2 ;;
esac
[ -n "${BL_OUT:-}" ] || die "沒有設定 BL_OUT"
mkdir -p "$BL_OUT"
BL_OUT=$(cd "$BL_OUT" && pwd)
skill=$(cd "$(dirname "$0")/.." && pwd)
backend=$(cd "$skill/../../../apps/backend" && pwd)
readonly skill backend work="$BL_OUT/backend"

# 讀取狀態檔的一個欄位
address() {
  [ -f "$work/state.json" ] || die "後端沒有啟動，先執行 start"
  jq -er --arg name "$1" '.[$name]' "$work/state.json"
}

# 只停止自己啟動的程式：編號可能已經給了別的程式，所以一起比對執行檔的路徑
stop() {
  local pid
  if [ -f "$work/pid" ]; then
    pid=$(cat "$work/pid")
    if [[ $(ps -o command= -p "$pid" 2>/dev/null) == "$work/api "* ]]; then
      kill "$pid"
      while kill -0 "$pid" 2>/dev/null; do sleep 0.1; done
    fi
  fi
  rm -f "$work/pid" "$work/state.json" "$work/overlay.json" "$work/api" "$work/refresh" "$work/smoke"
}

start() {
  stop
  mkdir -p "$work"
  : >"$work/refresh.log"
  # 以 overlay 換掉三個進入點，才能使用 package main 與 internal/ 的程式，又不必在 apps/backend/ 放檔案
  jq -n --arg backend "$backend" --arg skill "$skill" '{Replace: {
    ($backend + "/cmd/api/main.go"): ($skill + "/backend/api_main.go"),
    ($backend + "/cmd/refresh-rates/main.go"): ($skill + "/backend/refresh_main.go"),
    ($backend + "/cmd/smoke/main.go"): ($skill + "/backend/smoke_main.go")}}' >"$work/overlay.json"
  (
    cd "$backend"
    go build -overlay "$work/overlay.json" -o "$work/api" ./cmd/api
    go build -overlay "$work/overlay.json" -o "$work/refresh" ./cmd/refresh-rates
    go build -overlay "$work/overlay.json" -o "$work/smoke" ./cmd/smoke
  )
  nohup "$work/api" -state "$work/state.json" >"$work/api.log" 2>&1 </dev/null &
  echo $! >"$work/pid"
  for _ in $(seq 50); do
    if [ -s "$work/state.json" ] && jq -e . "$work/state.json" >/dev/null 2>&1; then
      echo "已啟動：$(address api)"
      return
    fi
    kill -0 "$(cat "$work/pid")" 2>/dev/null || die "沒有啟動：$(cat "$work/api.log")"
    sleep 0.1
  done
  die "5 秒內沒有啟動：$(cat "$work/api.log")"
}

# 以假的憑證執行，不讀取使用者的 AWS 設定
refresh() {
  address api >/dev/null
  env -i PATH="$PATH" HOME="$work" \
    AWS_ENDPOINT_URL="$(address aws)" AWS_REGION=ap-northeast-1 AWS_EC2_METADATA_DISABLED=true \
    AWS_ACCESS_KEY_ID=example AWS_SECRET_ACCESS_KEY=example \
    RATES_TABLE="$(address table)" EXCHANGE_RATE_SECRET_ID="$(address secretId)" \
    VERIFY_RATES_ENDPOINT="$(address control)/rates" \
    "$work/refresh" -input "${1:-"{}"}" 2> >(tee -a "$work/refresh.log" >&2)
}

call() {
  local method=$1 path=$2 kind=${3:-valid} body=${4:-} token base
  local arguments=(--silent --show-error --include --max-time 20 --request "$method")
  base=$(address api)
  if [ "$kind" != none ]; then
    token=$(curl --silent --show-error --fail-with-body "$(address control)/token/$kind") || die "$token"
    arguments+=(--header "X-Firebase-AppCheck: $token")
  fi
  [ -z "$body" ] || arguments+=(--header "Content-Type: application/json" --data-binary "$body")
  curl "${arguments[@]}" "$base$path"
  echo
}

smoke() {
  address api >/dev/null
  env -i PATH="$PATH" HOME="$work" \
    SMOKE_BASE_URL="$(address api)" VERIFY_CONTROL="$(address control)" VERIFY_AI_PROVIDER="$(address aiProvider)" \
    FIREBASE_PROJECT_ID=example-project SMOKE_APP_ID=example-app SMOKE_DEBUG_TOKEN=example SMOKE_FIREBASE_API_KEY=example \
    "$work/smoke"
}

case "$command" in
  start) start ;;
  refresh) refresh "$@" ;;
  call) [ $# -ge 2 ] || { usage; exit 2; }; call "$@" ;;
  smoke) smoke ;;
  fault) [ $# -eq 1 ] || { usage; exit 2; }; curl --silent --show-error --request POST "$(address control)/fault/$1"; echo ;;
  log) cat "$work/api.log" "$work/refresh.log" ;;
  stop) stop; echo "已停止" ;;
esac
