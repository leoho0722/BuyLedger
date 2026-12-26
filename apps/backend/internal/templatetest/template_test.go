package templatetest

import (
	"fmt"
	"maps"
	"path"
	"slices"
	"strings"
	"testing"
)

// 指標名稱打錯一個字時部署仍會成功，警報只是永遠不響
func TestEveryAlarmWatchesAnExistingMetricAndNotifies(t *testing.T) {
	template := Load(t)
	metrics := map[string]bool{}
	for name, resource := range template.Resources {
		if resource.Type != "AWS::Logs::MetricFilter" {
			continue
		}
		for _, transformation := range template.Property(t, name, "MetricTransformations").([]any) {
			fields := transformation.(map[string]any)
			metrics[fmt.Sprint(fields["MetricNamespace"], " ", fields["MetricName"])] = true
		}
	}
	watched := map[string]bool{}
	for name, resource := range template.Resources {
		if resource.Type != "AWS::CloudWatch::Alarm" {
			continue
		}
		namespace := fmt.Sprint(template.Property(t, name, "Namespace"))
		metric := fmt.Sprint(namespace, " ", template.Property(t, name, "MetricName"))
		watched[metric] = true
		if !strings.HasPrefix(namespace, "AWS/") && !metrics[metric] {
			t.Errorf("%s 監看的 %q 沒有指標篩選器會寫入", name, metric)
		}
		if actions := fmt.Sprint(template.Property(t, name, "AlarmActions")); actions != "[AlarmTopicArn]" {
			t.Errorf("%s 沒有通知警報的 topic：%s", name, actions)
		}
	}
	for metric := range metrics {
		if !watched[metric] {
			t.Errorf("沒有警報監看 %q", metric)
		}
	}
}

// 沒有列在 RouteSettings 的路由會套用預設值；設定了不存在的路由時，stage 會建立失敗
func TestEveryRouteHasItsOwnLimit(t *testing.T) {
	template := Load(t)
	settings := template.Property(t, "DefaultStage", "RouteSettings").(map[string]any)
	if routes, limited := template.RouteKeys(t), slices.Sorted(maps.Keys(settings)); !slices.Equal(routes, limited) {
		t.Fatalf("路由是 %v，有限制的是 %v", routes, limited)
	}
	rate := func(setting any) int { return setting.(map[string]any)["ThrottlingRateLimit"].(int) }
	total, credential := 0, rate(settings["POST /v1/ai-credentials"])
	for route, setting := range settings {
		total += rate(setting)
		if rate(setting) < credential {
			t.Errorf("%s 的限制比發放憑證還低", route)
		}
	}
	if total > 10 {
		t.Errorf("所有路由合計每秒 %d 個請求，上限是 10", total)
	}
	if fallback := rate(template.Property(t, "DefaultStage", "DefaultRouteSettings")); fallback > credential {
		t.Errorf("預設值 %d 比發放憑證的 %d 還高", fallback, credential)
	}

	var routes []string
	for name, resource := range template.Resources {
		if resource.Type == "AWS::ApiGatewayV2::Route" {
			routes = append(routes, name)
		}
	}
	if missing := slices.DeleteFunc(routes, func(name string) bool {
		return slices.Contains(template.Resources["DefaultStage"].DependsOn, name)
	}); len(missing) != 0 {
		t.Errorf("DefaultStage 沒有等待 %v", missing)
	}
}

// identityTokenLimits 是取得身分 token 的三個條件，seconds 是最長的期限
//
// 日後縮短期限時只改函式的角色：權限上限也套用在執行中的舊版，縮小它會讓舊版立刻換不到 token。
// 用 ForAnyValue 時，同時指定另一個服務也會通過；少了 Null，沒有指定對象也會通過；加上 IfExists，沒有指定期限也會通過
func identityTokenLimits(seconds int) string {
	return fmt.Sprintf("map[ForAllValues:StringEquals:map[sts:IdentityTokenAudience:https://api.anthropic.com] "+
		"Null:map[sts:IdentityTokenAudience:false] NumericLessThanEquals:map[sts:DurationSeconds:%d]]", seconds)
}

