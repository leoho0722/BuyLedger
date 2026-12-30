package main

import (
	"bytes"
	"cmp"
	"context"
	"crypto/ecdh"
	"crypto/hpke"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"slices"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/failure"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/providerprobe"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/providertest"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/templatetest"
)

const (
	accessToken   = "example-access-token"
	debugToken    = "example-debug-token"
	appCheckToken = "example-app-check-token"
	// limitedUseTokenPrefix 是只用一次的 App Check token 的開頭，後面接第幾次換取
	limitedUseTokenPrefix = "example-limited-token-"
	firebaseKey           = "example-firebase-key"
	projectID             = "example-project"
	appID                 = "1:1234567890:web:fedcba9876543210"
)

// backend 是假的後端與假的 App Check 端點
type backend struct {
	mu             sync.Mutex
	slept          time.Duration
	openRoute      string // 不檢查 token 的路由
	brokenRoute    string // 帶 token 也失敗的路由
	brokenCode     string // 失敗的代碼，空字串代表 rates_unavailable
	emptyRoute     string // 回應沒有內容的路由
	exchangeFails  bool
	otherInfo      bool
	credentialType string // 空字串代表 access_token
	credentials    []string
	exchanges      int
	exchangePath   string
	exchangeQuery  string
}

func (b *backend) sleep(duration time.Duration) {
	b.mu.Lock()
	defer b.mu.Unlock()
	b.slept += duration
}

func (b *backend) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	b.mu.Lock()
	defer b.mu.Unlock()
	route := r.Method + " " + r.URL.Path
	token := r.Header.Get("X-Firebase-AppCheck")
	// 憑證的請求要用只能用一次的 token，和 App 相同
	accepted := token == appCheckToken
	if route == "POST /v1/ai-credentials" {
		accepted = strings.HasPrefix(token, limitedUseTokenPrefix) && !slices.Contains(b.credentials, token)
	}
	if !accepted && b.openRoute != route {
		w.WriteHeader(http.StatusUnauthorized)
		_, _ = io.WriteString(w, `{"error":{"code":"app_check_required","message":"example"}}`)
		return
	}
	if b.brokenRoute == route {
		w.WriteHeader(http.StatusServiceUnavailable)
		_, _ = io.WriteString(w, `{"error":{"code":"`+cmp.Or(b.brokenCode, "rates_unavailable")+`","message":"example"}}`)
		return
	}
	if b.emptyRoute == route {
		_, _ = io.WriteString(w, `{}`)
		return
	}
	switch route {
	case "GET /v1/exchange-rates/TWD":
		_, _ = io.WriteString(w, `{"base":"TWD","updatedAt":1766534401,"nextUpdateAt":1766620801,"rates":{"JPY":"4.7123"}}`)
	case "GET /v1/currencies":
		_, _ = io.WriteString(w, `{"updatedAt":1766534401,"codes":["JPY","TWD"]}`)
	case "GET /v1/ai-models":
		_, _ = io.WriteString(w, `{"providers":[{"id":"anthropic","defaultModel":"example","models":[{"id":"example","name":"Example"}]}]}`)
	case "POST /v1/ai-credentials":
		b.credentials = append(b.credentials, token)
		var request struct {
			Provider  string `json:"provider"`
			PublicKey []byte `json:"publicKey"`
		}
		_ = json.NewDecoder(r.Body).Decode(&request)
		info := "buyledger/v1/ai-credentials/" + request.Provider
		if b.otherInfo {
			info = "other"
		}
		point, err := ecdh.X25519().NewPublicKey(request.PublicKey)
		if err != nil {
			w.WriteHeader(http.StatusBadRequest)
			return
		}
		recipient, _ := hpke.NewDHKEMPublicKey(point)
		sealed, _ := hpke.Seal(recipient, hpke.HKDFSHA256(), hpke.AES256GCM(), []byte(info), []byte(accessToken))
		_ = json.NewEncoder(w).Encode(map[string]any{
			"provider": request.Provider, "credentialType": cmp.Or(b.credentialType, "access_token"),
			"sealedKey": base64.StdEncoding.EncodeToString(sealed), "expiresAfter": 3600,
		})
	default:
		http.NotFound(w, r)
	}
}

