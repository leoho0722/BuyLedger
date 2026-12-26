package httpapi

import (
	"bytes"
	"context"
	"encoding/base64"
	"encoding/json"
	"errors"
	"log/slog"
	"strconv"
	"strings"
	"testing"
	"time"

	"github.com/aws/aws-lambda-go/events"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/contracttest"
)

const (
	validToken   = "token-known-to-the-test"
	accessToken  = "example-access-token-not-real"
	resourceName = "arn:aws:secretsmanager:region:account:secret:buyledger"
)

// startedAt 是每個測試開始的時刻，時鐘每次讀取都前進 tick，耗時才有固定的值
var startedAt = time.Unix(1766540000, 0)

const tick = 40 * time.Millisecond

// upstreamFailure 模擬雲端服務的失敗：錯誤文字帶有資源名稱，分類才是可以記錄的內容
type upstreamFailure struct{ category string }

func (f upstreamFailure) Error() string    { return "AccessDenied on " + resourceName }
func (f upstreamFailure) Category() string { return f.category }

type stubVerifier struct {
	calls int
	err   error
}

func (s *stubVerifier) Verify(_ context.Context, token string) (Verification, error) {
	s.calls++
	switch {
	case s.err != nil:
		return Verification{}, s.err
	case token == validToken:
		return Verification{Accepted: true, Platform: "ios"}, nil
	default:
		return Verification{Rejection: "token-expired"}, nil
	}
}

type stubRates struct {
	calls      int
	rates      *ExchangeRates
	currencies *Currencies
	err        error
}

func (s *stubRates) ExchangeRates(context.Context, string) (ExchangeRates, bool, error) {
	s.calls++
	if s.err != nil || s.rates == nil {
		return ExchangeRates{}, false, s.err
	}
	return *s.rates, true, nil
}

func (s *stubRates) Currencies(context.Context) (Currencies, bool, error) {
	s.calls++
	if s.err != nil || s.currencies == nil {
		return Currencies{}, false, s.err
	}
	return *s.currencies, true, nil
}

// stubCredentials 回傳固定的 token；remaining 是產生回應時還剩多久，takes 是取得它花掉的時間
type stubCredentials struct {
	calls     int
	remaining time.Duration
	takes     time.Duration
	err       error
	clock     *time.Time
}

func (s *stubCredentials) Credential(context.Context, string) (Credential, error) {
	s.calls++
	*s.clock = s.clock.Add(s.takes)
	return Credential{AccessToken: accessToken, ExpiresAt: s.clock.Add(tick + s.remaining)}, s.err
}

type stubSealer struct {
	sealed []byte
	err    error
}

func (s stubSealer) Seal(provider, credential string) ([]byte, error) {
	if s.err != nil {
		return nil, s.err
	}
	if provider != "anthropic" || credential != accessToken {
		return nil, errors.New("收到的供應商或憑證不對")
	}
	return s.sealed, nil
}

// fixture 是一組接上替身的 Handler，log 寫進記憶體
type fixture struct {
	verifier    *stubVerifier
	rates       *stubRates
	credentials *stubCredentials
	sealer      stubSealer
	log         bytes.Buffer
	handler     *Handler
}