// 接受外部請求的函式就算有漏洞，也只拿得到自己需要的：已存的匯率，以及交給 AI 供應商的身分
func TestTheRequestFunctionHasNothingItDoesNotNeed(t *testing.T) {
	template := Load(t)
	want := []string{"dynamodb:GetItem", "logs:CreateLogStream", "logs:PutLogEvents", "sts:GetWebIdentityToken"}
	if actions := template.AllowedActions(t, "ApiRole"); !slices.Equal(actions, want) {
		t.Fatalf("api 函式的角色能執行 %v，應為 %v", actions, want)
	}
	for _, statement := range template.Statements(t, "ApiRole") {
		if identity := slices.Contains(statement.Actions, "sts:GetWebIdentityToken"); identity != slices.Contains(statement.Resources, "*") {
			t.Errorf("%v 的資源是 %v", statement.Actions, statement.Resources)
		} else if identity && (len(statement.Actions) != 1 || fmt.Sprint(statement.Condition) != identityTokenLimits(1800)) {
			t.Errorf("取得身分 token 的條件是 %v", statement.Condition)
		}
	}
}

// 規則與組織的識別碼會指出開發者在供應商的組織，不可以出現在 CloudFormation 的紀錄
func TestProviderIdentifiersAreHidden(t *testing.T) {
	parameters := Load(t).Parameters
	for _, name := range []string{"AnthropicFederationRuleId", "AnthropicOrganizationId"} {
		if parameters[name]["NoEcho"] != true {
			t.Errorf("%s 沒有設定 NoEcho", name)
		}
	}
}

// 兩個識別碼交換時，部署會成功，但每次換發都被拒絕
func TestProviderIdentifiersReachTheRightSetting(t *testing.T) {
	template := Load(t)
	for variable, parameter := range map[string]string{
		"ANTHROPIC_FEDERATION_RULE_ID": "AnthropicFederationRuleId", "ANTHROPIC_ORGANIZATION_ID": "AnthropicOrganizationId",
	} {
		if value := template.Property(t, "ApiFunction", "Environment", "Variables", variable); value != parameter {
			t.Errorf("%s 的值來自 %v，應為 %s", variable, value, parameter)
		}
	}
}

// allows 判斷這些權限能不能對資源執行動作
func allows(statements []Statement, action, resource string) bool {
	return slices.ContainsFunc(statements, func(statement Statement) bool {
		return slices.Contains(statement.Actions, action) && covers(statement.Resources, resource)
	})
}

func covers(patterns []string, resource string) bool {
	return slices.ContainsFunc(patterns, func(pattern string) bool {
		// 萬用字元在 IAM 也會符合斜線，換成別的字元再比對
		matched, err := path.Match(strings.ReplaceAll(pattern, "/", "|"), strings.ReplaceAll(resource, "/", "|"))
		return err == nil && matched
	})
}