func (b *backend) exchange(w http.ResponseWriter, r *http.Request) {
	b.mu.Lock()
	defer b.mu.Unlock()
	b.exchangePath, b.exchangeQuery = r.URL.Path, r.URL.RawQuery
	var request struct {
		DebugToken string
		LimitedUse bool
	}
	_ = json.NewDecoder(r.Body).Decode(&request)
	if b.exchangeFails || request.DebugToken != debugToken || r.Header.Get("X-Goog-Api-Key") != firebaseKey {
		w.WriteHeader(http.StatusForbidden)
		_, _ = io.WriteString(w, `{"error":{"message":"`+debugToken+`"}}`)
		return
	}
	token := appCheckToken
	if request.LimitedUse {
		b.exchanges++
		token = fmt.Sprint(limitedUseTokenPrefix, b.exchanges)
	}
	_, _ = io.WriteString(w, `{"token":"`+token+`","ttl":"3600s"}`)
}

// newSmoke 回傳的內容是輸出與 job 的摘要，供應商預設接受 token
func newSmoke(t *testing.T, b *backend) (*smoke, *bytes.Buffer, *providertest.Server) {
	t.Helper()
	provider := providertest.New(t)
	provider.AnswerModels(http.StatusOK)
	api := httptest.NewServer(b)
	exchange := httptest.NewServer(http.HandlerFunc(b.exchange))
	t.Cleanup(api.Close)
	t.Cleanup(exchange.Close)
	var output bytes.Buffer
	return &smoke{
		options: options{
			baseURL: api.URL, authenticated: true, projectID: projectID, appID: appID, debugToken: debugToken,
			firebaseAPIKey: firebaseKey, credentialRequests: 1,
		},
		exchangeEndpoint: exchange.URL,
		confirm:          providerprobe.New(provider.URL).Confirm,
		output:           &output,
		summary:          &output,
		sleep:            b.sleep,
	}, &output, provider
}

// requireNoSecrets 確認輸出與錯誤都沒有 token、Key 與識別碼
func requireNoSecrets(t *testing.T, s *smoke, output string, err error) {
	t.Helper()
	text := output
	if err != nil {
		text += err.Error()
	}
	for _, secret := range []string{accessToken, debugToken, appCheckToken, limitedUseTokenPrefix, firebaseKey, projectID, appID, s.baseURL, s.exchangeEndpoint} {
		if strings.Contains(text, secret) {
			t.Fatalf("輸出含有不該出現的值：%s", text)
		}
	}
}

// spectra-scenario: backend-deployment / The test environment is deployed
func TestDeployedBackendPasses(t *testing.T) {
	b := &backend{}
	s, output, provider := newSmoke(t, b)
	if err := s.run(context.Background()); err != nil {
		t.Fatal(err)
	}
	for _, step := range []string{
		"通過：沒有 token", "通過：換取 App Check token", "通過：匯率", "通過：幣別清單", "通過：模型選單", "通過：AI 摘要的憑證", "- 冒煙測試 (有 token)：通過\n",
	} {
		if !strings.Contains(output.String(), step) {
			t.Errorf("輸出沒有 %q：%s", step, output)
		}
	}
	if b.exchangePath != "/v1/projects/"+projectID+"/apps/"+appID+":exchangeDebugToken" || b.exchangeQuery != "" {
		t.Errorf("換 token 的網址不對：%s?%s", b.exchangePath, b.exchangeQuery)
	}
	if requests := provider.Requests("/v1/models"); len(requests) != 1 || requests[0].Header.Get("Authorization") != "Bearer "+accessToken {
		t.Errorf("沒有以解開的 token 詢問供應商：%v", requests)
	}
	requireNoSecrets(t, s, output.String(), nil)
}

// 正式環境沒有可以自動取得的 token，只檢查沒有 token 時會被拒絕
func TestProductionChecksOnlyRejection(t *testing.T) {
	b := &backend{exchangeFails: true}
	s, output, provider := newSmoke(t, b)
	s.options = options{baseURL: s.baseURL}
	if err := s.run(context.Background()); err != nil {
		t.Fatal(err)
	}
	if len(b.credentials) != 0 || b.exchangePath != "" || len(provider.Requests("/v1/models")) != 0 {
		t.Fatal("正式環境的檢查不應該換 token 或取得憑證")
	}
	if !strings.HasSuffix(output.String(), "- 冒煙測試 (沒有 token)：通過\n") {
		t.Errorf("摘要是 %q", output)
	}

	b.openRoute = "GET /v1/currencies"
	err := s.run(context.Background())
	if err == nil {
		t.Fatal("沒有拒絕請求時應該失敗")
	}
	requireFailureInSummary(t, output, "沒有 token", err)
}

