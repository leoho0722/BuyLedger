package main

import (
	"bytes"
	"context"
	"crypto/ecdh"
	"crypto/hpke"
	"encoding/base64"
	"encoding/json"
	"io"
	"maps"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/aws/aws-lambda-go/events"
	"github.com/aws/aws-lambda-go/lambda"
	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/service/dynamodb"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/accesstoken"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/aimodels"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/appchecktest"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/awstest"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/contracttest"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/lambdaenv"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/providertest"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/rates"
)

const (
	table       = "example-table"
	refreshedAt = 1766538000
)

// testMenu 是契約樣本使用的假選單，實際的選單改變時樣本不受影響
var testMenu = aimodels.Menu{Providers: []aimodels.Provider{{
	ID: "anthropic", DefaultModel: "example-model-small",
	Models: []aimodels.Model{
		{ID: "example-model-small", Name: "Example Model Small"},
		{ID: "example-model-large", Name: "Example Model Large"},
	},
}}}

func environment() map[string]string {
	return map[string]string{
		"RATES_TABLE":                  table,
		"ANTHROPIC_FEDERATION_RULE_ID": providertest.RuleID,
		"ANTHROPIC_ORGANIZATION_ID":    providertest.OrganizationID,
		"FIREBASE_PROJECT_ID":          appchecktest.ProjectID,
		"FIREBASE_APP_IDS":             "1:1234567890:android:fedcba9876543210," + appchecktest.AppID,
	}
}

// clock 是測試的時鐘，假端點會在另一個 goroutine 推進它
type clock struct {
	mu      sync.Mutex
	current time.Time
}

func (c *clock) now() time.Time {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.current
}

func (c *clock) advance(duration time.Duration) {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.current = c.current.Add(duration)
}

type fixture struct {
	aws      *awstest.Server
	provider *providertest.Server
	key      appchecktest.Key
	clock    *clock
	log      bytes.Buffer
	function lambda.Handler
}

func newFixture(t *testing.T) *fixture {
	t.Helper()
	f := &fixture{
		aws: awstest.New(t), provider: providertest.New(t), key: appchecktest.NewKey(t, "first"), clock: &clock{current: time.Now()},
	}
	appchecktest.New(t, f.key)
	values := environment()
	config := f.aws.Config()
	// 分類由第一次的錯誤決定，測試不等待 SDK 重試的間隔
	config.Retryer = func() aws.Retryer { return aws.NopRetryer{} }
	function, err := newFunction(config, f.provider.URL, testMenu, func(name string) string { return values[name] },
		lambdaenv.NewLogger(&f.log), f.clock.now)
	if err != nil {
		t.Fatal(err)
	}
	f.function = lambda.NewHandler(function.Handle)
	return f
}

// requireNothingSecret 確認 log 沒有 token、識別碼、雲端資源的名稱，以及 others 列出的值
func (f *fixture) requireNothingSecret(t *testing.T, others ...string) {
	t.Helper()
	for _, value := range append(others, "example-identity-token", "example-access-token",
		providertest.RuleID, providertest.OrganizationID, awstest.ResourceName, "not authorized", "Authentication failed") {
		if strings.Contains(f.log.String(), value) {
			t.Errorf("log 含有 %q：%s", value, f.log.String())
		}
	}
}

// refresh 以假的上游回應執行一次匯率更新，寫入假的資料表
func (f *fixture) refresh(t *testing.T) {
	t.Helper()
	upstream := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if strings.HasSuffix(r.URL.Path, "/codes") {
			_, _ = io.WriteString(w, `{"result":"success","supported_codes":[["USD","United States Dollar"],
				["AED","UAE Dirham"],["TWD","New Taiwan Dollar"],["JPY","Japanese Yen"]]}`)
			return
		}
		_, _ = io.WriteString(w, `{"result":"success","time_last_update_unix":1766534401,"time_next_update_unix":1766620801,
			"base_code":"TWD","conversion_rates":{"TWD":1,"USD":0.03174,"JPY":4.7123,"KRW":44.0500,"BTC":1.2e-5,"XXX":0}}`)
	}))
	defer upstream.Close()
	refresher := rates.Refresher{
		Provider: rates.NewProvider(upstream.URL),
		Store:    rates.NewDynamoStore(dynamodb.NewFromConfig(f.aws.Config()), table),
		Keys:     fixedKey{},
		Logger:   lambdaenv.NewLogger(io.Discard),
		Now:      func() time.Time { return time.Unix(refreshedAt, 0) },
	}
	if report := refresher.Run(context.Background(), false); report.Failed() {
		t.Fatalf("更新失敗：%+v", report)
	}
}

