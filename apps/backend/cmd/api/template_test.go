package main

import (
	"context"
	"maps"
	"slices"
	"testing"
	"time"

	"github.com/aws/aws-lambda-go/events"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/appchecktest"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/contracttest"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/lambdaenv"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/templatetest"
)

func TestTemplateSetsEveryRequiredVariable(t *testing.T) {
	want := slices.Sorted(maps.Keys(environment()))
	if got := templatetest.Load(t).EnvironmentVariables(t, "ApiFunction"); !slices.Equal(got, want) {
		t.Fatalf("模板設定了 %v，程式需要 %v", got, want)
	}
}

// 模板少了一條時 App 會得到 404，多了一條時程式不認得
func TestTemplatePublishesEveryRoute(t *testing.T) {
	want := []string{
		"GET /v1/ai-models", "GET /v1/currencies", "GET /v1/exchange-rates/{base}", "POST /v1/ai-credentials",
	}
	routes := templatetest.Load(t).RouteKeys(t)
	if !slices.Equal(routes, want) {
		t.Fatalf("模板的路由是 %v，應為 %v", routes, want)
	}
	f := newFixture(t)
	for _, route := range routes {
		if response := f.call(t, events.APIGatewayV2HTTPRequest{RouteKey: route}); response.StatusCode == 500 {
			t.Errorf("程式不認得 %s", route)
		}
	}
}

// 警報以 log 的欄位計算，欄位改名時模板不會報錯，警報只是不再觸發
func TestAlarmsCountTheLogOfTheProgram(t *testing.T) {
	template := templatetest.Load(t)
	f := newFixture(t)
	current := time.Now()
	values := environment()
	handler, err := newHandler(f.aws.Config(), testMenu, func(name string) string { return values[name] },
		lambdaenv.NewLogger(&f.log), func() time.Time { return current })
	if err != nil {
		t.Fatal(err)
	}
	f.handler = handler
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
	requireStatus(t, f.call(t, credential), 200, "sealedKey")
	requireCounts("發放 Key", 1, 0, 0)

	requireStatus(t, f.call(t, events.APIGatewayV2HTTPRequest{RouteKey: "GET /v1/ai-models"}), 200, "")
	requireCounts("讀取選單", 0, 0, 0)

	for token, rejected := range map[string]int{"": 0, appchecktest.Token(t, appchecktest.NewKey(t, "other"), nil): 1} {
		request := events.APIGatewayV2HTTPRequest{RouteKey: "GET /v1/ai-models", Headers: map[string]string{}}
		if token != "" {
			request.Headers["x-firebase-appcheck"] = token
		}
		response, err := f.handler.Handle(context.Background(), request)
		if err != nil {
			t.Fatal(err)
		}
		requireStatus(t, response, 401, "")
		requireCounts("被拒絕的請求", 0, rejected, 0)
	}

	// 讀不到新的 Key 時仍發放舊的，回應是 200，只有 log 看得出來
	current = current.Add(6 * time.Minute)
	f.aws.Fail("AccessDeniedException")
	requireStatus(t, f.call(t, credential), 200, "sealedKey")
	requireCounts("沿用舊的 Key", 1, 0, 1)

	// 5xx 已有自己的警報，不重複計入
	requireStatus(t, f.call(t, ratesRequest), 500, "internal")
	requireCounts("讀取資料表失敗", 0, 0, 0)
}
