#!/bin/bash
# 避免部署讓正式環境少掉已經上線的改動：目前的提交必須是這次提交的祖先
#
# 擋下晚核准的舊部署，以及從少了對方改動的另一個分支部署；重新執行視為刻意回復，只寫進摘要

# shellcheck source-path=SCRIPTDIR source=common.sh
source "$(dirname "$0")/common.sh"
require_environment_name

status=0
deployed=$(stack_output "buyledger-backend-$ENVIRONMENT" Commit) || status=$?
# 只有確定沒有 stack 才算第一次部署，沒有權限或連不上時不能略過檢查
if [[ $status -ne 0 && $status -ne 3 ]]; then
  fail "查不到目前部署的提交"
fi

if [[ -z $deployed ]]; then
  echo "第一次部署，沒有目前的提交"
  summarize "提交：$COMMIT (第一次部署)"
elif [[ $deployed == "$COMMIT" ]] || git merge-base --is-ancestor "$deployed" "$COMMIT" 2>/dev/null; then
  echo "目前的提交是 $deployed"
  summarize "提交：$deployed → $COMMIT"
elif [[ $RUN_ATTEMPT -gt 1 ]]; then
  warn "這次會回復：從 $deployed 換成 $COMMIT"
  summarize "**回復**：從 $deployed 換成 $COMMIT"
else
  fail "目前的提交 $deployed 不在 $COMMIT 的歷史內，部署後會少掉已經上線的改動；確定要回復時請重新執行這個 job"
fi