type fixedKey struct{}

func (fixedKey) Key(context.Context) (string, string, error) {
	return "example", "version-1", nil
}

// sendAuthorized 放入有效的 App Check token 後送出
func (f *fixture) sendAuthorized(t *testing.T, request events.APIGatewayV2HTTPRequest) events.APIGatewayV2HTTPResponse {
	t.Helper()
	if request.Headers == nil {
		request.Headers = map[string]string{}
	}
	request.Headers["x-firebase-appcheck"] = appchecktest.Token(t, f.key, nil)
	return f.send(t, request)
}

// send 送出一個 App 的請求，不加上 App Check token
func (f *fixture) send(t *testing.T, request events.APIGatewayV2HTTPRequest) events.APIGatewayV2HTTPResponse {
	t.Helper()
	event, err := json.Marshal(request)
	if err != nil {
		t.Fatal(err)
	}
	var response events.APIGatewayV2HTTPResponse
	if err := json.Unmarshal(f.invoke(t, event), &response); err != nil {
		t.Fatal(err)
	}
	return response
}

// invoke 以 Lambda 收到的原始內容呼叫一次函式
func (f *fixture) invoke(t *testing.T, event []byte) []byte {
	t.Helper()
	response, err := f.function.Invoke(context.Background(), event)
	if err != nil {
		t.Fatal(err)
	}
	return response
}

func requireStatus(t *testing.T, response events.APIGatewayV2HTTPResponse, status int, content string) {
	t.Helper()
	if response.StatusCode != status || !strings.Contains(response.Body, content) {
		t.Fatalf("得到 %d %s，應為 %d %s", response.StatusCode, response.Body, status, content)
	}
}

var ratesRequest = events.APIGatewayV2HTTPRequest{
	RouteKey: "GET /v1/exchange-rates/{base}", PathParameters: map[string]string{"base": "TWD"},
}

// 從假的上游回應，經過更新與資料表的格式，到處理函式的輸出
//
// spectra-scenario: backend-api-access / A client sends or reads a body / field names per body
// spectra-scenario: backend-exchange-rates / Reading the rates for TWD
// spectra-scenario: backend-exchange-rates / Reading the currency list
// spectra-scenario: backend-exchange-rates / Many users open the exchange rate screen
func TestStoredDataReachesAppInContractFormat(t *testing.T) {
	f := newFixture(t)
	f.refresh(t)
	for range 3 {
		response := f.sendAuthorized(t, ratesRequest)
		requireStatus(t, response, 200, "")
		contracttest.RequireSample(t, "exchange-rates.json", response.Body)
	}
	response := f.sendAuthorized(t, events.APIGatewayV2HTTPRequest{RouteKey: "GET /v1/currencies"})
	requireStatus(t, response, 200, "")
	contracttest.RequireSample(t, "currencies.json", response.Body)

	// 更新用的假上游已經關閉，App 的請求只讀資料表
	if puts := len(f.aws.Calls("PutItem")); puts != 2 {
		t.Fatalf("App 的請求寫入了資料表：%d", puts)
	}
}

func TestMenuReachesAppInContractFormat(t *testing.T) {
	response := newFixture(t).sendAuthorized(t, events.APIGatewayV2HTTPRequest{RouteKey: "GET /v1/ai-models"})
	requireStatus(t, response, 200, "")
	contracttest.RequireSample(t, "ai-models.json", response.Body)
}

// spectra-scenario: backend-exchange-rates / Nothing has been stored yet
// spectra-scenario: backend-exchange-rates / No list has been stored yet
func TestMissingDataIsReportedInsteadOfSubstituted(t *testing.T) {
	f := newFixture(t)
	requireStatus(t, f.sendAuthorized(t, ratesRequest), 503, "rates_unavailable")
	requireStatus(t, f.sendAuthorized(t, events.APIGatewayV2HTTPRequest{RouteKey: "GET /v1/currencies"}), 503, "rates_unavailable")
}