func newFixture(t *testing.T, adjust func(*fixture)) *fixture {
	t.Helper()
	var credential struct{ SealedKey []byte }
	if err := json.Unmarshal(contracttest.Load(t, "ai-credentials.json"), &credential); err != nil {
		t.Fatal(err)
	}
	now := startedAt
	f := &fixture{
		verifier: &stubVerifier{},
		rates: &stubRates{
			rates: &ExchangeRates{
				Base: "TWD", UpdatedAt: 1766534401, NextUpdateAt: 1766620801, Source: "ExchangeRate-API",
				Rates: map[string]string{"BTC": "0.000012", "JPY": "4.7123", "KRW": "44.0500", "TWD": "1", "USD": "0.03174"},
			},
			currencies: &Currencies{UpdatedAt: 1766538000, Codes: []string{"AED", "JPY", "TWD", "USD"}},
		},
		credentials: &stubCredentials{remaining: 3540 * time.Second, clock: &now},
		sealer:      stubSealer{sealed: credential.SealedKey},
	}
	if adjust != nil {
		adjust(f)
	}
	handler, err := New(Dependencies{
		Verifier: f.verifier,
		Rates:    f.rates,
		Bases:    []string{"TWD"},
		Models: AIModels{Providers: []AIProvider{{
			ID: "anthropic", DefaultModel: "example-model-small",
			Models: []AIModel{
				{ID: "example-model-small", Name: "Example Model Small"},
				{ID: "example-model-large", Name: "Example Model Large"},
			},
		}}},
		Credentials: f.credentials,
		NewSealer: func(publicKey []byte) (Sealer, error) {
			if len(publicKey) != 32 {
				return nil, errors.New("公鑰長度不對")
			}
			return f.sealer, nil
		},
		Logger: slog.New(slog.NewJSONHandler(&f.log, nil)),
		Now:    func() time.Time { now = now.Add(tick); return now },
	})
	if err != nil {
		t.Fatal(err)
	}
	f.handler = handler
	return f
}

func (f *fixture) call(t *testing.T, route, body string, headers map[string]string) events.APIGatewayV2HTTPResponse {
	t.Helper()
	request := events.APIGatewayV2HTTPRequest{
		RouteKey: route,
		Headers:  headers,
		Body:     body,
		RequestContext: events.APIGatewayV2HTTPRequestContext{
			RequestID: "request-1",
			HTTP:      events.APIGatewayV2HTTPRequestContextHTTPDescription{SourceIP: "203.0.113.7"},
		},
	}
	if route == "GET /v1/exchange-rates/{base}" {
		request.PathParameters = map[string]string{"base": "TWD"}
	}
	return f.send(t, request)
}

func (f *fixture) send(t *testing.T, request events.APIGatewayV2HTTPRequest) events.APIGatewayV2HTTPResponse {
	t.Helper()
	response, err := f.handler.Handle(context.Background(), request)
	if err != nil {
		t.Fatalf("Handle 不應該回傳錯誤：%v", err)
	}
	return response
}

func authorized() map[string]string {
	return map[string]string{"x-firebase-appcheck": validToken}
}

func sampleRequest(t *testing.T) string {
	return string(contracttest.Load(t, "ai-credentials-request.json"))
}

func requireError(t *testing.T, response events.APIGatewayV2HTTPResponse, status int, code string) {
	t.Helper()
	var body struct {
		Error struct{ Code, Message string }
	}
	if err := json.Unmarshal([]byte(response.Body), &body); err != nil {
		t.Fatalf("錯誤回應不是 JSON：%v，內容 %q", err, response.Body)
	}
	if response.StatusCode != status || body.Error.Code != code || body.Error.Message == "" {
		t.Fatalf("得到 %d %s，應為 %d %s", response.StatusCode, response.Body, status, code)
	}
}

var routes = []string{
	"GET /v1/exchange-rates/{base}", "GET /v1/currencies", "GET /v1/ai-models", "POST /v1/ai-credentials",
}

// spectra-scenario: backend-api-access / A client sends or reads a body / field names per body
// spectra-scenario: backend-api-access / A handler renames a published field
func TestRoutesMatchContractSamples(t *testing.T) {
	samples := map[string]string{
		"GET /v1/exchange-rates/{base}": "exchange-rates.json",
		"GET /v1/currencies":            "currencies.json",
		"GET /v1/ai-models":             "ai-models.json",
		"POST /v1/ai-credentials":       "ai-credentials.json",
	}
	for _, route := range RouteKeys() {
		t.Run(route, func(t *testing.T) {
			response := newFixture(t, nil).call(t, route, sampleRequest(t), authorized())
			if response.StatusCode != 200 {
				t.Fatalf("狀態碼 %d：%s", response.StatusCode, response.Body)
			}
			contracttest.RequireSample(t, samples[route], response.Body)
		})
	}
}

func TestErrorMatchesContractSample(t *testing.T) {
	f := newFixture(t, func(f *fixture) { f.rates.rates = nil })
	response := f.call(t, "GET /v1/exchange-rates/{base}", "", authorized())
	contracttest.RequireSample(t, "error.json", response.Body)
}