// 供應商停擺時不擋下不相關的修正，但要寫明還沒有驗證；設定錯誤則一定要失敗
//
// spectra-scenario: backend-deployment / The AI provider is down during a deployment
func TestCredentialIsConfirmedWithTheProvider(t *testing.T) {
	const credentials = "POST /v1/ai-credentials"
	cases := map[string]struct {
		backend     *backend
		models      int
		unavailable bool // 前一個步驟的檢查結果是暫時不能用
		confirmed   bool
		failure     string
	}{
		"供應商接受": {&backend{}, 200, false, true, ""},
		"前一個檢查沒有結果，這次接受": {&backend{}, 200, true, true, ""},
		"供應商拒絕": {&backend{}, 401, false, false, "credential-rejected"},
		"前一個檢查沒有結果，這次拒絕":  {&backend{}, 403, true, false, "credential-rejected"},
		"供應商暫時不能用":        {&backend{}, 529, false, false, ""},
		"沒有憑證":            {&backend{brokenRoute: credentials, brokenCode: "credential_unavailable"}, 200, false, false, "503"},
		"前一個檢查沒有結果，也沒有憑證": {&backend{brokenRoute: credentials, brokenCode: "credential_unavailable"}, 200, true, false, ""},
		"前一個檢查沒有結果，其他的錯誤": {&backend{brokenRoute: credentials, brokenCode: "verification_unavailable"}, 200, true, false, "503"},
		"憑證的種類不對":         {&backend{credentialType: "api_key"}, 200, false, false, "credentialType"},
	}
	for name, test := range cases {
		t.Run(name, func(t *testing.T) {
			s, output, provider := newSmoke(t, test.backend)
			provider.AnswerModels(test.models)
			s.checkUnavailable = test.unavailable
			err := s.run(context.Background())
			if test.failure != "" {
				if err == nil || !strings.Contains(err.Error(), "AI 摘要的憑證") || !strings.Contains(err.Error(), test.failure) {
					t.Fatalf("得到 %v，應該指出 %q", err, test.failure)
				}
				requireFailureInSummary(t, output, "有 token", err)
			} else if err != nil {
				t.Fatal(err)
			}
			if unconfirmed := strings.Contains(output.String(), "還沒有驗證"); unconfirmed != (!test.confirmed && test.failure == "") {
				t.Errorf("輸出是 %s", output)
			}
			for _, line := range []string{"通過：AI 摘要的憑證", "- 冒煙測試 (有 token)：通過\n"} {
				if strings.Contains(output.String(), line) != test.confirmed {
					t.Errorf("輸出是 %s", output)
				}
			}
			requireNoSecrets(t, s, output.String(), err)
		})
	}
}

func TestUnansweredConfirmationIsNotAFailure(t *testing.T) {
	// 直接寫出名稱：用程式的清單當預期值時，清單少了一種也看不出來
	for _, category := range []string{"provider-unavailable", "timeout", "unreachable"} {
		s, output, _ := newSmoke(t, &backend{})
		s.confirm = func(context.Context, string) error { return failure.New(category, nil) }
		if err := s.run(context.Background()); err != nil {
			t.Errorf("%s：%v", category, err)
		}
		if !strings.Contains(output.String(), "還沒有驗證** ("+category+")") {
			t.Errorf("摘要沒有寫明 %s：%s", category, output)
		}
	}
}

// requireFailureInSummary 確認摘要的最後一行寫出失敗與原因，它和前一項檢查的結果分開判斷
func requireFailureInSummary(t *testing.T, output *bytes.Buffer, kind string, err error) {
	t.Helper()
	if want := "- **冒煙測試 (" + kind + ")：失敗**，" + err.Error() + "\n"; !strings.HasSuffix(output.String(), want) {
		t.Fatalf("摘要沒有 %q：%s", want, output)
	}
}

