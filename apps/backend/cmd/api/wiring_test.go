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
	"testing"
	"time"

	"github.com/aws/aws-lambda-go/events"
	"github.com/aws/aws-sdk-go-v2/service/dynamodb"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/aimodels"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/appchecktest"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/awstest"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/contracttest"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/httpapi"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/lambdaenv"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/rates"
)

const (
	table       = "example-table"
	secretID    = "buyledger/backend/example/anthropic"
	providerKey = "example-anthropic-key-not-real"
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
		"RATES_TABLE":         table,
		"ANTHROPIC_SECRET_ID": secretID,
		"FIREBASE_PROJECT_ID": appchecktest.ProjectID,
		"FIREBASE_APP_IDS":    "1:1234567890:android:fedcba9876543210," + appchecktest.AppID,
	}
}

type fixture struct {
	aws     *awstest.Server
	key     appchecktest.Key
	log     bytes.Buffer
	handler *httpapi.Handler
}

func newFixture(t *testing.T) *fixture {
	t.Helper()
	f := &fixture{aws: awstest.New(t), key: appchecktest.NewKey(t, "first")}
	appchecktest.New(t, f.key)
	f.aws.SetSecret(secretID, awstest.Secret{Value: providerKey, VersionID: "version-1"})
	values := environment()
	handler, err := newHandler(f.aws.Config(), testMenu, func(name string) string { return values[name] },
		lambdaenv.NewLogger(&f.log), time.Now)
	if err != nil {
		t.Fatal(err)
	}
	f.handler = handler
	return f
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

func (fixedKey) Key(context.Context, bool) (string, string, error) {
	return "example", "version-1", nil
}

func (f *fixture) call(t *testing.T, request events.APIGatewayV2HTTPRequest) events.APIGatewayV2HTTPResponse {
	t.Helper()
	if request.Headers == nil {
		request.Headers = map[string]string{}
	}
	request.Headers["x-firebase-appcheck"] = appchecktest.Token(t, f.key, nil)
	response, err := f.handler.Handle(context.Background(), request)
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
		response := f.call(t, ratesRequest)
		requireStatus(t, response, 200, "")
		contracttest.RequireSample(t, "exchange-rates.json", response.Body)
	}
	response := f.call(t, events.APIGatewayV2HTTPRequest{RouteKey: "GET /v1/currencies"})
	requireStatus(t, response, 200, "")
	contracttest.RequireSample(t, "currencies.json", response.Body)

	// 更新用的假上游已經關閉，App 的請求只讀資料表
	if puts := len(f.aws.Calls("PutItem")); puts != 2 {
		t.Fatalf("App 的請求寫入了資料表：%d", puts)
	}
}

func TestMenuReachesAppInContractFormat(t *testing.T) {
	response := newFixture(t).call(t, events.APIGatewayV2HTTPRequest{RouteKey: "GET /v1/ai-models"})
	requireStatus(t, response, 200, "")
	contracttest.RequireSample(t, "ai-models.json", response.Body)
}

// spectra-scenario: backend-exchange-rates / Nothing has been stored yet
// spectra-scenario: backend-exchange-rates / No list has been stored yet
func TestMissingDataIsReportedInsteadOfSubstituted(t *testing.T) {
	f := newFixture(t)
	requireStatus(t, f.call(t, ratesRequest), 503, "rates_unavailable")
	requireStatus(t, f.call(t, events.APIGatewayV2HTTPRequest{RouteKey: "GET /v1/currencies"}), 503, "rates_unavailable")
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
	response := f.call(t, ratesRequest)
	var body struct{ UpdatedAt int64 }
	if err := json.Unmarshal([]byte(response.Body), &body); err != nil || response.StatusCode != 200 || body.UpdatedAt != twoDaysAgo {
		t.Fatalf("得到 %d %s", response.StatusCode, response.Body)
	}
}

// 以 API Gateway 的事件樣本走完全程：小寫標頭、Base64 編碼的內容
//
// spectra-scenario: backend-ai-service / An app instance obtains the key
func TestCredentialEventReturnsKeyOnlyTheAppCanOpen(t *testing.T) {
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

	response := f.call(t, event)
	requireStatus(t, response, 200, `"refreshAfter":86400`)
	var body struct{ SealedKey []byte }
	if err := json.Unmarshal([]byte(response.Body), &body); err != nil {
		t.Fatal(err)
	}
	plaintext, err := hpke.Open(key, hpke.HKDFSHA256(), hpke.AES256GCM(), []byte("buyledger/v1/ai-credentials/anthropic"), body.SealedKey)
	if err != nil || string(plaintext) != providerKey {
		t.Fatalf("解開的內容不對：%v", err)
	}
	for _, value := range []string{providerKey, publicKey, event.Headers["x-firebase-appcheck"], "203.0.113.7"} {
		if strings.Contains(f.log.String(), value) || strings.Contains(response.Body, providerKey) {
			t.Fatal("log 或回應含有不該出現的值")
		}
	}
}