// 供應商名稱是選填：沒有時不輸出這個欄位，App 才不會顯示空白的來源
func TestSourceIsOmittedWhenUnknown(t *testing.T) {
	f := newFixture(t, func(f *fixture) { f.rates.rates.Source = "" })
	response := f.call(t, routes[0], "", authorized())
	contracttest.RequireSample(t, "exchange-rates-without-source.json", response.Body)
}

// spectra-scenario: backend-api-access / A genuine app instance calls a route
// spectra-scenario: backend-api-access / A request without a usable token
func TestEveryRouteVerifiesTokenBeforeWorking(t *testing.T) {
	cases := []struct {
		name    string
		headers map[string]string
		err     error
		status  int
		code    string
	}{
		{"沒有標頭", nil, nil, 401, "app_check_required"},
		{"標頭是空白", map[string]string{"x-firebase-appcheck": "  "}, nil, 401, "app_check_required"},
		{"token 沒有通過", map[string]string{"x-firebase-appcheck": "other"}, nil, 401, "app_check_invalid"},
		{"沒有公鑰可以驗證", authorized(), upstreamFailure{"unreachable"}, 503, "verification_unavailable"},
	}
	for _, route := range append(routes, "$default") {
		for _, test := range cases {
			t.Run(route+"／"+test.name, func(t *testing.T) {
				f := newFixture(t, func(f *fixture) { f.verifier.err = test.err })
				response := f.call(t, route, sampleRequest(t), test.headers)
				requireError(t, response, test.status, test.code)
				if f.rates.calls != 0 || f.credentials.calls != 0 {
					t.Fatalf("被拒絕的請求讀了資料 %d 次、取得憑證 %d 次", f.rates.calls, f.credentials.calls)
				}
			})
		}
	}
}

func TestTokenHeaderNameIsCaseInsensitive(t *testing.T) {
	response := newFixture(t, nil).call(t, routes[1], "", map[string]string{"X-Firebase-AppCheck": validToken})
	if response.StatusCode != 200 {
		t.Fatalf("狀態碼 %d", response.StatusCode)
	}
}

// spectra-scenario: backend-api-access / The cloud provider refuses the identity token / error codes
func TestFailuresMapToDocumentedCodes(t *testing.T) {
	failure := upstreamFailure{"access-denied"}
	cases := []struct {
		name   string
		route  string
		adjust func(*fixture)
		status int
		code   string
	}{
		{"還沒有匯率", routes[0], func(f *fixture) { f.rates.rates = nil }, 503, "rates_unavailable"},
		{"還沒有幣別清單", routes[1], func(f *fixture) { f.rates.currencies = nil }, 503, "rates_unavailable"},
		{"匯率讀取失敗", routes[0], func(f *fixture) { f.rates.err = failure }, 500, "internal"},
		{"幣別清單讀取失敗", routes[1], func(f *fixture) { f.rates.err = failure }, 500, "internal"},
		{"取不到憑證", routes[3], func(f *fixture) { f.credentials.err = failure }, 503, "credential_unavailable"},
		{"加密失敗", routes[3], func(f *fixture) { f.sealer.err = failure }, 500, "internal"},
		{"沒有這條路由", "GET /v1/unknown", nil, 500, "internal"},
	}
	for _, test := range cases {
		t.Run(test.name, func(t *testing.T) {
			f := newFixture(t, test.adjust)
			response := f.call(t, test.route, sampleRequest(t), authorized())
			requireError(t, response, test.status, test.code)
			for _, secret := range []string{resourceName, "AccessDenied", accessToken} {
				if strings.Contains(response.Body, secret) || strings.Contains(f.log.String(), secret) {
					t.Fatalf("回應或 log 含有 %q", secret)
				}
			}
		})
	}
}