// spectra-scenario: backend-deployment / A route no longer checks the token
func TestFailuresNameTheStep(t *testing.T) {
	cases := map[string]struct {
		backend *backend
		step    string
	}{
		"匯率沒有檢查 token": {&backend{openRoute: "GET /v1/exchange-rates/TWD"}, "GET /v1/exchange-rates/TWD"},
		"憑證沒有檢查 token": {&backend{openRoute: "POST /v1/ai-credentials"}, "POST /v1/ai-credentials"},
		"換 token 失敗":   {&backend{exchangeFails: true}, "換取 App Check token"},
		"匯率失敗":         {&backend{brokenRoute: "GET /v1/exchange-rates/TWD"}, "匯率"},
		"沒有匯率":         {&backend{emptyRoute: "GET /v1/exchange-rates/TWD"}, "匯率"},
		"沒有幣別":         {&backend{emptyRoute: "GET /v1/currencies"}, "幣別清單"},
		"沒有模型":         {&backend{emptyRoute: "GET /v1/ai-models"}, "模型選單"},
		"憑證失敗":         {&backend{brokenRoute: "POST /v1/ai-credentials"}, "AI 摘要的憑證"},
		"解不開憑證":        {&backend{otherInfo: true}, "AI 摘要的憑證"},
	}
	for name, test := range cases {
		t.Run(name, func(t *testing.T) {
			s, output, _ := newSmoke(t, test.backend)
			err := s.run(context.Background())
			if err == nil || !strings.Contains(err.Error(), test.step) {
				t.Fatalf("得到 %v，應該指出 %q", err, test.step)
			}
			requireFailureInSummary(t, output, "有 token", err)
			requireNoSecrets(t, s, output.String(), err)
		})
	}
}

func TestUnreachableBackendIsReportedWithoutItsAddress(t *testing.T) {
	s, output, _ := newSmoke(t, &backend{})
	s.baseURL = "http://127.0.0.1:1"
	err := s.run(context.Background())
	if err == nil {
		t.Fatal("連不上時應該失敗")
	}
	requireFailureInSummary(t, output, "有 token", err)
	requireNoSecrets(t, s, output.String(), err)
}

// 警報演練要在一小時內發放 201 次，間隔不可超過路由的速率上限
func TestCredentialRequestsCanBeRepeated(t *testing.T) {
	b := &backend{}
	s, _, provider := newSmoke(t, b)
	s.credentialRequests = 201
	if err := s.run(context.Background()); err != nil {
		t.Fatal(err)
	}
	if len(b.credentials) != 201 || b.slept < 200*time.Second || b.slept > 30*time.Minute {
		t.Fatalf("請求了 %d 次，等了 %v", len(b.credentials), b.slept)
	}
	if asked := len(provider.Requests("/v1/models")); asked != 1 {
		t.Fatalf("詢問供應商 %d 次", asked)
	}
}

func TestIncompleteOptionsAreRejected(t *testing.T) {
	complete := map[string]string{
		"SMOKE_BASE_URL": "https://example.invalid", "FIREBASE_PROJECT_ID": projectID, "SMOKE_APP_ID": appID,
		"SMOKE_DEBUG_TOKEN": debugToken, "SMOKE_FIREBASE_API_KEY": firebaseKey,
	}
	getenv := func(without string) func(string) string {
		return func(name string) string {
			if name == without {
				return ""
			}
			return complete[name]
		}
	}
	for name := range complete {
		if _, err := parseOptions([]string{"-authenticated"}, getenv(name)); err == nil || !strings.Contains(err.Error(), name) {
			t.Errorf("缺少 %s 時得到 %v", name, err)
		}
	}
	if parsed, err := parseOptions([]string{"-authenticated", "-credential-requests", "201"}, getenv("")); err != nil || parsed.credentialRequests != 201 {
		t.Errorf("得到 %v", err)
	}
	// 檢查的步驟失敗時沒有結果，不可以當成供應商暫時不能用
	for result, unavailable := range map[string]bool{"": false, "ok": false, "unavailable": true} {
		parsed, err := parseOptions([]string{"-authenticated"}, func(name string) string {
			if name == "CREDENTIAL_CHECK" {
				return result
			}
			return complete[name]
		})
		if err != nil || parsed.checkUnavailable != unavailable {
			t.Errorf("檢查的結果是 %q 時得到 %v %v", result, parsed.checkUnavailable, err)
		}
	}
	if _, err := parseOptions([]string{"-authenticated", "-credential-requests", "0"}, getenv("")); err == nil {
		t.Error("次數是 0 時應該拒絕")
	}
	if parsed, err := parseOptions(nil, func(name string) string {
		if name == "SMOKE_BASE_URL" {
			return complete[name]
		}
		return ""
	}); err != nil || parsed.authenticated {
		t.Errorf("只檢查拒絕時得到 %v", err)
	}
}

// 少檢查一條時，那條路由忘了驗證 token 也不會被發現
func TestEveryPublishedRouteIsChecked(t *testing.T) {
	var checked []string
	for _, route := range routes {
		checked = append(checked, route.method+" "+strings.Replace(route.path, "/TWD", "/{base}", 1))
	}
	slices.Sort(checked)
	if published := templatetest.Load(t).RouteKeys(t); !slices.Equal(checked, published) {
		t.Errorf("檢查的是 %v，模板公開的是 %v", checked, published)
	}
}
