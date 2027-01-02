#!/bin/bash
# 避免部署讓正式環境少掉已經上線的改動：目前的提交必須是這次提交的祖先
#
# 擋下晚核准的舊部署，以及從少了對方改動的另一個分支部署
# 例外是刻意回復：這次的 run 曾經成功部署正式環境，現在重新執行

# shellcheck source-path=SCRIPTDIR source=common.sh
source "$(dirname "$0")/common.sh"
require_environment_name

# was_deployed：同一個 run 較早的嘗試是否成功部署過正式環境
#
# 不能只看嘗試的次數：測試環境失敗後重新執行，正式環境第一次部署時就已經是第 2 次
was_deployed() {
  local jobs
  if ! jobs=$(gh api "repos/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID/jobs?filter=all&per_page=100" 2>/dev/null); then
    fail "查不到這次部署先前的結果"
  fi
  jq -e --arg name "$JOB_NAME" 'any(.jobs[]; .name == $name and .conclusion == "success")' <<<"$jobs" >/dev/null
}

status=0
deployed=$(stack_output "$service_stack" Commit) || status=$?
# 只有確定沒有 stack 才算第一次部署，沒有權限或連不上時不能略過檢查
if [[ $status -ne 0 && $status -ne 3 ]]; then
  fail "查不到目前部署的提交$(aws_error)"
fi

if [[ -z $deployed ]]; then
  echo "第一次部署，沒有目前的提交"
elif [[ $deployed == "$COMMIT" ]] || git merge-base --is-ancestor "$deployed" "$COMMIT" 2>/dev/null; then
  echo "目前的提交是 $deployed"
  summarize "原本的提交：$deployed"
elif was_deployed; then
  warn "這次會回復：從 $deployed 換成 $COMMIT"
  summarize "**回復**：從 $deployed 換成 $COMMIT"
else
  fail "目前的提交 $deployed 不在 $COMMIT 的歷史內，部署後會少掉已經上線的改動；要回復時，重新執行曾經成功部署正式環境的那一次"
fi