// spectra-scenario: backend-exchange-rates / The provider has been failing for two days
func TestExpiredRatesAreReturnedWithTheirOriginalTime(t *testing.T) {
	f := newFixture(t)
	store := rates.NewDynamoStore(dynamodb.NewFromConfig(f.aws.Config()), table)
	twoDaysAgo := time.Now().Add(-48 * time.Hour).Unix()
	if err := store.SaveRates(context.Background(), rates.Rates{
		Base: "TWD", UpdatedAt: twoDaysAgo, NextUpdateAt: twoDaysAgo + 86400, Source: "ExchangeRate-API",
		Rates: map[string]string{"JPY": "4.7123"},
	}); err != nil {
		t.Fatal(err)
	}
	response := f.sendAuthorized(t, ratesRequest)
	var body struct{ UpdatedAt int64 }
	if err := json.Unmarshal([]byte(response.Body), &body); err != nil || response.StatusCode != 200 || body.UpdatedAt != twoDaysAgo {
		t.Fatalf("得到 %d %s", response.StatusCode, response.Body)
	}
}

// 以 API Gateway 的事件樣本走完全程：小寫標頭、Base64 編碼的內容
//
// spectra-scenario: backend-ai-service / An app instance obtains the credential
// spectra-scenario: backend-api-access / Inspecting the log of a credential request
func TestCredentialEventReturnsATokenOnlyTheAppCanOpen(t *testing.T) {
	f := newFixture(t)
	data, err := os.ReadFile("testdata/credential-event.json")
	if err != nil {
		t.Fatal(err)
	}
	var event events.APIGatewayV2HTTPRequest
	if err := json.Unmarshal(data, &event); err != nil {
		t.Fatal(err)
	}
	key, err := hpke.DHKEM(ecdh.X25519()).GenerateKey()
	if err != nil {
		t.Fatal(err)
	}
	publicKey := base64.StdEncoding.EncodeToString(key.PublicKey().Bytes())
	event.Body = base64.StdEncoding.EncodeToString([]byte(`{"provider":"anthropic","publicKey":"` + publicKey + `"}`))

	response := f.sendAuthorized(t, event)
	requireStatus(t, response, 200, `"credentialType":"access_token"`)
	if token := openToken(t, key, response); token != providertest.AccessToken(1) {
		t.Fatalf("解開的是 %q", token)
	}
	if strings.Contains(response.Body, providertest.AccessToken(1)) {
		t.Fatal("回應含有沒有加密的 token")
	}
	if lines := strings.Count(f.log.String(), "\n"); lines != 1 {
		t.Errorf("應該只有一筆 log：%s", f.log.String())
	}
	f.requireNothingSecret(t, publicKey, event.Headers["x-firebase-appcheck"], "203.0.113.7")
}

// openToken 以 App 的私鑰解開回應內的 token
func openToken(t *testing.T, key hpke.PrivateKey, response events.APIGatewayV2HTTPResponse) string {
	t.Helper()
	var body struct{ SealedKey []byte }
	if err := json.Unmarshal([]byte(response.Body), &body); err != nil {
		t.Fatal(err)
	}
	token, err := hpke.Open(key, hpke.HKDFSHA256(), hpke.AES256GCM(), []byte("buyledger/v1/ai-credentials/anthropic"), body.SealedKey)
	if err != nil {
		t.Fatal(err)
	}
	return string(token)
}

// requestToken 取得一次憑證，回傳 token、剩餘秒數與狀態碼
func (f *fixture) requestToken(t *testing.T) (string, int, int) {
	t.Helper()
	key, err := hpke.DHKEM(ecdh.X25519()).GenerateKey()
	if err != nil {
		t.Fatal(err)
	}
	publicKey := base64.StdEncoding.EncodeToString(key.PublicKey().Bytes())
	response := f.sendAuthorized(t, events.APIGatewayV2HTTPRequest{
		RouteKey: "POST /v1/ai-credentials", Body: `{"provider":"anthropic","publicKey":"` + publicKey + `"}`,
	})
	if response.StatusCode != 200 {
		requireStatus(t, response, 503, "credential_unavailable")
		return "", 0, response.StatusCode
	}
	var body struct{ ExpiresAfter int }
	if err := json.Unmarshal([]byte(response.Body), &body); err != nil {
		t.Fatal(err)
	}
	return openToken(t, key, response), body.ExpiresAfter, response.StatusCode
}

