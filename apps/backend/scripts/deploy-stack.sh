#!/bin/bash
# 更新一個環境的 stack，正式環境另外開啟終止保護

# shellcheck source-path=SCRIPTDIR source=common.sh
source "$(dirname "$0")/common.sh"
require_environment_name

summarize "環境：$ENVIRONMENT，提交：$COMMIT"

# 留空代表不保留；沒有設定時要失敗，不能悄悄當成不保留
if [[ -z ${API_RESERVED_CONCURRENCY+set} ]]; then
  fail "沒有設定 API_RESERVED_CONCURRENCY，不保留並行數時要設成空字串"
fi

# 參數放在檔案，App ID 與 Anthropic 的識別碼就不會出現在指令列
# 模板的每個參數都要列出：沒有傳入的會沿用 stack 上一次的值，改模板的預設值不會生效
jq -n --rawfile appIds "$APP_IDS_FILE" '{
  Environment: env.ENVIRONMENT,
  Commit: env.COMMIT,
  ApiId: env.API_ID,
  AlarmTopicArn: env.ALARM_TOPIC_ARN,
  ArtifactBucket: env.ARTIFACT_BUCKET,
  ApiPackageKey: env.API_PACKAGE_KEY,
  RefreshRatesPackageKey: env.REFRESH_RATES_PACKAGE_KEY,
  FirebaseProjectId: env.FIREBASE_PROJECT_ID,
  FirebaseAppIds: $appIds,
  AnthropicFederationRuleId: env.ANTHROPIC_FEDERATION_RULE_ID,
  AnthropicOrganizationId: env.ANTHROPIC_ORGANIZATION_ID,
  ApiReservedConcurrency: env.API_RESERVED_CONCURRENCY
} | to_entries | map({ParameterKey: .key, ParameterValue: .value})' >"$temporary/parameters.json"

started=$(date -u +%Y-%m-%dT%H:%M:%SZ)

# 重新執行同一次部署時沒有變更，視為成功
if ! aws cloudformation deploy --stack-name "$service_stack" --template-file "$(dirname "$0")/../infra/service.yaml" \
  --parameter-overrides "file://$temporary/parameters.json" --role-arn "$EXECUTION_ROLE_ARN" \
  --capabilities CAPABILITY_NAMED_IAM --no-fail-on-empty-changeset \
  --tags Project=BuyLedger "Environment=$ENVIRONMENT" >/dev/null 2>"$temporary/aws-error"; then
  reason=$(aws_error)
  # 失敗原因可能帶有 ARN 或主機名稱，公開的 log 只列出資源與狀態
  # 第一次建立失敗時，復原會再產生每個資源的刪除事件，所以要看得夠多
  # 事件包含以前的部署，只看這次開始之後的
  aws cloudformation describe-stack-events --stack-name "$service_stack" --max-items 300 \
    --query "StackEvents[?Timestamp>='$started' && contains(ResourceStatus, 'FAILED')].[LogicalResourceId, ResourceType, ResourceStatus]" --output text 2>/dev/null || true
  fail "更新 $service_stack 失敗$reason，原因請看 AWS 主控台裡這個 stack 的事件與變更集；第一次建立就失敗時，要先刪除這個 stack 才能再部署"
fi

if [[ $ENVIRONMENT == production ]] && ! aws cloudformation update-termination-protection --stack-name "$service_stack" \
  --enable-termination-protection >/dev/null 2>"$temporary/aws-error"; then
  fail "開啟 $service_stack 的終止保護失敗$(aws_error)"
fi

echo "$service_stack 已更新"
