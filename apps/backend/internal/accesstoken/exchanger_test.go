package accesstoken

import (
	"context"
	"encoding/json"
	"io"
	"maps"
	"net/http"
	"slices"
	"strings"
	"testing"
	"time"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/credentials"
	"github.com/aws/aws-sdk-go-v2/service/sts"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/awstest"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/providertest"
)

func TestExchangeSendsTheIdentityOfTheFunction(t *testing.T) {
	f := newFixture(t)
	f.provider.BeforeAnswer(func() { f.clock.advance(2 * time.Second) })
	start := f.clock.now()
	token, err := f.exchanger.Exchange(context.Background())
	// 到期時間從送出請求之前起算，不是收到回應的時刻
	if err != nil || token != (Token{Value: providertest.AccessToken(1), ExpiresAt: start.Add(time.Hour)}) {
		t.Fatalf("得到 %+v %v", token, err)
	}

	calls := f.aws.Calls("")
	want := map[string]any{"Audience.member.1": "https://api.anthropic.com", "DurationSeconds": "1800", "SigningAlgorithm": "RS256"}
	if len(calls) != 1 || calls[0].Operation != "GetWebIdentityToken" || !maps.Equal(calls[0].Input, want) {
		t.Fatalf("送給 STS 的請求不對：%v", calls)
	}

	requests := f.provider.Requests("/v1/oauth/token")
	if len(requests) != 1 || requests[0].Method != http.MethodPost || requests[0].Header.Get("Content-Type") != "application/json" {
		t.Fatalf("送給供應商的請求不對：%v", requests)
	}
	var body map[string]string
	if err := json.Unmarshal(requests[0].Body, &body); err != nil {
		t.Fatal(err)
	}
	if !maps.Equal(body, map[string]string{
		"grant_type":         "urn:ietf:params:oauth:grant-type:jwt-bearer",
		"assertion":          awstest.IdentityToken(1),
		"federation_rule_id": providertest.RuleID,
		"organization_id":    providertest.OrganizationID,
	}) {
		t.Fatalf("請求內容不對：%v", body)
	}
}

// 供應商對同一張 JWT 只接受一次，所以失敗後重試也要用新的
func TestEveryExchangeUsesANewIdentityToken(t *testing.T) {
	f := newFixture(t)
	f.provider.AnswerExchange(providertest.Response{Status: 503})
	_, err := f.exchanger.Exchange(context.Background())
	requireCategory(t, err, "exchange-unavailable")
	f.provider.AnswerExchange(providertest.Response{})
	if token, err := f.exchanger.Exchange(context.Background()); err != nil || token.Value != providertest.AccessToken(1) {
		t.Fatalf("得到 %+v %v", token, err)
	}
	var assertions []string
	for _, request := range f.provider.Requests("/v1/oauth/token") {
		var body struct{ Assertion string }
		if err := json.Unmarshal(request.Body, &body); err != nil {
			t.Fatal(err)
		}
		assertions = append(assertions, body.Assertion)
	}
	if !slices.Equal(assertions, []string{awstest.IdentityToken(1), awstest.IdentityToken(2)}) {
		t.Fatalf("兩次換發使用的 JWT 是 %v", assertions)
	}
}

// 轉址後的位置不是我們選的，不可以把 JWT 送過去
func TestExchangeDoesNotFollowRedirects(t *testing.T) {
	f := newFixture(t)
	f.provider.AnswerExchange(providertest.Response{Status: 307})
	_, err := f.exchanger.Exchange(context.Background())
	requireCategory(t, err, "exchange-rejected")
	if redirected := f.provider.Requests("/redirected"); len(redirected) != 0 {
		t.Fatalf("跟隨了轉址：%d 次", len(redirected))
	}
}