// spectra-scenario: backend-exchange-rates / Requesting another base currency
func TestOtherBaseCurrencyIsNotServed(t *testing.T) {
	for _, base := range []string{"USD", "twd", ""} {
		f := newFixture(t, nil)
		response := f.send(t, events.APIGatewayV2HTTPRequest{
			RouteKey: routes[0], Headers: authorized(), PathParameters: map[string]string{"base": base},
		})
		requireError(t, response, 404, "unsupported_base")
		if f.rates.calls != 0 {
			t.Fatalf("%q：不應該讀取匯率", base)
		}
	}
}

// spectra-scenario: backend-api-access / A request uses another spelling
// spectra-scenario: backend-ai-service / An unusable public key
func TestCredentialRequestIsValidatedBeforeObtainingOne(t *testing.T) {
	key := base64.StdEncoding.EncodeToString(bytes.Repeat([]byte{0xfb, 0xff, 7, 9}, 8))
	cases := []struct {
		name string
		body string
		code string
	}{
		{"不在選單的供應商", `{"provider":"openai","publicKey":"` + key + `"}`, "unsupported_provider"},
		{"沒有內容", "", "invalid_request"},
		{"不是 JSON", "provider=anthropic", "invalid_request"},
		{"JSON 後面還有內容", `{"provider":"anthropic","publicKey":"` + key + `"}{}`, "invalid_request"},
		{"不是物件", `["anthropic"]`, "invalid_request"},
		{"沒有供應商", `{"publicKey":"` + key + `"}`, "invalid_request"},
		{"沒有公鑰", `{"provider":"anthropic"}`, "invalid_request"},
		{"公鑰是 null", `{"provider":"anthropic","publicKey":null}`, "invalid_request"},
		{"公鑰不是文字", `{"provider":"anthropic","publicKey":1}`, "invalid_request"},
		{"欄位用底線", `{"provider":"anthropic","public_key":"` + key + `"}`, "invalid_request"},
		{"欄位大小寫不同", `{"provider":"anthropic","PublicKey":"` + key + `"}`, "invalid_request"},
		{"欄位重複", `{"provider":"anthropic","publicKey":"` + key + `","publicKey":"` + key + `"}`, "invalid_request"},
		{"公鑰不是 Base64", `{"provider":"anthropic","publicKey":"not base64"}`, "invalid_request"},
		{"公鑰沒有補齊", `{"provider":"anthropic","publicKey":"` + strings.TrimRight(key, "=") + `"}`, "invalid_request"},
		{"公鑰用網址的字母表", `{"provider":"anthropic","publicKey":"` + strings.NewReplacer("+", "-", "/", "_").Replace(key) + `"}`, "invalid_request"},
		{"公鑰有換行", `{"provider":"anthropic","publicKey":"` + key[:20] + `\n` + key[20:] + `"}`, "invalid_request"},
		{"公鑰只有 31 bytes", `{"provider":"anthropic","publicKey":"` + base64.StdEncoding.EncodeToString(make([]byte, 31)) + `"}`, "invalid_request"},
		{"超過 4 KB", `{"provider":"anthropic","publicKey":"` + key + `","padding":"` + strings.Repeat("x", 4096) + `"}`, "invalid_request"},
	}
	for _, test := range cases {
		for _, encoded := range []bool{false, true} {
			f := newFixture(t, nil)
			body := test.body
			if encoded {
				body = base64.StdEncoding.EncodeToString([]byte(body))
			}
			response := f.send(t, events.APIGatewayV2HTTPRequest{
				RouteKey: routes[3], Headers: authorized(), Body: body, IsBase64Encoded: encoded,
			})
			t.Log(test.name, encoded)
			requireError(t, response, 400, test.code)
			if f.credentials.calls != 0 {
				t.Fatal("被拒絕的請求取得了憑證")
			}
		}
	}
}

func TestBodyOfExactlyFourKilobytesIsAccepted(t *testing.T) {
	body := `{"provider":"anthropic","publicKey":"` + base64.StdEncoding.EncodeToString(bytes.Repeat([]byte{9}, 32)) + `","padding":""}`
	body = strings.Replace(body, `"padding":""`, `"padding":"`+strings.Repeat("x", 4096-len(body))+`"`, 1)
	for _, size := range []struct {
		body   string
		status int
	}{{body, 200}, {body + " ", 400}} {
		if response := newFixture(t, nil).call(t, routes[3], size.body, authorized()); response.StatusCode != size.status {
			t.Fatalf("%d bytes 得到 %d，應為 %d", len(size.body), response.StatusCode, size.status)
		}
	}
}