// spectra-scenario: backend-ai-service / Reading a new token
// spectra-scenario: backend-ai-service / Half of the lifetime has passed
// spectra-scenario: backend-ai-service / The AI provider is unavailable after the first exchange
// spectra-scenario: backend-ai-service / A token is close to its end
// spectra-scenario: backend-ai-service / The attempt uses up the remaining lifetime / remaining lifetime of the token in memory
func TestRemainingLifetimeDecidesWhichTokenIsIssued(t *testing.T) {
	first, second := providertest.AccessToken(1), providertest.AccessToken(2)
	for _, test := range []struct {
		remaining, takes int
		fails            bool
		token            string
		expiresAfter     int
	}{
		{3540, 0, false, first, 3540},
		{1800, 1, true, first, 1800},
		{1799, 1, false, second, 3599},
		{1799, 1, true, first, 1798},
		{1000, 5, true, first, 995},
		{301, 1, true, first, 300},
		{300, 1, true, "", 0},
		{299, 0, true, "", 0},
		{303, 5, true, "", 0},
	} {
		f := newFixture(t)
		if token, expiresAfter, _ := f.requestToken(t); token != first || expiresAfter != 3600 {
			t.Fatalf("第一次得到 %q，剩 %d 秒", token, expiresAfter)
		}
		f.clock.advance(time.Duration(3600-test.remaining) * time.Second)
		f.provider.BeforeAnswer(func() { f.clock.advance(time.Duration(test.takes) * time.Second) })
		if test.fails {
			f.provider.AnswerExchange(providertest.Response{Status: 503})
		}
		token, expiresAfter, status := f.requestToken(t)
		if token != test.token || expiresAfter != test.expiresAfter || (status == 200) != (test.token != "") {
			t.Errorf("剩 %d 秒，換發花 %d 秒：得到 %d %q，剩 %d 秒，應為 %q，剩 %d 秒",
				test.remaining, test.takes, status, token, expiresAfter, test.token, test.expiresAfter)
		}
	}
}

// 被拒絕的請求不讀取任何資料，也不換取憑證
//
// spectra-scenario: backend-api-access / A request without a usable token
// spectra-scenario: backend-ai-service / An unusable public key / request validation
func TestRejectedRequestsReadNothing(t *testing.T) {
	f := newFixture(t)
	credential := func(provider, publicKey string) events.APIGatewayV2HTTPRequest {
		return events.APIGatewayV2HTTPRequest{
			RouteKey: "POST /v1/ai-credentials",
			Body:     `{"provider":"` + provider + `","publicKey":"` + publicKey + `"}`,
		}
	}
	zeros := base64.StdEncoding.EncodeToString(make([]byte, 32))
	requireStatus(t, f.sendAuthorized(t, credential("anthropic", zeros)), 400, "invalid_request")
	var request struct{ PublicKey string }
	if err := json.Unmarshal(contracttest.Load(t, "ai-credentials-request.json"), &request); err != nil {
		t.Fatal(err)
	}
	requireStatus(t, f.sendAuthorized(t, credential("openai", request.PublicKey)), 400, "unsupported_provider")

	for _, route := range []string{ratesRequest.RouteKey, "GET /v1/currencies", "GET /v1/ai-models", "POST /v1/ai-credentials"} {
		requireStatus(t, f.send(t, events.APIGatewayV2HTTPRequest{
			RouteKey: route, Headers: map[string]string{"x-firebase-appcheck": "random text"},
		}), 401, "app_check_invalid")
	}
	if calls := f.aws.Calls(""); len(calls) != 0 {
		t.Fatalf("被拒絕的請求呼叫了 AWS：%v", calls)
	}
	if exchanges := f.provider.Exchanges(); exchanges != 0 {
		t.Fatalf("被拒絕的請求換取了 %d 次 token", exchanges)
	}
}

