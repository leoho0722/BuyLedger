#!/bin/bash
# 從開發者部署的 bootstrap stack 取得 API、bucket、CloudFormation 的執行角色與警報的 topic

# shellcheck source-path=SCRIPTDIR source=common.sh
source "$(dirname "$0")/common.sh"
require_environment_name

# 這個提交需要的 bootstrap.yaml 版本；部署流程不能更新那個 stack，內容不夠新時要由開發者先部署
# 用最低版本而不是完全相同，回復到較舊的提交時才不會被擋下
required_version=2

if ! outputs=$(aws cloudformation describe-stacks --stack-name "$bootstrap_stack" --query "Stacks[0].Outputs" --output json 2>"$temporary/aws-error"); then
  fail "讀不到 $bootstrap_stack，請確認 $ENVIRONMENT 環境已部署 infra/bootstrap.yaml$(aws_error)"
fi

# require_output 名稱：把輸出值存進 value，沒有值就失敗
require_output() {
  value=$(jq -r --arg name "$1" '.[]? | select(.OutputKey == $name) | .OutputValue' <<<"$outputs")
  if [[ -z $value ]]; then
    fail "$bootstrap_stack 沒有 $1，請重新部署 $ENVIRONMENT 環境的 infra/bootstrap.yaml"
  fi
}

require_output Version
if [[ ! $value =~ ^[0-9]+$ || $value -lt $required_version ]]; then
  fail "$bootstrap_stack 是舊的版本，請重新部署 $ENVIRONMENT 環境的 infra/bootstrap.yaml"
fi

# 主機名稱由 API 的識別碼組成，先遮蔽才交給後面的步驟
require_output ApiEndpoint
echo "::add-mask::$value"
echo "::add-mask::${value#https://}"
set_output api_endpoint "$value"
require_output ApiId
echo "::add-mask::$value"
set_output api_id "$value"

require_output ArtifactBucketName
set_output artifact_bucket "$value"
require_output ExecutionRoleArn
set_output execution_role_arn "$value"
require_output AlarmTopicArn
set_output alarm_topic_arn "$value"
echo "$bootstrap_stack 的版本符合"
