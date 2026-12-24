#!/bin/bash
# 確認 backend-production 有核准者，而且只有指定的分支能部署
#
# workflow 引用不存在的 environment 時，GitHub 會自動建立一個沒有保護規則的，正式環境就會不經核准直接部署

# shellcheck source-path=SCRIPTDIR source=common.sh
source "$(dirname "$0")/common.sh"

if ! environment=$(gh api "repos/$GITHUB_REPOSITORY/environments/backend-production" 2>/dev/null); then
  fail "查不到 environment backend-production，請先建立它並指定核准者"
fi
if ! jq -e 'any(.protection_rules[]?; .type == "required_reviewers" and (.reviewers | length) > 0)' <<<"$environment" >/dev/null; then
  fail "environment backend-production 沒有核准者"
fi
if ! jq -e '.deployment_branch_policy != null' <<<"$environment" >/dev/null; then
  fail "environment backend-production 沒有限制可以部署的分支"
fi
echo "正式環境需要核准，而且有限制分支"
