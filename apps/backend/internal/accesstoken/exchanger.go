// Package accesstoken 以函式的 AWS 身分，向 AI 供應商換取短效的 access token
//
// Exchanger 每次都換一個新的；Keeper 把換到的保留在記憶體，剩不到一半時才換新
package accesstoken

import (
	"bytes"
	"context"
	"encoding/json/v2"
	"errors"
	"io"
	"net/http"
	"strings"
	"time"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/service/sts"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/failure"
)

const (
	// DefaultEndpoint 是 Anthropic API 的網址
	DefaultEndpoint = "https://api.anthropic.com"

	// audience 是 JWT 唯一的對象，模板的權限也只允許這一個
	audience = "https://api.anthropic.com"

	// identityTokenSeconds 是 JWT 的期限；供應商發的 token 最長是它剩餘時間的兩倍，正好 1 小時
	identityTokenSeconds = 1800

	// exchangeTimeout 是一次換發的時限，包含取得 JWT 與 SDK 的重試
	exchangeTimeout = 5 * time.Second

	// minimumLifetime 是換到的 token 至少要剩多久，更短的發給 App 也來不及使用
	minimumLifetime = 5 * time.Minute

	// inferenceScope 是唯一接受的權限，只能呼叫模型
	inferenceScope = "workspace:inference"

	maxResponseBytes = 64 << 10
)

// 換發的失敗分類，部署流程以它分辨供應商暫時不能用與我們自己的設定錯誤
const (
	categoryUnavailable = "exchange-unavailable"
	categoryRejected    = "exchange-rejected"
	categoryMalformed   = "malformed-token"
	categoryWrongScope  = "wrong-scope"
	categoryTimeout     = "timeout"
	categoryUnreachable = "unreachable"
	categoryInternal    = "internal"
)

// Token 是一個 access token 與它的到期時間
type Token struct {
	Value     string
	ExpiresAt time.Time
}

// Rule 指出供應商的 federation rule 與它所屬的組織
type Rule struct {
	ID             string
	OrganizationID string
}

// Exchanger 換取 access token，不保留結果
type Exchanger struct {
	identity *sts.Client
	endpoint string
	rule     Rule
	now      func() time.Time
	client   *http.Client
	timeout  time.Duration
}

// NewExchanger 建立 Exchanger，endpoint 是不含結尾斜線的網址
func NewExchanger(identity *sts.Client, endpoint string, rule Rule, now func() time.Time) *Exchanger {
	return &Exchanger{
		identity: identity,
		endpoint: endpoint,
		rule:     rule,
		now:      now,
		client: &http.Client{
			// 不跟隨重新導向，避免把 JWT 送到別的位置
			CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse },
		},
		timeout: exchangeTimeout,
	}
}

// Exchange 換取一個新的 token；錯誤都帶有分類，文字不含 token 與識別碼
//
// 供應商對同一張 JWT 只接受一次，所以每次都重新向 AWS 取得
func (e *Exchanger) Exchange(ctx context.Context) (Token, error) {
	ctx, cancel := context.WithTimeout(ctx, e.timeout)
	defer cancel()
	identity, err := e.identity.GetWebIdentityToken(ctx, &sts.GetWebIdentityTokenInput{
		Audience:         []string{audience},
		DurationSeconds:  aws.Int32(identityTokenSeconds),
		SigningAlgorithm: aws.String("RS256"),
	})
	if err != nil {
		return Token{}, failure.FromAWS(err)
	}
	// 從送出之前起算，比實際略早到期，不會用到已經過期的 token
	start := e.now()
	body, err := e.send(ctx, aws.ToString(identity.WebIdentityToken))
	if err != nil {
		return Token{}, err
	}
	return e.parse(body, start)
}

// send 送出一次換發的請求，回傳成功時的內容
func (e *Exchanger) send(ctx context.Context, assertion string) ([]byte, error) {
	content, err := json.Marshal(struct {
		GrantType        string `json:"grant_type"`
		Assertion        string `json:"assertion"`
		FederationRuleID string `json:"federation_rule_id"`
		OrganizationID   string `json:"organization_id"`
	}{"urn:ietf:params:oauth:grant-type:jwt-bearer", assertion, e.rule.ID, e.rule.OrganizationID})
	if err != nil {
		return nil, failure.New(categoryInternal, nil)
	}
	request, err := http.NewRequestWithContext(ctx, http.MethodPost, e.endpoint+"/v1/oauth/token", bytes.NewReader(content))
	if err != nil {
		return nil, failure.New(categoryInternal, err)
	}
	request.Header.Set("Content-Type", "application/json")
	response, err := e.client.Do(request)
	if err != nil {
		return nil, connectionFailure(err)
	}
	defer response.Body.Close()
	switch status := response.StatusCode; {
	case status == http.StatusRequestTimeout, status == http.StatusTooManyRequests, status >= http.StatusInternalServerError:
		return nil, failure.New(categoryUnavailable, nil)
	case status < http.StatusOK || status >= http.StatusMultipleChoices:
		return nil, failure.New(categoryRejected, nil)
	}
	// 超過上限的內容會被截斷，解析時就不是完整的 JSON
	body, err := io.ReadAll(io.LimitReader(response.Body, maxResponseBytes))
	if err != nil {
		return nil, connectionFailure(err)
	}
	return body, nil
}

// parse 檢查供應商的回應，start 是送出請求之前的時刻
func (e *Exchanger) parse(body []byte, start time.Time) (Token, error) {
	var response struct {
		AccessToken string `json:"access_token"`
		TokenType   string `json:"token_type"`
		ExpiresIn   int64  `json:"expires_in"`
		Scope       string `json:"scope"`
	}
	// 解析的錯誤可能帶有內容的片段，不保留
	if json.Unmarshal(body, &response) != nil {
		return Token{}, failure.New(categoryMalformed, nil)
	}
	token := Token{Value: response.AccessToken, ExpiresAt: start.Add(time.Duration(response.ExpiresIn) * time.Second)}
	unprintable := func(c rune) bool { return c <= ' ' || c > '~' }
	if token.Value == "" || strings.ContainsFunc(token.Value, unprintable) || !strings.EqualFold(response.TokenType, "Bearer") ||
		response.Scope == "" || token.ExpiresAt.Sub(e.now()) < minimumLifetime {
		return Token{}, failure.New(categoryMalformed, nil)
	}
	// 規則設錯時，權限過大的 token 不可以送到手機
	if response.Scope != inferenceScope {
		return Token{}, failure.New(categoryWrongScope, nil)
	}
	return token, nil
}

// connectionFailure 分類沒有收到完整回應的失敗；原本的錯誤文字帶有網址
func connectionFailure(err error) error {
	if errors.Is(err, context.DeadlineExceeded) {
		return failure.New(categoryTimeout, err)
	}
	return failure.New(categoryUnreachable, err)
}