// 兩邊的錯誤文字都帶有不可以公開的名稱
//
// spectra-scenario: backend-api-access / The AI provider refuses the exchange
// spectra-scenario: backend-api-access / The cloud provider refuses the identity token
func TestRefusedExchangeIsReportedWithoutItsReason(t *testing.T) {
	for category, refuse := range map[string]func(*fixture){
		"exchange-rejected": func(f *fixture) {
			f.provider.AnswerExchange(providertest.Response{Status: 401, Body: providertest.ErrorBody})
		},
		"access-denied": func(f *fixture) { f.aws.FailIdentityToken(403, "AccessDenied") },
	} {
		t.Run(category, func(t *testing.T) {
			f := newFixture(t)
			refuse(f)
			response := f.sendAuthorized(t, events.APIGatewayV2HTTPRequest{
				RouteKey: "POST /v1/ai-credentials", Body: string(contracttest.Load(t, "ai-credentials-request.json")),
			})
			// 錯誤代碼與固定的句子，沒有其他內容
			requireStatus(t, response, 503, `{"error":{"code":"credential_unavailable","message":"The credential is not available right now."}}`)
			if !strings.Contains(f.log.String(), `"category":"`+category+`"`) {
				t.Fatalf("log 沒有分類：%s", f.log.String())
			}
			f.requireNothingSecret(t)
		})
	}
}

func TestStartupRejectsIncompleteConfiguration(t *testing.T) {
	for name := range environment() {
		values := environment()
		delete(values, name)
		_, err := newFunction(awstest.New(t).Config(), accesstoken.DefaultEndpoint, testMenu, func(name string) string { return values[name] },
			lambdaenv.NewLogger(io.Discard), time.Now)
		if err == nil || !strings.Contains(err.Error(), name) {
			t.Errorf("缺少 %s 時得到 %v", name, err)
		}
	}

	// 清單多了逗號時，空的項目不可以被當成允許的 App
	values := environment()
	values["FIREBASE_APP_IDS"] += ","
	if _, err := newFunction(awstest.New(t).Config(), accesstoken.DefaultEndpoint, testMenu, func(name string) string { return values[name] },
		lambdaenv.NewLogger(io.Discard), time.Now); err == nil || !strings.Contains(err.Error(), "FIREBASE_APP_IDS") {
		t.Errorf("App ID 清單有空的項目時得到 %v", err)
	}

	// 選單多了供應商而沒有設定它的憑證，要在啟動時發現，不是等到 App 請求時
	menu := aimodels.Menu{Providers: append([]aimodels.Provider{{ID: "example"}}, testMenu.Providers...)}
	values = environment()
	if _, err := newFunction(awstest.New(t).Config(), accesstoken.DefaultEndpoint, menu, func(name string) string { return values[name] },
		lambdaenv.NewLogger(io.Discard), time.Now); err == nil || !strings.Contains(err.Error(), "example") {
		t.Errorf("供應商沒有憑證的設定時得到 %v", err)
	}
}

// 只讀取自己需要的環境變數，匯率供應商的 Key 不在其中
func TestOnlyOwnSettingsAreRead(t *testing.T) {
	values := environment()
	read := map[string]string{}
	if _, err := newFunction(awstest.New(t).Config(), accesstoken.DefaultEndpoint, testMenu, func(name string) string { read[name] = values[name]; return values[name] },
		lambdaenv.NewLogger(io.Discard), time.Now); err != nil {
		t.Fatal(err)
	}
	if !maps.Equal(read, values) {
		t.Fatalf("讀取了 %v", slices.Sorted(maps.Keys(read)))
	}
}

// 接受外部請求的程式不可以認得匯率供應商的 Key
func TestSourceDoesNotReferToExchangeRateKey(t *testing.T) {
	files, err := filepath.Glob("*.go")
	if err != nil || len(files) == 0 {
		t.Fatal("找不到原始碼")
	}
	for _, file := range files {
		if strings.HasSuffix(file, "_test.go") {
			continue
		}
		data, err := os.ReadFile(file)
		if err != nil {
			t.Fatal(err)
		}
		if strings.Contains(string(data), "EXCHANGE_RATE") {
			t.Errorf("%s 提到匯率供應商的 Key", file)
		}
	}
}
