package main

import (
	"maps"
	"slices"
	"strconv"
	"testing"
	"time"

	"github.com/aws/aws-lambda-go/events"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/appchecktest"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/contracttest"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/httpapi"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/providertest"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/templatetest"
)

func TestTemplateSetsEveryRequiredVariable(t *testing.T) {
	want := slices.Sorted(maps.Keys(environment()))
	if got := templatetest.Load(t).EnvironmentVariables(t, "ApiFunction"); !slices.Equal(got, want) {
		t.Fatalf("模板設定了 %v，程式需要 %v", got, want)
	}
}

// 模板少了一條時 App 會得到 404，多了一條時程式會回 500
func TestTemplatePublishesEveryRoute(t *testing.T) {
	if got, want := templatetest.Load(t).RouteKeys(t), httpapi.RouteKeys(); !slices.Equal(got, want) {
		t.Fatalf("模板的路由是 %v，程式的是 %v", got, want)
	}
}

// 警報以 log 的欄位計算，欄位改名時模板不會報錯，警報只是不再觸發
func TestAlarmsCountTheLogOfTheProgram(t *testing.T) {
	template := templatetest.Load(t)
	f := newFixture(t)
	requireCounts := func(step string, issued int, rejected int, degraded int) {
		t.Helper()
		log := f.log.String()
		f.log.Reset()
		for name, want := range map[string]int{
			"CredentialsIssuedMetric": issued, "AppCheckRejectedMetric": rejected, "DegradedMetric": degraded,
		} {
			if got := template.CountMatches(t, name, log); got != want {
				t.Errorf("%s：%s 計入 %d 筆，應為 %d\n%s", step, name, got, want, log)
			}
		}
	}

	credential := events.APIGatewayV2HTTPRequest{RouteKey: "POST /v1/ai-credentials", Body: string(contracttest.Load(t, "ai-credentials-request.json"))}
	requireStatus(t, f.sendAuthorized(t, credential), 200, "sealedKey")
	requireCounts("發放 token", 1, 0, 0)

	requireStatus(t, f.sendAuthorized(t, events.APIGatewayV2HTTPRequest{RouteKey: "GET /v1/ai-models"}), 200, "")
	requireCounts("讀取選單", 0, 0, 0)

	for token, rejected := range map[string]int{"": 0, appchecktest.Token(t, appchecktest.NewKey(t, "other"), nil): 1} {
		request := events.APIGatewayV2HTTPRequest{RouteKey: "GET /v1/ai-models", Headers: map[string]string{}}
		if token != "" {
			request.Headers["x-firebase-appcheck"] = token
		}
		requireStatus(t, f.send(t, request), 401, "")
		requireCounts("被拒絕的請求", 0, rejected, 0)
	}

	// 換不到新的 token 時仍發放記憶體內的，回應是 200，只有 log 看得出來
	f.clock.advance(31 * time.Minute)
	f.provider.AnswerExchange(providertest.Response{Status: 401, Body: providertest.ErrorBody})
	requireStatus(t, f.sendAuthorized(t, credential), 200, "sealedKey")
	requireCounts("沿用記憶體內的 token", 1, 0, 1)
	requireStatus(t, f.sendAuthorized(t, credential), 200, "sealedKey")
	requireCounts("30 秒內沒有再換發", 1, 0, 0)

	// 沒有 token 可以發放時也計入一筆：用量低時次數不到 5xx 警報的門檻
	f.clock.advance(25 * time.Minute)
	requireStatus(t, f.sendAuthorized(t, credential), 503, "credential_unavailable")
	requireCounts("沒有 token 可以發放", 0, 0, 1)

	// 部署流程自己會通知，警報只計算 App 遇到的問題
	f.requireCheck(t, checkFailed("exchange-rejected"))
	requireCounts("部署流程的檢查失敗", 0, 0, 0)

	// 5xx 已有自己的警報，不重複計入
	f.aws.Fail("AccessDeniedException")
	requireStatus(t, f.sendAuthorized(t, ratesRequest), 500, "internal")
	requireCounts("讀取資料表失敗", 0, 0, 0)
}

// 權限只允許一個對象與最長的期限，程式要求的超出時，每次換發都會被拒絕
//
// 角色和程式一起部署，期限要相同；權限上限由使用者另外部署，也套用在執行中的舊版，所以縮短期限時它維持原值
func TestTemplateAllowsTheIdentityTokenOfTheProgram(t *testing.T) {
	f := newFixture(t)
	f.requestToken(t)
	seconds := func(value any) int {
		number, err := strconv.Atoi(value.(string))
		if err != nil {
			t.Fatal(err)
		}
		return number
	}
	calls := f.aws.Calls("GetWebIdentityToken")
	if len(calls) != 1 {
		t.Fatalf("取得身分 token %d 次", len(calls))
	}
	for owner, statements := range map[string][]templatetest.Statement{
		"ApiRole":          templatetest.Load(t).Statements(t, "ApiRole"),
		"FunctionBoundary": templatetest.LoadBootstrap(t).PolicyStatements(t, "FunctionBoundary"),
	} {
		index := slices.IndexFunc(statements, func(statement templatetest.Statement) bool {
			return slices.Contains(statement.Actions, "sts:GetWebIdentityToken")
		})
		if index < 0 {
			t.Errorf("%s 不能取得身分 token", owner)
			continue
		}
		condition := statements[index].Condition
		audience := condition["ForAllValues:StringEquals"].(map[string]any)["sts:IdentityTokenAudience"]
		longest := seconds(condition["NumericLessThanEquals"].(map[string]any)["sts:DurationSeconds"])
		requested := seconds(calls[0].Input["DurationSeconds"])
		if calls[0].Input["Audience.member.1"] != audience || requested > longest || owner == "ApiRole" && requested != longest {
			t.Errorf("%s 允許 %v 與 %d 秒，程式要求的是 %v", owner, audience, longest, calls[0].Input)
		}
	}
}
