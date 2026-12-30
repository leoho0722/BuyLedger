package main

import (
	"bytes"
	"context"
	"encoding/json"
	"os"
	"regexp"
	"strings"
	"testing"
	"time"

	"github.com/aws/aws-lambda-go/events"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/accesstoken"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/failure"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/httpapi"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/lambdaenv"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/providertest"
)

// checkEvent 是部署流程送出的事件
const checkEvent = `{"check": "ai-credential"}`

const checkPassed = `{"status":"ok"}`

func checkFailed(category string) string { return `{"status":"failed","category":"` + category + `"}` }

func (f *fixture) requireCheck(t *testing.T, want string) {
	t.Helper()
	if got := strings.TrimSpace(string(f.invoke(t, []byte(checkEvent)))); got != want {
		t.Fatalf("檢查的結果是 %s，應為 %s", got, want)
	}
}

// 名稱只改了一邊時，函式會把它當成沒有 App Check token 的請求，部署要到真的執行才會發現
func TestTheDeploymentScriptSendsTheCheckEvent(t *testing.T) {
	script, err := os.ReadFile("../../scripts/check-ai-credential.sh")
	if err != nil {
		t.Fatal(err)
	}
	payload := regexp.MustCompile(`--payload '([^']+)'`).FindSubmatch(script)
	if payload == nil {
		t.Fatal("腳本沒有送出事件")
	}
	if got := strings.TrimSpace(string(newFixture(t).invoke(t, payload[1]))); got != checkPassed {
		t.Fatalf("檢查的結果是 %s", got)
	}
}

func TestCheckConfirmsANewToken(t *testing.T) {
	f := newFixture(t)
	f.requireCheck(t, checkPassed)
	if f.provider.Exchanges() != 1 || len(f.provider.Requests("/v1/models")) != 1 {
		t.Fatal("沒有換取 token 並以它讀取模型清單")
	}
	// 規則期限剛好足夠時也要通過，實際的 1 小時會扣掉換發花的時間
	f.provider.AnswerExchange(providertest.Response{Status: 200, Body: providertest.TokenBody(providertest.AccessToken(1), map[string]any{"expires_in": 3500})})
	f.requireCheck(t, checkPassed)
	if f.log.Len() != 0 {
		t.Fatalf("通過時不需要紀錄：%s", f.log.String())
	}
}

// 每一種失敗都要有分類，部署流程以它決定要不要繼續
//
// spectra-scenario: backend-deployment / The federation rule keeps the lifetime that the provider suggests
func TestCheckReportsWhyItFailed(t *testing.T) {
	identity := func(status int, code string) func(*fixture) {
		return func(f *fixture) { f.aws.FailIdentityToken(status, code) }
	}
	exchange := func(status int, changes map[string]any) func(*fixture) {
		return func(f *fixture) {
			body := providertest.ErrorBody
			if status == 200 {
				body = providertest.TokenBody(providertest.AccessToken(1), changes)
			}
			f.provider.AnswerExchange(providertest.Response{Status: status, Body: body})
		}
	}
	models := func(status int) func(*fixture) { return func(f *fixture) { f.provider.AnswerModels(status) } }
	for name, test := range map[string]struct {
		prepare  func(*fixture)
		category string
	}{
		"帳戶沒有開啟":       {identity(400, "OutboundWebIdentityFederationDisabled"), "federation-disabled"},
		"期限超過角色憑證":     {identity(400, "SessionDurationEscalation"), "session-too-short"},
		"沒有權限":         {identity(403, "AccessDenied"), "access-denied"},
		"AWS 節流":       {identity(400, "Throttling"), "cloud-unavailable"},
		"其他 AWS 錯誤":    {identity(400, "ValidationError"), "aws-ValidationError"},
		"供應商暫時不能換發":    {exchange(503, nil), "exchange-unavailable"},
		"供應商拒絕換發":      {exchange(401, nil), "exchange-rejected"},
		"剩餘時間不到 300 秒": {exchange(200, map[string]any{"expires_in": 299}), "short-lifetime"},
		"權限不對":         {exchange(200, map[string]any{"scope": "workspace:developer"}), "wrong-scope"},
		"規則的期限是 600 秒": {exchange(200, map[string]any{"expires_in": 600}), "short-lifetime"},
		"規則的期限差一點":     {exchange(200, map[string]any{"expires_in": 3499}), "short-lifetime"},
		"供應商暫時不能讀模型清單": {models(529), "provider-unavailable"},
		"供應商拒絕 token":  {models(401), "credential-rejected"},
	} {
		t.Run(name, func(t *testing.T) {
			f := newFixture(t)
			test.prepare(f)
			f.requireCheck(t, checkFailed(test.category))
			var entry struct{ Level, Message, Category string }
			if err := json.Unmarshal(f.log.Bytes(), &entry); err != nil {
				t.Fatalf("應該只有一筆 log：%s", f.log.String())
			}
			if entry.Level != "WARN" || entry.Message != "ai credential check failed" || entry.Category != test.category {
				t.Fatalf("log 是 %s", f.log.String())
			}
			f.requireNothingSecret(t)
		})
	}
}