func TestIdentityTokenFailuresAreCategorized(t *testing.T) {
	for name, test := range map[string]struct {
		status   int
		code     string
		category string
	}{
		"帳戶沒有開啟":         {400, "OutboundWebIdentityFederationDisabled", "federation-disabled"},
		"帳戶沒有開啟，代碼有字尾":   {400, "OutboundWebIdentityFederationDisabledException", "federation-disabled"},
		"期限超過角色憑證":       {400, "SessionDurationEscalation", "session-too-short"},
		"期限超過角色憑證，代碼有字尾": {400, "SessionDurationEscalationException", "session-too-short"},
		"沒有權限":           {403, "AccessDenied", "access-denied"},
		"沒有權限，代碼有字尾":     {403, "AccessDeniedException", "access-denied"},
		"節流":             {400, "Throttling", "cloud-unavailable"},
		"請求過多":           {400, "RequestLimitExceeded", "cloud-unavailable"},
		"簽章服務暫時不能用":      {400, "RegionalSignerUnavailable", "cloud-unavailable"},
		"AWS 內部錯誤":       {500, "InternalFailure", "cloud-unavailable"},
		"AWS 暫時不能用":      {503, "ServiceUnavailable", "cloud-unavailable"},
		"其他錯誤":           {400, "ValidationError", "aws-ValidationError"},
	} {
		t.Run(name, func(t *testing.T) {
			f := newFixture(t)
			f.aws.FailIdentityToken(test.status, test.code)
			_, err := f.exchanger.Exchange(context.Background())
			requireCategory(t, err, test.category)
			if f.provider.Exchanges() != 0 {
				t.Fatal("沒有 JWT 時不應該呼叫供應商")
			}
		})
	}

	t.Run("5xx 的內容不是 AWS 的格式", func(t *testing.T) {
		f := newFixture(t)
		f.aws.BreakIdentityToken(502, "<html>Bad Gateway</html>")
		_, err := f.exchanger.Exchange(context.Background())
		requireCategory(t, err, "cloud-unavailable")
	})
}

func TestExchangeFailuresAreCategorized(t *testing.T) {
	token := providertest.AccessToken(1)
	for name, test := range map[string]struct {
		status   int
		body     string
		category string
	}{
		"規則不存在或不符合":         {401, providertest.ErrorBody, "exchange-rejected"},
		"識別碼格式不對":           {400, providertest.ErrorBody, "exchange-rejected"},
		"沒有權限":              {403, providertest.ErrorBody, "exchange-rejected"},
		"請求逾時":              {408, "", "exchange-unavailable"},
		"請求過多":              {429, "", "exchange-unavailable"},
		"供應商內部錯誤":           {500, "", "exchange-unavailable"},
		"供應商過載":             {529, "", "exchange-unavailable"},
		"不是 JSON":           {200, "<html></html>", "malformed-token"},
		"內容超過 64 KB":        {200, providertest.TokenBody(token, map[string]any{"padding": strings.Repeat("x", 64<<10)}), "malformed-token"},
		"沒有 token":          {200, providertest.TokenBody(token, map[string]any{"access_token": nil}), "malformed-token"},
		"token 是空的":         {200, providertest.TokenBody("", nil), "malformed-token"},
		"token 有空白":         {200, providertest.TokenBody("example token", nil), "malformed-token"},
		"token 有換行":         {200, providertest.TokenBody("example\ntoken", nil), "malformed-token"},
		"token 有非 ASCII 字元": {200, providertest.TokenBody("example-權杖", nil), "malformed-token"},
		"沒有種類":              {200, providertest.TokenBody(token, map[string]any{"token_type": nil}), "malformed-token"},
		"種類不是 Bearer":       {200, providertest.TokenBody(token, map[string]any{"token_type": "DPoP"}), "malformed-token"},
		"沒有剩餘時間":            {200, providertest.TokenBody(token, map[string]any{"expires_in": nil}), "malformed-token"},
		"剩餘時間不是整數":          {200, providertest.TokenBody(token, map[string]any{"expires_in": "3600"}), "malformed-token"},
		"剩餘時間不到 300 秒":      {200, providertest.TokenBody(token, map[string]any{"expires_in": 299}), "short-lifetime"},
		"剩餘時間是 0":           {200, providertest.TokenBody(token, map[string]any{"expires_in": 0}), "malformed-token"},
		"剩餘時間是負數":           {200, providertest.TokenBody(token, map[string]any{"expires_in": -1}), "malformed-token"},
		"沒有權限欄位":            {200, providertest.TokenBody(token, map[string]any{"scope": nil}), "malformed-token"},
		"權限太大":              {200, providertest.TokenBody(token, map[string]any{"scope": "workspace:developer"}), "wrong-scope"},
		"除了呼叫模型還有其他權限":      {200, providertest.TokenBody(token, map[string]any{"scope": "workspace:inference workspace:developer"}), "wrong-scope"},
	} {
		t.Run(name, func(t *testing.T) {
			f := newFixture(t)
			f.provider.AnswerExchange(providertest.Response{Status: test.status, Body: test.body})
			got, err := f.exchanger.Exchange(context.Background())
			requireCategory(t, err, test.category)
			if got != (Token{}) {
				t.Fatalf("失敗時仍回傳了 token：%+v", got)
			}
		})
	}
}

