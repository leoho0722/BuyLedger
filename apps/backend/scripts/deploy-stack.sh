#!/bin/bash
# 更新一個環境的 stack，成功後套用保護並輸出 API 的網址

# shellcheck source-path=SCRIPTDIR source=common.sh
source "$(dirname "$0")/common.sh"
require_environment_name

infra=$(cd "$(dirname "$0")/../infra" && pwd)
stack="buyledger-backend-$ENVIRONMENT"

# 參數放在檔案，App ID 就不會出現在指令列
jq -n --rawfile appIds "$APP_IDS_FILE" '{
  Environment: env.ENVIRONMENT,
  Commit: env.COMMIT,
  ArtifactBucket: env.ARTIFACT_BUCKET,
  ApiPackageKey: env.API_PACKAGE_KEY,
  RefreshRatesPackageKey: env.REFRESH_RATES_PACKAGE_KEY,
  FirebaseProjectId: env.FIREBASE_PROJECT_ID,
  FirebaseAppIds: $appIds,
  ApiReservedConcurrency: env.API_RESERVED_CONCURRENCY
} | to_entries | map({ParameterKey: .key, ParameterValue: .value})' >"$temporary/parameters.json"

# 重新執行同一次部署時沒有變更，視為成功
if ! aws cloudformation deploy --stack-name "$stack" --template-file "$infra/service.yaml" \
  --parameter-overrides "file://$temporary/parameters.json" --role-arn "$EXECUTION_ROLE_ARN" \
  --capabilities CAPABILITY_NAMED_IAM --no-fail-on-empty-changeset \
  --tags Project=BuyLedger "Environment=$ENVIRONMENT" >/dev/null 2>&1; then
  # 失敗原因可能帶有 ARN 或主機名稱，公開的 log 只列出資源與狀態
  aws cloudformation describe-stack-events --stack-name "$stack" --max-items 50 \
    --query "StackEvents[?contains(ResourceStatus, 'FAILED')].[LogicalResourceId, ResourceType, ResourceStatus]" --output text 2>/dev/null || true
  fail "更新 $stack 失敗，原因請看 AWS 主控台的 CloudFormation 事件；第一次建立就失敗時，要先刪除這個 stack 才能再部署"
fi

aws cloudformation set-stack-policy --stack-name "$stack" --stack-policy-body "file://$infra/stack-policy.json"
if [[ $ENVIRONMENT == production ]]; then
  aws cloudformation update-termination-protection --stack-name "$stack" --enable-termination-protection >/dev/null
fi

endpoint=$(stack_output "$stack" ApiEndpoint) || endpoint=""
if [[ -z $endpoint ]]; then
  fail "讀不到 $stack 的網址"
fi
echo "::add-mask::$endpoint"
echo "::add-mask::${endpoint#https://}"
set_output api_endpoint "$endpoint"
echo "$stack 已更新"