// 名稱超出 bootstrap.yaml 允許的範圍時，部署會因為沒有權限而失敗，而且 cfn-lint 看不出來
func TestExecutionRoleCoversEveryNamedResource(t *testing.T) {
	template := Load(t)
	// 動作只列建立與刪除，用來確認它們和名稱寫在同一條權限
	arns := map[string]struct {
		property, format string
		actions          []string
	}{
		"AWS::CloudWatch::Alarm": {"AlarmName", "cloudwatch:${AWS::Region}:${AWS::AccountId}:alarm:%s", []string{"cloudwatch:PutMetricAlarm", "cloudwatch:DeleteAlarms"}},
		"AWS::DynamoDB::Table":   {"TableName", "dynamodb:${AWS::Region}:${AWS::AccountId}:table/%s", []string{"dynamodb:CreateTable", "dynamodb:DeleteTable"}},
		"AWS::IAM::Role":         {"RoleName", "iam::${AWS::AccountId}:role/%s", []string{"iam:CreateRole", "iam:PutRolePolicy", "iam:PassRole", "iam:DeleteRole"}},
		"AWS::Lambda::Function":  {"FunctionName", "lambda:${AWS::Region}:${AWS::AccountId}:function:%s", []string{"lambda:CreateFunction", "lambda:DeleteFunction"}},
		"AWS::Logs::LogGroup":    {"LogGroupName", "logs:${AWS::Region}:${AWS::AccountId}:log-group:%s", []string{"logs:CreateLogGroup", "logs:DeleteLogGroup"}},
		"AWS::Scheduler::Schedule": {"Name", "scheduler:${AWS::Region}:${AWS::AccountId}:schedule/buyledger-backend-${Environment}/%s",
			[]string{"scheduler:CreateSchedule", "scheduler:DeleteSchedule"}},
		"AWS::Scheduler::ScheduleGroup": {"Name", "scheduler:${AWS::Region}:${AWS::AccountId}:schedule-group/%s",
			[]string{"scheduler:CreateScheduleGroup", "scheduler:DeleteScheduleGroup"}},
		"AWS::SecretsManager::Secret": {"Name", "secretsmanager:${AWS::Region}:${AWS::AccountId}:secret:%s",
			[]string{"secretsmanager:CreateSecret", "secretsmanager:DeleteSecret"}},
		"AWS::ApiGatewayV2::Integration": {}, "AWS::ApiGatewayV2::Route": {}, "AWS::ApiGatewayV2::Stage": {},
		"AWS::Lambda::EventInvokeConfig": {}, "AWS::Lambda::Permission": {}, "AWS::Logs::MetricFilter": {},
	}
	statements := LoadBootstrap(t).Statements(t, "ExecutionRole")
	for name, resource := range template.Resources {
		arn, known := arns[resource.Type]
		if !known {
			t.Errorf("%s 的類型 %s 還沒有寫明名稱與權限的關係", name, resource.Type)
		}
		if arn.property == "" {
			continue
		}
		full := "arn:${AWS::Partition}:" + fmt.Sprintf(arn.format, template.Property(t, name, arn.property))
		for _, action := range arn.actions {
			if !allows(statements, action, full) {
				t.Errorf("執行角色不能對 %s 執行 %s：%s", name, action, full)
			}
		}
		if resource.Type == "AWS::IAM::Role" {
			boundary := fmt.Sprint(template.Property(t, name, "PermissionsBoundary"))
			if managed := fmt.Sprint(LoadBootstrap(t).Property(t, "FunctionBoundary", "ManagedPolicyName")); !strings.HasSuffix(boundary, ":policy/"+managed) {
				t.Errorf("%s 沒有套用權限邊界：%s", name, boundary)
			}
		}
	}
}

// 後端不保存 AI 供應商的 Key，只有匯率供應商的需要存放
//
// spectra-scenario: backend-deployment / Looking for a key of the AI provider
func TestOnlyTheExchangeRateKeyIsStored(t *testing.T) {
	template := Load(t)
	var names []string
	for name, resource := range template.Resources {
		if resource.Type == "AWS::SecretsManager::Secret" {
			names = append(names, fmt.Sprint(template.Property(t, name, "Name")))
		}
	}
	if len(names) != 1 || names[0] != "buyledger/backend/${Environment}/exchange-rate" {
		t.Errorf("模板建立的 secret 是 %v", names)
	}
}

// 部署流程以自己的身分寫入 Key 與呼叫兩個函式，那時 stack 已經更新完成
func TestDeployRoleCoversTheSecretsAndTheFunctions(t *testing.T) {
	template := Load(t)
	statements := LoadBootstrap(t).Statements(t, "DeployRole")
	require := func(action, resource string) {
		t.Helper()
		if full := "arn:${AWS::Partition}:" + resource; !allows(statements, action, full) {
			t.Errorf("部署角色不能對 %s 執行 %s", full, action)
		}
	}
	for name, resource := range template.Resources {
		if resource.Type == "AWS::SecretsManager::Secret" {
			require("secretsmanager:PutSecretValue", fmt.Sprint("secretsmanager:${AWS::Region}:${AWS::AccountId}:secret:", template.Property(t, name, "Name")))
		}
	}
	for _, function := range []string{"ApiFunction", "RefreshRatesFunction"} {
		require("lambda:InvokeFunction", fmt.Sprint("lambda:${AWS::Region}:${AWS::AccountId}:function:", template.Property(t, function, "FunctionName")))
	}
}