// spectra-scenario: backend-api-access / A newer app sends an unknown field
func TestUnknownRequestFieldIsIgnored(t *testing.T) {
	body := strings.Replace(sampleRequest(t), "{", `{"futureField":{"nested":[1]},`, 1)
	response := newFixture(t, nil).call(t, routes[3], body, authorized())
	if response.StatusCode != 200 {
		t.Fatalf("狀態碼 %d：%s", response.StatusCode, response.Body)
	}
	contracttest.RequireSample(t, "ai-credentials.json", response.Body)
}

func TestBase64EncodedBodyIsDecoded(t *testing.T) {
	f := newFixture(t, nil)
	response := f.send(t, events.APIGatewayV2HTTPRequest{
		RouteKey: routes[3], Headers: authorized(), IsBase64Encoded: true,
		Body: base64.StdEncoding.EncodeToString([]byte(sampleRequest(t))),
	})
	if response.StatusCode != 200 {
		t.Fatalf("狀態碼 %d：%s", response.StatusCode, response.Body)
	}
	response = f.send(t, events.APIGatewayV2HTTPRequest{
		RouteKey: routes[3], Headers: authorized(), IsBase64Encoded: true, Body: "not base64!",
	})
	requireError(t, response, 400, "invalid_request")
}

// 剩餘時間在產生回應時計算，取得憑證花掉的時間也要扣掉；App 來不及使用的 token 不發放
//
// spectra-scenario: backend-ai-service / A token is close to its end
// spectra-scenario: backend-ai-service / The attempt uses up the remaining lifetime
func TestExpiresAfterIsCountedFromTheResponse(t *testing.T) {
	for _, test := range []struct {
		remaining, takes time.Duration
		expiresAfter     int64
	}{
		{3600 * time.Second, 0, 3600},
		{3599*time.Second + 999*time.Millisecond, 0, 3599},
		{300 * time.Second, 0, 300},
		{300 * time.Second, 5 * time.Second, 300},
		{300*time.Second - time.Millisecond, 0, 0},
		{299 * time.Second, 5 * time.Second, 0},
		{-time.Hour, 0, 0},
	} {
		f := newFixture(t, func(f *fixture) { f.credentials.remaining, f.credentials.takes = test.remaining, test.takes })
		response := f.call(t, routes[3], sampleRequest(t), authorized())
		if test.expiresAfter == 0 {
			requireError(t, response, 503, "credential_unavailable")
			if !strings.Contains(f.log.String(), `"category":"token-expiring"`) || strings.Contains(response.Body, "sealedKey") {
				t.Fatalf("剩 %v：log 是 %s，回應是 %s", test.remaining, f.log.String(), response.Body)
			}
			continue
		}
		var body struct{ ExpiresAfter json.Number }
		if err := json.Unmarshal([]byte(response.Body), &body); err != nil || response.StatusCode != 200 {
			t.Fatalf("剩 %v：得到 %d %s", test.remaining, response.StatusCode, response.Body)
		}
		if body.ExpiresAfter.String() != strconv.FormatInt(test.expiresAfter, 10) {
			t.Errorf("剩 %v：expiresAfter 是 %s，應為 %d", test.remaining, body.ExpiresAfter, test.expiresAfter)
		}
	}
}

// spectra-scenario: backend-api-access / Reading any response
func TestEveryResponseForbidsHTTPCaching(t *testing.T) {
	for _, route := range append(routes, "GET /v1/unknown") {
		for _, headers := range []map[string]string{authorized(), nil} {
			response := newFixture(t, nil).call(t, route, sampleRequest(t), headers)
			if response.Headers["Cache-Control"] != "no-store" || response.Headers["Content-Type"] != "application/json" {
				t.Fatalf("%s 的標頭不對：%v", route, response.Headers)
			}
		}
	}
}

