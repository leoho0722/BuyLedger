# shellcheck shell=bash
# 部署腳本共用的函式，由其他腳本以 source 載入
#
# 部署的 log 是公開的：訊息只寫名稱與狀態，不寫 Key、App ID、帳號 ID、ARN 與主機名稱

set -euo pipefail

# 暫存檔只有自己能讀寫，結束時一律刪除
umask 077
temporary=$(mktemp -d "${TMPDIR:-/tmp}/buyledger-deploy.XXXXXX")
trap 'rm -rf "$temporary"' EXIT

fail() {
  echo "::error::$1"
  exit 1
}

warn() {
  echo "::warning::$1"
}

# set_output 名稱 值：交給後面的步驟使用
set_output() {
  printf '%s=%s\n' "$1" "$2" >>"${GITHUB_OUTPUT:-/dev/null}"
}

# summarize 內容：寫進 job 摘要
summarize() {
  printf '%s\n' "- $1" >>"${GITHUB_STEP_SUMMARY:-/dev/null}"
}

require_environment_name() {
  case ${ENVIRONMENT:-} in
    test | production) ;;
    *) fail "ENVIRONMENT 只能是 test 或 production" ;;
  esac
}

# stack_output stack 名稱 輸出名稱：印出值，沒有這個輸出時印出空字串
#
# stack 不存在時結束代碼是 3，其他錯誤是 1，呼叫端才能分辨第一次部署與沒有權限
stack_output() {
  local value
  if ! value=$(aws cloudformation describe-stacks --stack-name "$1" \
    --query "Stacks[0].Outputs[?OutputKey=='$2'].OutputValue | [0]" --output text 2>"$temporary/describe-error"); then
    if grep -q "does not exist" "$temporary/describe-error"; then
      return 3
    fi
    return 1
  fi
  if [[ $value != None ]]; then
    printf '%s' "$value"
  fi
}
