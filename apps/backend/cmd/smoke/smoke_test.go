package main

import (
	"bytes"
	"context"
	"crypto/ecdh"
	"crypto/hpke"
	"encoding/base64"
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"slices"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/templatetest"
)

const (
	oldKey      = "example-old-key-not-real"
	newKey      = "example-new-key-not-real"
	debugToken  = "example-debug-token"
	attestation = "example-app-check-token"
	firebaseKey = "example-firebase-key"
	projectID   = "example-project"
	appID       = "1:1234567890:web:fedcba9876543210"
)

// backend 是假的後端與假的 App Check 端點，時間由測試控制
type backend struct {
	mu            sync.Mutex
	current       time.Time
	start         time.Time
	switchAfter   time.Duration // 部署多久之後才換用新的 Key
	openRoute     string        // 不檢查 token 的路由
	brokenRoute   string        // 帶 token 也失敗的路由
	emptyRoute    string        // 回應沒有內容的路由
	exchangeFails bool
	otherInfo     bool
	credentials   int
	exchangePath  string
	exchangeQuery string
}

func (b *backend) now() time.Time {
	b.mu.Lock()
	defer b.mu.Unlock()
	return b.current
}

func (b *backend) sleep(duration time.Duration) {
	b.mu.Lock()
	defer b.mu.Unlock()
	b.current = b.current.Add(duration)
}

func (b *backend) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	b.mu.Lock()
	defer b.mu.Unlock()
	route := r.Method + " " + r.URL.Path
	if token := r.Header.Get("X-Firebase-AppCheck"); token != attestation && b.openRoute != route {
		w.WriteHeader(http.StatusUnauthorized)
		_, _ = io.WriteString(w, `{"error":{"code":"app_check_required","message":"example"}}`)
		return
	}
	if b.brokenRoute == route {
		w.WriteHeader(http.StatusServiceUnavailable)
		_, _ = io.WriteString(w, `{"error":{"code":"rates_unavailable","message":"example"}}`)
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
		b.credentials++
		var request struct {
			Provider  string `json:"provider"`
			PublicKey []byte `json:"publicKey"`
		}
		_ = json.NewDecoder(r.Body).Decode(&request)
		key := oldKey
		if b.current.Sub(b.start) >= b.switchAfter {
			key = newKey
		}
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
		sealed, _ := hpke.Seal(recipient, hpke.HKDFSHA256(), hpke.AES256GCM(), []byte(info), []byte(key))
		_ = json.NewEncoder(w).Encode(map[string]any{
			"provider": request.Provider, "sealedKey": base64.StdEncoding.EncodeToString(sealed), "refreshAfter": 86400,
		})
	default:
		http.NotFound(w, r)
	}
}

func (b *backend) exchange(w http.ResponseWriter, r *http.Request) {
	b.mu.Lock()
	defer b.mu.Unlock()
	b.exchangePath, b.exchangeQuery = r.URL.Path, r.URL.RawQuery
	var request struct{ DebugToken string }
	_ = json.NewDecoder(r.Body).Decode(&request)
	if b.exchangeFails || request.DebugToken != debugToken || r.Header.Get("X-Goog-Api-Key") != firebaseKey {
		w.WriteHeader(http.StatusForbidden)
		_, _ = io.WriteString(w, `{"error":{"message":"`+debugToken+`"}}`)
		return
	}
	_, _ = io.WriteString(w, `{"token":"`+attestation+`","ttl":"3600s"}`)
}

func newSmoke(t *testing.T, b *backend) (*smoke, *bytes.Buffer) {
	t.Helper()
	b.start = time.Unix(1766540000, 0)
	b.current = b.start
	api := httptest.NewServer(b)
	exchange := httptest.NewServer(http.HandlerFunc(b.exchange))
	t.Cleanup(api.Close)
	t.Cleanup(exchange.Close)
	var output bytes.Buffer
	return &smoke{
		options: options{
			baseURL: api.URL, authenticated: true, projectID: projectID, appID: appID, debugToken: debugToken,
			firebaseAPIKey: firebaseKey, expectedKey: newKey, credentialRequests: 1,
		},
		exchangeEndpoint: exchange.URL,
		output:           &output,
		now:              b.now,
		sleep:            b.sleep,
	}, &output
}

// requireNoSecrets 確認輸出與錯誤都沒有 token、Key 與識別碼
func requireNoSecrets(t *testing.T, s *smoke, output string, err error) {
	t.Helper()
	text := output
	if err != nil {
		text += err.Error()
	}
	for _, secret := range []string{oldKey, newKey, debugToken, attestation, firebaseKey, projectID, appID, s.baseURL, s.exchangeEndpoint} {
		if strings.Contains(text, secret) {
			t.Fatalf("輸出含有不該出現的值：%s", text)
		}
	}
}