// 300 秒在換發結束時判斷，換發本身花掉的時間也要扣掉
func TestLifetimeIsJudgedWhenTheExchangeEnds(t *testing.T) {
	for seconds, usable := range map[int]bool{301: false, 302: true} {
		f := newFixture(t)
		f.provider.BeforeAnswer(func() { f.clock.advance(2 * time.Second) })
		f.provider.AnswerExchange(providertest.Response{
			Status: 200, Body: providertest.TokenBody(providertest.AccessToken(1), map[string]any{"expires_in": seconds}),
		})
		_, err := f.exchanger.Exchange(context.Background())
		if usable && err != nil {
			t.Fatalf("%d 秒的 token 花 2 秒換到，還剩 300 秒，應該可以使用：%v", seconds, err)
		}
		if !usable {
			requireCategory(t, err, "short-lifetime")
		}
	}
}

func TestExchangeStopsAtItsDeadline(t *testing.T) {
	if f := newFixture(t); f.exchanger.timeout != 5*time.Second {
		t.Fatalf("時限是 %v", f.exchanger.timeout)
	}
	for name, hang := range map[string]func(*fixture){
		"AWS 沒有回應": func(f *fixture) { f.aws.Hang(true) },
		"供應商沒有回應":  func(f *fixture) { f.provider.Hang(true) },
	} {
		t.Run(name, func(t *testing.T) {
			f := newFixture(t)
			f.exchanger.timeout = 100 * time.Millisecond
			hang(f)
			_, err := f.exchanger.Exchange(context.Background())
			requireCategory(t, err, "timeout")
		})
	}
}

func TestUnreachableServicesAreCategorized(t *testing.T) {
	const closed = "http://127.0.0.1:1"
	f := newFixture(t)
	f.exchanger.endpoint = closed
	_, err := f.exchanger.Exchange(context.Background())
	requireCategory(t, err, "unreachable")

	config := f.aws.Config()
	config.BaseEndpoint = aws.String(closed)
	config.Retryer = func() aws.Retryer { return aws.NopRetryer{} }
	f.exchanger.identity = sts.NewFromConfig(config)
	_, err = f.exchanger.Exchange(context.Background())
	requireCategory(t, err, "unreachable")
}

type recordingTransport struct{ hosts []string }

func (r *recordingTransport) RoundTrip(request *http.Request) (*http.Response, error) {
	r.hosts = append(r.hosts, request.URL.Host)
	return nil, io.ErrUnexpectedEOF
}

// 這個動作只有區域端點提供，全域端點會拒絕
func TestIdentityTokenComesFromTheRegionalEndpoint(t *testing.T) {
	transport := &recordingTransport{}
	f := newFixture(t)
	f.exchanger.identity = sts.NewFromConfig(aws.Config{
		Region:      "ap-northeast-1",
		Credentials: credentials.NewStaticCredentialsProvider("example", "example", ""),
		HTTPClient:  &http.Client{Transport: transport},
		Retryer:     func() aws.Retryer { return aws.NopRetryer{} },
	})
	_, _ = f.exchanger.Exchange(context.Background())
	if !slices.Equal(transport.hosts, []string{"sts.ap-northeast-1.amazonaws.com"}) {
		t.Fatalf("連到 %v", transport.hosts)
	}
}