// spectra-scenario: backend-api-access / Inspecting the log of a credential request
func TestCredentialRequestWritesOneLogEntryWithoutSecrets(t *testing.T) {
	f := newFixture(t, nil)
	response := f.call(t, routes[3], sampleRequest(t), authorized())
	var entry map[string]any
	if err := json.Unmarshal(f.log.Bytes(), &entry); err != nil {
		t.Fatalf("應該剛好有一筆 JSON log：%v\n%s", err, f.log.String())
	}
	for field, expected := range map[string]any{
		"gatewayRequestId": "request-1", "platform": "ios", "route": routes[3], "status": float64(200), "durationMs": float64(80),
	} {
		if entry[field] != expected {
			t.Errorf("%s 是 %v，應為 %v", field, entry[field], expected)
		}
	}
	if _, exists := entry["errorCode"]; exists {
		t.Error("成功的請求不應該有 errorCode")
	}
	var request, credential map[string]any
	_ = json.Unmarshal([]byte(sampleRequest(t)), &request)
	_ = json.Unmarshal([]byte(response.Body), &credential)
	for _, value := range []string{
		validToken, accessToken, "203.0.113.7", request["publicKey"].(string), credential["sealedKey"].(string),
	} {
		if strings.Contains(f.log.String(), value) {
			t.Errorf("log 含有不該記錄的值 %q", value)
		}
	}
}

func TestFailureLogCarriesCodeAndCategory(t *testing.T) {
	f := newFixture(t, func(f *fixture) { f.credentials.err = upstreamFailure{"access-denied"} })
	f.call(t, routes[3], sampleRequest(t), authorized())
	var entry map[string]any
	if err := json.Unmarshal(f.log.Bytes(), &entry); err != nil {
		t.Fatal(err)
	}
	if entry["errorCode"] != "credential_unavailable" || entry["category"] != "access-denied" || entry["level"] != "ERROR" {
		t.Fatalf("log 內容不對：%v", entry)
	}
}

// 回應不說明原因，log 要能分辨是 App ID 清單設錯還是亂送的 token
func TestRejectionIsLoggedButNotAnswered(t *testing.T) {
	f := newFixture(t, nil)
	response := f.call(t, routes[1], "", map[string]string{"x-firebase-appcheck": "other"})
	requireError(t, response, 401, "app_check_invalid")
	if strings.Contains(response.Body, "expired") {
		t.Fatalf("回應說明了原因：%s", response.Body)
	}
	if !strings.Contains(f.log.String(), `"category":"token-expired"`) || strings.Contains(f.log.String(), "platform") ||
		!strings.Contains(f.log.String(), `"level":"INFO"`) {
		t.Fatalf("log 內容不對：%s", f.log.String())
	}
}

// 沒有分類的錯誤只能記成 unknown：它的文字可能帶有資源名稱
func TestUncategorizedFailureIsNotLoggedVerbatim(t *testing.T) {
	f := newFixture(t, func(f *fixture) { f.rates.err = errors.New("raw " + resourceName) })
	requireError(t, f.call(t, routes[1], "", authorized()), 500, "internal")
	if strings.Contains(f.log.String(), resourceName) || !strings.Contains(f.log.String(), `"category":"unknown"`) {
		t.Fatalf("log 內容不對：%s", f.log.String())
	}
}

type panickingVerifier struct{}

func (panickingVerifier) Verify(context.Context, string) (Verification, error) {
	panic("raw " + resourceName)
}

func TestPanicBecomesInternalError(t *testing.T) {
	f := newFixture(t, nil)
	f.handler.deps.Verifier = panickingVerifier{}
	requireError(t, f.call(t, routes[1], "", authorized()), 500, "internal")
	if strings.Contains(f.log.String(), resourceName) || !strings.Contains(f.log.String(), `"category":"panic"`) {
		t.Fatalf("log 內容不對：%s", f.log.String())
	}
}

func TestNewRejectsMissingDependencies(t *testing.T) {
	if _, err := New(Dependencies{}); err == nil {
		t.Fatal("缺少實作時應該回傳錯誤")
	}
}