// 被拒絕的請求不讀取任何資料或 Key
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
	requireStatus(t, f.call(t, credential("anthropic", zeros)), 400, "invalid_request")
	var request struct{ PublicKey string }
	if err := json.Unmarshal(contracttest.Load(t, "ai-credentials-request.json"), &request); err != nil {
		t.Fatal(err)
	}
	requireStatus(t, f.call(t, credential("openai", request.PublicKey)), 400, "unsupported_provider")

	for _, route := range []string{ratesRequest.RouteKey, "GET /v1/currencies", "GET /v1/ai-models", "POST /v1/ai-credentials"} {
		response, err := f.handler.Handle(context.Background(), events.APIGatewayV2HTTPRequest{
			RouteKey: route, Headers: map[string]string{"x-firebase-appcheck": "random text"},
		})
		if err != nil {
			t.Fatal(err)
		}
		requireStatus(t, response, 401, "app_check_invalid")
	}
	if calls := f.aws.Calls(""); len(calls) != 0 {
		t.Fatalf("被拒絕的請求呼叫了 AWS：%v", calls)
	}
}

// spectra-scenario: backend-api-access / The secret store denies access
func TestDeniedSecretIsReportedWithoutItsName(t *testing.T) {
	f := newFixture(t)
	f.aws.Fail("AccessDeniedException")
	response := f.call(t, events.APIGatewayV2HTTPRequest{
		RouteKey: "POST /v1/ai-credentials", Body: string(contracttest.Load(t, "ai-credentials-request.json")),
	})
	requireStatus(t, response, 503, "credential_unavailable")
	for _, text := range []string{awstest.ResourceName, secretID, "not authorized"} {
		if strings.Contains(response.Body, text) || strings.Contains(f.log.String(), text) {
			t.Fatalf("回應或 log 含有 %q", text)
		}
	}
	if !strings.Contains(f.log.String(), `"category":"access-denied"`) {
		t.Fatalf("log 沒有分類：%s", f.log.String())
	}
}

func TestStartupRejectsIncompleteConfiguration(t *testing.T) {
	for _, name := range []string{"RATES_TABLE", "ANTHROPIC_SECRET_ID", "FIREBASE_PROJECT_ID", "FIREBASE_APP_IDS"} {
		values := environment()
		delete(values, name)
		_, err := newHandler(awstest.New(t).Config(), testMenu, func(name string) string { return values[name] },
			lambdaenv.NewLogger(io.Discard), time.Now)
		if err == nil || !strings.Contains(err.Error(), name) {
			t.Errorf("缺少 %s 時得到 %v", name, err)
		}
	}

	// 清單多了逗號時，空的項目不可以被當成允許的 App
	values := environment()
	values["FIREBASE_APP_IDS"] += ","
	if _, err := newHandler(awstest.New(t).Config(), testMenu, func(name string) string { return values[name] },
		lambdaenv.NewLogger(io.Discard), time.Now); err == nil || !strings.Contains(err.Error(), "FIREBASE_APP_IDS") {
		t.Errorf("App ID 清單有空的項目時得到 %v", err)
	}

	// 選單多了供應商而沒有設定它的 Key，要在啟動時發現，不是等到 App 請求時
	menu := aimodels.Menu{Providers: append([]aimodels.Provider{{ID: "example"}}, testMenu.Providers...)}
	values = environment()
	if _, err := newHandler(awstest.New(t).Config(), menu, func(name string) string { return values[name] },
		lambdaenv.NewLogger(io.Discard), time.Now); err == nil || !strings.Contains(err.Error(), "example") {
		t.Errorf("供應商沒有 Key 的設定時得到 %v", err)
	}
}

// 只讀取自己需要的環境變數，另一把 Key 的位置不在其中
func TestOnlyOwnSettingsAreRead(t *testing.T) {
	values := environment()
	read := map[string]string{}
	if _, err := newHandler(awstest.New(t).Config(), testMenu, func(name string) string { read[name] = values[name]; return values[name] },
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
