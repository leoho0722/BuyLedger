#!/bin/bash
# 確認 GitHub environment 的保護還在：只有指定的分支能部署，正式環境另外需要核准，而且沒有人能略過
#
# workflow 引用不存在的 environment 時，GitHub 會自動建立一個沒有保護的，正式環境就會不經核准直接部署

# shellcheck source-path=SCRIPTDIR source=common.sh
source "$(dirname "$0")/common.sh"
require_environment_name

name="backend-$ENVIRONMENT"
allowed='["main", "features/kmp-3.0.0"]'
if [[ $ENVIRONMENT == test ]]; then
  allowed='["main", "features/kmp-3.0.0", "features/backend-*"]'
fi

if ! environment=$(gh api "repos/$GITHUB_REPOSITORY/environments/$name" 2>/dev/null); then
  fail "查不到 environment $name，請先建立它並設定保護"
fi
# 選「受保護的分支」時，repo 沒有受保護的分支就等於全部開放，所以只接受列出名稱的方式
if ! jq -e '.deployment_branch_policy.custom_branch_policies == true' <<<"$environment" >/dev/null; then
  fail "environment $name 沒有以名稱限制可以部署的分支"
fi
if ! policies=$(gh api "repos/$GITHUB_REPOSITORY/environments/$name/deployment-branch-policies?per_page=100" 2>/dev/null); then
  fail "查不到 environment $name 的分支限制"
fi
if ! jq -e --argjson allowed "$allowed" '(.branch_policies | length) > 0
  and all(.branch_policies[]; (.type // "branch") == "branch" and (.name | IN($allowed[])))' <<<"$policies" >/dev/null; then
  fail "environment $name 允許了不該部署的分支或標籤，只能有：$(jq -r 'join("、")' <<<"$allowed")"
fi

if [[ $ENVIRONMENT == production ]]; then
  if ! jq -e 'any(.protection_rules[]?; .type == "required_reviewers" and (.reviewers | length) > 0)' <<<"$environment" >/dev/null; then
    fail "environment $name 沒有核准者"
  fi
  if ! jq -e '.can_admins_bypass == false' <<<"$environment" >/dev/null; then
    fail "environment $name 允許管理員略過核准"
  fi
fi
echo "environment $name 的保護符合"