// 逾時、連不上與程式當掉不容易以假端點重現，直接替換兩個步驟
func TestCheckReportsFailuresOfEitherStep(t *testing.T) {
	const token = "example-access-token"
	exchanged := func(context.Context) (accesstoken.Token, error) {
		return accesstoken.Token{Value: token, ExpiresAt: time.Unix(3600, 0)}, nil
	}
	accepted := func(context.Context, string) error { return nil }
	for name, test := range map[string]struct {
		exchange func(context.Context) (accesstoken.Token, error)
		confirm  func(context.Context, string) error
		category string
	}{
		"換發逾時": {func(context.Context) (accesstoken.Token, error) {
			return accesstoken.Token{}, failure.New("timeout", nil)
		}, accepted, "timeout"},
		"連不到模型清單": {exchanged, func(context.Context, string) error { return failure.New("unreachable", nil) }, "unreachable"},
		"換發時當掉":   {func(context.Context) (accesstoken.Token, error) { panic(token) }, accepted, "panic"},
		"讀取時當掉":   {exchanged, func(context.Context, string) error { panic(token) }, "panic"},
	} {
		t.Run(name, func(t *testing.T) {
			var log bytes.Buffer
			check := credentialCheck{test.exchange, test.confirm, lambdaenv.NewLogger(&log), func() time.Time { return time.Unix(0, 0) }}
			if got := check.run(context.Background()); got != (checkResult{"failed", test.category}) {
				t.Fatalf("得到 %+v，分類應為 %s", got, test.category)
			}
			if strings.Contains(log.String(), token) || !strings.Contains(log.String(), test.category) {
				t.Fatalf("log 是 %s", log.String())
			}
		})
	}
}

// 檢查自己換一個 token，不使用也不影響 App 正在用的那一個
func TestCheckLeavesTheTokenOfTheAppAlone(t *testing.T) {
	f := newFixture(t)
	first, _, _ := f.requestToken(t)
	f.clock.advance(time.Minute)
	f.requireCheck(t, checkPassed)
	if token, expiresAfter, _ := f.requestToken(t); token != first || expiresAfter != 3540 {
		t.Fatalf("檢查後發放 %q，剩 %d 秒", token, expiresAfter)
	}
	if exchanges := f.provider.Exchanges(); exchanges != 2 {
		t.Fatalf("換發了 %d 次，應該是 App 與檢查各一次", exchanges)
	}
}

func TestCheckLeavesTheWaitAfterAFailureAlone(t *testing.T) {
	// 檢查失敗後，App 的請求不必等待
	f := newFixture(t)
	f.provider.AnswerExchange(providertest.Response{Status: 503})
	f.requireCheck(t, checkFailed("exchange-unavailable"))
	f.provider.AnswerExchange(providertest.Response{})
	if _, _, status := f.requestToken(t); status != 200 {
		t.Fatalf("檢查失敗後，App 的請求得到 %d", status)
	}

	// App 的請求失敗後，檢查照樣立刻換發，也不會讓 App 提早重試
	f = newFixture(t)
	f.provider.AnswerExchange(providertest.Response{Status: 503})
	f.requestToken(t)
	f.provider.AnswerExchange(providertest.Response{})
	f.requireCheck(t, checkPassed)
	if _, _, status := f.requestToken(t); status != 503 {
		t.Fatalf("30 秒內 App 的請求得到 %d", status)
	}
}

// App 能決定的只有請求的內容、標頭與查詢參數，都在事件的內層
//
// spectra-scenario: backend-deployment / An app request imitates the check
func TestAppRequestsCannotStartTheCheck(t *testing.T) {
	f := newFixture(t)
	want := map[string]int{
		"GET /v1/exchange-rates/{base}": 503, "GET /v1/currencies": 503, "GET /v1/ai-models": 200, "POST /v1/ai-credentials": 400,
	}
	for _, route := range httpapi.RouteKeys() {
		request := events.APIGatewayV2HTTPRequest{
			RouteKey: route, Body: checkEvent, RawQueryString: "check=ai-credential",
			Headers:               map[string]string{"check": "ai-credential"},
			QueryStringParameters: map[string]string{"check": "ai-credential"},
			PathParameters:        map[string]string{"base": "TWD"},
		}
		requireStatus(t, f.send(t, request), 401, "app_check_required")
		requireStatus(t, f.sendAuthorized(t, request), want[route], "")
	}

	// 事件像是 API Gateway 送來的時候，最外層就算有同樣的文字也不執行
	for _, event := range []string{
		`{"check":"ai-credential","routeKey":"GET /v1/ai-models"}`,
		`{"check":"ai-credential","routeKey":null}`,
		`{"check":"ai-credential","requestContext":{}}`,
		`{"check":"something-else"}`,
		`{"check":["ai-credential"]}`,
		`{}`,
	} {
		if response := string(f.invoke(t, []byte(event))); !strings.Contains(response, `"statusCode":401`) {
			t.Errorf("%s 得到 %s", event, response)
		}
	}
	if f.provider.Exchanges() != 0 || strings.Contains(f.log.String(), "check failed") {
		t.Fatal("執行了檢查")
	}
}

func TestMalformedEventIsRejectedWithoutItsContent(t *testing.T) {
	_, err := newFixture(t).function.Invoke(context.Background(), []byte(`["example-access-token"]`))
	if err == nil || err.Error() != errMalformedEvent.Error() {
		t.Fatalf("得到 %v", err)
	}
}
