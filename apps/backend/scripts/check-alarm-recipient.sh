#!/bin/bash
# 確認有人會收到警報：訂閱被取消時沒有任何錯誤，警報只是沒有人看到

# shellcheck source-path=SCRIPTDIR source=common.sh
source "$(dirname "$0")/common.sh"
require_environment_name

if ! confirmed=$(aws sns get-topic-attributes --topic-arn "$ALARM_TOPIC_ARN" \
  --query Attributes.SubscriptionsConfirmed --output text 2>"$temporary/aws-error"); then
  fail "查不到警報的訂閱$(aws_error)"
fi
if [[ ! $confirmed =~ ^[1-9][0-9]*$ ]]; then
  fail "$ENVIRONMENT 環境的警報沒有人收到，請在 AWS 主控台訂閱 SNS topic，並點選確認信裡的連結"
fi
echo "警報有 $confirmed 個收件人"