// spectra-scenario: backend-deployment / The test environment is deployed
func TestDeployedBackendPasses(t *testing.T) {
	b := &backend{}
	s, output := newSmoke(t, b)
	err := s.run(context.Background())
	if err != nil {
		t.Fatal(err)
	}
	for _, step := range []string{"沒有 token", "換取 App Check token", "匯率", "幣別清單", "模型選單", "AI 摘要 Key"} {
		if !strings.Contains(output.String(), step) {
			t.Errorf("輸出沒有 %q：%s", step, output)
		}
	}
	if b.exchangePath != "/v1/projects/"+projectID+"/apps/"+appID+":exchangeDebugToken" || b.exchangeQuery != "" {
		t.Errorf("換 token 的網址不對：%s?%s", b.exchangePath, b.exchangeQuery)
	}
	requireNoSecrets(t, s, output.String(), nil)
}

// 正式環境沒有可以自動取得的 token，只檢查沒有 token 時會被拒絕
func TestProductionChecksOnlyRejection(t *testing.T) {
	b := &backend{exchangeFails: true}
	s, _ := newSmoke(t, b)
	s.options = options{baseURL: s.baseURL}
	if err := s.run(context.Background()); err != nil {
		t.Fatal(err)
	}
	if b.credentials != 0 || b.exchangePath != "" {
		t.Fatal("正式環境的檢查不應該換 token 或取得 Key")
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
		"憑證失敗":         {&backend{brokenRoute: "POST /v1/ai-credentials"}, "AI 摘要 Key"},
		"解不開憑證":        {&backend{otherInfo: true}, "AI 摘要 Key"},
	}
	for name, test := range cases {
		t.Run(name, func(t *testing.T) {
			s, output := newSmoke(t, test.backend)
			err := s.run(context.Background())
			if err == nil || !strings.Contains(err.Error(), test.step) {
				t.Fatalf("得到 %v，應該指出 %q", err, test.step)
			}
			requireNoSecrets(t, s, output.String(), err)
		})
	}
}

func TestUnreachableBackendIsReportedWithoutItsAddress(t *testing.T) {
	s, output := newSmoke(t, &backend{})
	s.baseURL = "http://127.0.0.1:1"
	err := s.run(context.Background())
	if err == nil {
		t.Fatal("連不上時應該失敗")
	}
	requireNoSecrets(t, s, output.String(), err)
}

// 執行中的函式最多保留舊的 Key 5 分鐘
func TestNewKeyIsAwaitedForSixMinutes(t *testing.T) {
	b := &backend{switchAfter: 5 * time.Minute}
	s, output := newSmoke(t, b)
	if err := s.run(context.Background()); err != nil {
		t.Fatal(err)
	}
	if waited := b.now().Sub(b.start); waited < 5*time.Minute || waited > 6*time.Minute {
		t.Fatalf("等了 %v", waited)
	}
	requireNoSecrets(t, s, output.String(), nil)
}

// spectra-scenario: backend-deployment / The backend keeps issuing an old key
func TestOldKeyAfterSixMinutesIsAFailure(t *testing.T) {
	b := &backend{switchAfter: time.Hour}
	s, output := newSmoke(t, b)
	err := s.run(context.Background())
	if err == nil || !strings.Contains(err.Error(), "AI 摘要 Key") {
		t.Fatalf("得到 %v", err)
	}
	if waited := b.now().Sub(b.start); waited < 6*time.Minute || waited > 7*time.Minute {
		t.Fatalf("等了 %v", waited)
	}
	requireNoSecrets(t, s, output.String(), err)
}

// 警報演練要在一小時內發放 201 次，間隔不可超過路由的速率上限
func TestCredentialRequestsCanBeRepeated(t *testing.T) {
	b := &backend{}
	s, _ := newSmoke(t, b)
	s.credentialRequests = 201
	if err := s.run(context.Background()); err != nil {
		t.Fatal(err)
	}
	elapsed := b.now().Sub(b.start)
	if b.credentials != 201 || elapsed < 200*time.Second || elapsed > 30*time.Minute {
		t.Fatalf("請求了 %d 次，經過 %v", b.credentials, elapsed)
	}
}

func TestIncompleteOptionsAreRejected(t *testing.T) {
	complete := map[string]string{
		"SMOKE_BASE_URL": "https://example.invalid", "FIREBASE_PROJECT_ID": projectID, "SMOKE_APP_ID": appID,
		"SMOKE_DEBUG_TOKEN": debugToken, "SMOKE_FIREBASE_API_KEY": firebaseKey, "ANTHROPIC_API_KEY": newKey,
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
