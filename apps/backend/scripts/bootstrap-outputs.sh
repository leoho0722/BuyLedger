#!/bin/bash
# 從開發者部署的 bootstrap stack 取得 bucket 名稱與 CloudFormation 的執行角色

# shellcheck source-path=SCRIPTDIR source=common.sh
source "$(dirname "$0")/common.sh"
require_environment_name

read_output() {
  local value
  value=$(stack_output "buyledger-backend-bootstrap-$ENVIRONMENT" "$1") || value=""
  if [[ -z $value ]]; then
    fail "讀不到 bootstrap stack 的 $1，請確認 $ENVIRONMENT 環境已部署 infra/bootstrap.yaml"
  fi
  set_output "$2" "$value"
}

read_output ArtifactBucketName artifact_bucket
read_output ExecutionRoleArn execution_role_arn