// 執行角色能改信任條件與刪除角色，只靠名稱和部署身分錯開；改名後重疊時，不需要核准的測試部署就能改到部署身分
func TestExecutionRoleCannotReachTheDeploymentIdentities(t *testing.T) {
	bootstrap := LoadBootstrap(t)
	environments := []string{"test", "production"}
	in := func(environment, text string) string { return strings.ReplaceAll(text, "${Environment}", environment) }
	for name, resource := range bootstrap.Resources {
		if resource.Type != "AWS::IAM::Role" {
			continue
		}
		role := fmt.Sprint("arn:${AWS::Partition}:iam::${AWS::AccountId}:role/", bootstrap.Property(t, name, "RoleName"))
		for _, statement := range bootstrap.Statements(t, "ExecutionRole") {
			if !slices.ContainsFunc(statement.Actions, func(action string) bool { return strings.HasPrefix(action, "iam:") }) {
				continue
			}
			for _, pattern := range statement.Resources {
				for _, own := range environments {
					for _, other := range environments {
						if covers([]string{in(own, pattern)}, in(other, role)) {
							t.Errorf("%s 的執行角色能對 %s 執行 %v", own, in(other, role), statement.Actions)
						}
					}
				}
			}
		}
	}
}

// 換掉它們，已安裝的 App 就連不上後端，或警報沒有人收到
func TestDeploymentsCannotTouchTheAddressOrTheRecipients(t *testing.T) {
	bootstrap := LoadBootstrap(t)
	for name, kind := range map[string]string{"Api": "AWS::ApiGatewayV2::Api", "AlarmTopic": "AWS::SNS::Topic"} {
		if bootstrap.Resources[name].Type != kind {
			t.Errorf("bootstrap.yaml 沒有 %s", name)
		}
		for other, resource := range Load(t).Resources {
			if resource.Type == kind {
				t.Errorf("service.yaml 的 %s 應該放在 bootstrap.yaml", other)
			}
		}
	}
	api := bootstrap.Resources["Api"]
	if api.DeletionPolicy != "RetainExceptOnCreate" || api.UpdateReplacePolicy != "Retain" {
		t.Errorf("API 刪除時是 %s，取代時是 %s", api.DeletionPolicy, api.UpdateReplacePolicy)
	}
	for _, statement := range bootstrap.Statements(t, "ExecutionRole") {
		if !slices.ContainsFunc(statement.Actions, func(action string) bool { return strings.HasPrefix(action, "apigateway:") }) {
			continue
		}
		for _, resource := range statement.Resources {
			// 標籤的路徑帶有編碼過的 ARN
			if !strings.Contains(resource, "::/apis/${Api}/") && !strings.HasSuffix(resource, "%2Fapis%2F${Api}%2Fstages%2F*") {
				t.Errorf("執行角色能修改 API 本身或其他的 API：%s", resource)
			}
		}
	}
	// 少了這兩個動作，建立帶有標籤的 stage 會被拒絕
	for _, action := range []string{"apigateway:TagResource", "apigateway:UntagResource"} {
		if !slices.Contains(bootstrap.AllowedActions(t, "ExecutionRole"), action) {
			t.Errorf("執行角色沒有 %s", action)
		}
	}
}

// 測試環境的身分不能影響正式環境或帳戶內的其他專案
func TestPermissionsStayInsideTheEnvironment(t *testing.T) {
	bootstrap := LoadBootstrap(t)
	// 只列出名稱與設定，AWS 不支援限制到單一資源或查詢時不帶名稱
	listing := []string{"cloudwatch:DescribeAlarms", "logs:DescribeIndexPolicies", "logs:DescribeLogGroups", "logs:DescribeResourcePolicies"}
	// 少了條件，部署流程就能建立沒有權限上限的角色、把角色交給別的服務，或讓警報觸發別的動作
	const withinBoundary = "map[StringEquals:map[iam:PermissionsBoundary:FunctionBoundary]]"
	conditions := map[string]string{
		"ExecutionRole iam:CreateRole": withinBoundary, "ExecutionRole iam:DeleteRolePolicy": withinBoundary,
		"ExecutionRole iam:PutRolePermissionsBoundary": withinBoundary, "ExecutionRole iam:PutRolePolicy": withinBoundary,
		"ExecutionRole iam:PassRole":              "map[StringEquals:map[iam:PassedToService:[lambda.amazonaws.com scheduler.amazonaws.com]]]",
		"DeployRole iam:PassRole":                 "map[StringEquals:map[iam:PassedToService:cloudformation.amazonaws.com]]",
		"ExecutionRole cloudwatch:PutMetricAlarm": "map[ForAllValues:StringEquals:map[cloudwatch:AlarmActions:AlarmTopic]]",
		// 這個動作沒有資源可以指定，由條件限制對象與期限
		"FunctionBoundary sts:GetWebIdentityToken": identityTokenLimits(1800),
	}
	forbidden := []string{
		"cloudwatch:PutCompositeAlarm", "cloudwatch:PutLogAlarm", "iam:AttachRolePolicy", "iam:DeleteRolePermissionsBoundary",
	}
	statements := map[string][]Statement{
		"DeployRole": bootstrap.Statements(t, "DeployRole"), "ExecutionRole": bootstrap.Statements(t, "ExecutionRole"),
		"FunctionBoundary": bootstrap.PolicyStatements(t, "FunctionBoundary"),
	}
	for owner, list := range statements {
		for _, statement := range list {
			for _, action := range statement.Actions {
				if strings.Contains(action, "*") || strings.HasPrefix(action, "sns:") && action != "sns:GetTopicAttributes" {
					t.Errorf("%s 不該有 %s", owner, action)
				}
				if action == "secretsmanager:GetSecretValue" && owner != "FunctionBoundary" {
					t.Errorf("%s 能讀取 Key", owner)
				}
				limited := owner == "ExecutionRole" && slices.Contains(listing, action) || owner+" "+action == "FunctionBoundary sts:GetWebIdentityToken"
				if slices.Contains(statement.Resources, "*") && !limited {
					t.Errorf("%s 能對所有資源執行 %s", owner, action)
				}
				if want := conditions[owner+" "+action]; want != "" && fmt.Sprint(statement.Condition) != want {
					t.Errorf("%s 的 %s 條件是 %v，應為 %s", owner, action, statement.Condition, want)
				}
				if slices.Contains(forbidden, action) {
					t.Errorf("%s 不該有 %s", owner, action)
				}
			}
			for _, resource := range statement.Resources {
				// 其餘是同一份模板內的資源
				name, _, _ := strings.Cut(strings.TrimPrefix(resource, "${"), ".")
				_, own := bootstrap.Resources[name]
				if resource != "*" && !own && !strings.Contains(resource, "${Environment}") && !strings.Contains(resource, "${Api}") {
					t.Errorf("%s 的 %v 沒有限制環境：%s", owner, statement.Actions, resource)
				}
			}
		}
	}

	trust := fmt.Sprint(bootstrap.Property(t, "DeployRole", "AssumeRolePolicyDocument", "Statement"))
	if strings.Count(trust, "Principal") != 1 || strings.Contains(trust, "StringLike") {
		t.Errorf("部署角色信任的對象不只一個：%s", trust)
	}
	for _, want := range []string{
		"Action:sts:AssumeRoleWithWebIdentity", "StringEquals:map[",
		"token.actions.githubusercontent.com:aud:sts.amazonaws.com token.actions.githubusercontent.com:sub:${GitHubSubjectPrefix}:environment:backend-${Environment}]",
	} {
		if !strings.Contains(trust, want) {
			t.Errorf("部署角色的信任條件沒有 %q：%s", want, trust)
		}
	}
	if trust := fmt.Sprint(bootstrap.Property(t, "ExecutionRole", "AssumeRolePolicyDocument", "Statement")); !strings.Contains(trust, "Principal:map[Service:cloudformation.amazonaws.com]") ||
		strings.Count(trust, "Principal") != 1 {
		t.Errorf("執行角色信任的是 %s", trust)
	}
}

// 漏掉 !Ref 時，其他測試與 cfn-lint 都看不出來
func TestReferencesAreNotPlainText(t *testing.T) {
	for _, name := range []string{"bootstrap.yaml", "service.yaml"} {
		if plain := PlainReferences(t, name); len(plain) != 0 {
			t.Errorf("%s 有沒加上 !Ref 的名稱：%v", name, plain)
		}
	}
}
