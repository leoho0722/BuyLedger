package main

import (
	"bytes"
	"context"
	"crypto/ecdh"
	"crypto/hpke"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"net/http"
	"slices"
	"time"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/failure"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/lambdaenv"
)

const (
	// appCheckEndpoint 是以 debug token 換取 App Check token 的服務
	appCheckEndpoint = "https://firebaseappcheck.googleapis.com"

	provider         = "anthropic"
	providerEndpoint = "https://api.anthropic.com"

	// requestInterval 是連續取得憑證的間隔，這條路由每秒只接受 1 個請求
	requestInterval = 1100 * time.Millisecond

	requestTimeout   = 20 * time.Second
	maxResponseBytes = 1 << 20
)

// errNoCredential 代表後端回報目前沒有可以發放的憑證
var errNoCredential = errors.New("狀態碼是 503，後端沒有可以發放的憑證")

// options 是一次執行的設定；authenticated 是 false 時只檢查沒有 token 的請求會被拒絕
//
// checkUnavailable 代表前一個步驟直接檢查憑證時，雲端或供應商暫時不能用
type options struct {
	baseURL            string
	authenticated      bool
	projectID          string
	appID              string
	debugToken         string
	firebaseAPIKey     string
	checkUnavailable   bool
	credentialRequests int
}

// parseOptions 從環境變數讀取網址與 token，它們不可以出現在指令列參數
func parseOptions(arguments []string, getenv func(string) string) (options, error) {
	flags := flag.NewFlagSet("smoke", flag.ContinueOnError)
	authenticated := flags.Bool("authenticated", false, "以 debug token 走完四條路由，只用在測試環境")
	requests := flags.Int("credential-requests", 1, "取得 AI 摘要憑證的次數，警報演練時使用")
	if err := flags.Parse(arguments); err != nil {
		return options{}, err
	}
	if *requests < 1 {
		return options{}, errors.New("credential-requests 至少是 1")
	}
	names := []string{"SMOKE_BASE_URL"}
	if *authenticated {
		names = append(names, "FIREBASE_PROJECT_ID", "SMOKE_APP_ID", "SMOKE_DEBUG_TOKEN", "SMOKE_FIREBASE_API_KEY")
	}
	environment, err := lambdaenv.Require(getenv, names...)
	if err != nil {
		return options{}, err
	}
	return options{
		baseURL:            environment["SMOKE_BASE_URL"],
		authenticated:      *authenticated,
		projectID:          environment["FIREBASE_PROJECT_ID"],
		appID:              environment["SMOKE_APP_ID"],
		debugToken:         environment["SMOKE_DEBUG_TOKEN"],
		firebaseAPIKey:     environment["SMOKE_FIREBASE_API_KEY"],
		checkUnavailable:   getenv("CREDENTIAL_CHECK") == "unavailable",
		credentialRequests: *requests,
	}, nil
}

// smoke 檢查一個已部署的後端；輸出與錯誤只寫步驟、狀態碼與分類，不含網址、識別碼與 token
type smoke struct {
	options
	exchangeEndpoint string
	confirm          func(ctx context.Context, token string) error
	output           io.Writer
	summary          io.Writer
	sleep            func(time.Duration)
}

// client 不跟隨重新導向，避免把 token 送到別的位置
var client = &http.Client{
	CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse },
}

// routes 是四條路由，內容是呼叫時的方法與路徑
var routes = []struct{ method, path string }{
	{http.MethodGet, "/v1/exchange-rates/TWD"},
	{http.MethodGet, "/v1/currencies"},
	{http.MethodGet, "/v1/ai-models"},
	{http.MethodPost, "/v1/ai-credentials"},
}

// run 執行所有檢查並把結果寫進 job 摘要；失敗也要寫，才能和前一個步驟的憑證檢查分開判斷
func (s *smoke) run(ctx context.Context) error {
	name := "冒煙測試 (沒有 token)"
	if s.authenticated {
		name = "冒煙測試 (有 token)"
	}
	unconfirmed, err := s.check(ctx)
	switch {
	case err != nil:
		// 摘要也寫不進去時，仍回報原本的失敗
		_ = s.summarize("- **" + name + "：失敗**，" + err.Error())
		return err
	case unconfirmed != "":
		return s.summarize("- **" + name + "：其餘通過，AI 摘要的憑證還沒有驗證** (" + unconfirmed + ")")
	default:
		return s.summarize("- " + name + "：通過")
	}
}

// check 依序執行每一項檢查，在第一個失敗停下；unconfirmed 是憑證還沒有驗證的原因
func (s *smoke) check(ctx context.Context) (unconfirmed string, err error) {
	if err := s.checkRejection(ctx); err != nil || !s.authenticated {
		return "", err
	}
	token, err := s.exchangeToken(ctx, false)
	if err != nil {
		return "", fmt.Errorf("換取 App Check token：%w", err)
	}
	s.passed("換取 App Check token")
	if err := s.checkData(ctx, token); err != nil {
		return "", err
	}
	unconfirmed, err = s.checkCredential(ctx)
	if err != nil {
		return "", fmt.Errorf("AI 摘要的憑證：%w", err)
	}
	return unconfirmed, s.repeatCredentials(ctx)
}

func (s *smoke) passed(step string) { fmt.Fprintf(s.output, "通過：%s\n", step) }

// summarize 寫進 job 摘要
func (s *smoke) summarize(line string) error {
	if _, err := fmt.Fprintln(s.summary, line); err != nil {
		return errors.New("無法寫入 job 摘要")
	}
	return nil
}

// checkRejection 確認四條路由都拒絕沒有 token 的請求
func (s *smoke) checkRejection(ctx context.Context) error {
	for _, route := range routes {
		var body []byte
		if route.method == http.MethodPost {
			_, encoded, err := newCredentialRequest()
			if err != nil {
				return err
			}
			body = encoded
		}
		status, _, err := s.call(ctx, route.method, route.path, "", body)
		if err != nil {
			return fmt.Errorf("沒有 token 的 %s %s：%w", route.method, route.path, err)
		}
		if status != http.StatusUnauthorized {
			return fmt.Errorf("沒有 token 的 %s %s：狀態碼是 %d，應為 401", route.method, route.path, status)
		}
	}
	s.passed("沒有 token 的請求在四條路由都被拒絕")
	return nil
}

// exchangeToken 以登記過的 debug token 換取 App Check token，limitedUse 是 true 時換取只用一次的
func (s *smoke) exchangeToken(ctx context.Context, limitedUse bool) (string, error) {
	body, err := json.Marshal(map[string]any{"debugToken": s.debugToken, "limitedUse": limitedUse})
	if err != nil {
		return "", err
	}
	address := fmt.Sprintf("%s/v1/projects/%s/apps/%s:exchangeDebugToken", s.exchangeEndpoint, s.projectID, s.appID)
	// API key 放在標頭，網址才不會含有它
	status, response, err := s.send(ctx, http.MethodPost, address, http.Header{"X-Goog-Api-Key": {s.firebaseAPIKey}}, body)
	if err != nil {
		return "", err
	}
	if status != http.StatusOK {
		return "", fmt.Errorf("狀態碼是 %d", status)
	}
	var result struct {
		Token string `json:"token"`
	}
	if json.Unmarshal(response, &result) != nil || result.Token == "" {
		return "", errors.New("回應沒有 token")
	}
	return result.Token, nil
}

// checkData 確認三條讀取資料的路由都有內容
func (s *smoke) checkData(ctx context.Context, token string) error {
	var rates struct {
		Base  string            `json:"base"`
		Rates map[string]string `json:"rates"`
	}
	if err := s.read(ctx, "/v1/exchange-rates/TWD", token, &rates); err != nil {
		return fmt.Errorf("匯率：%w", err)
	}
	if rates.Base != "TWD" || len(rates.Rates) == 0 {
		return errors.New("匯率：回應沒有匯率")
	}
	s.passed("匯率")

	var currencies struct {
		Codes []string `json:"codes"`
	}
	if err := s.read(ctx, "/v1/currencies", token, &currencies); err != nil {
		return fmt.Errorf("幣別清單：%w", err)
	}
	if len(currencies.Codes) == 0 {
		return errors.New("幣別清單：回應沒有幣別")
	}
	s.passed("幣別清單")

	type menuProvider struct {
		ID     string     `json:"id"`
		Models []struct{} `json:"models"`
	}
	var menu struct {
		Providers []menuProvider `json:"providers"`
	}
	if err := s.read(ctx, "/v1/ai-models", token, &menu); err != nil {
		return fmt.Errorf("模型選單：%w", err)
	}
	if !slices.ContainsFunc(menu.Providers, func(p menuProvider) bool { return p.ID == provider && len(p.Models) > 0 }) {
		return fmt.Errorf("模型選單：沒有 %s 的模型", provider)
	}
	s.passed("模型選單")
	return nil
}

// checkCredential 取得憑證並確認供應商接受它
//
// 供應商暫時不能用時回傳沒有驗證的原因，不當成失敗，不相關的修正才能上線
func (s *smoke) checkCredential(ctx context.Context) (unconfirmed string, err error) {
	token, err := s.credential(ctx)
	switch {
	case s.checkUnavailable && errors.Is(err, errNoCredential):
		unconfirmed = "後端沒有憑證"
	case err != nil:
		return "", err
	default:
		if err := s.confirm(ctx, token); err != nil {
			category := failure.CategoryOf(err)
			if !slices.Contains(failure.TemporaryCategories, category) {
				return "", fmt.Errorf("供應商不接受 (%s)", category)
			}
			unconfirmed = category
		}
	}
	if unconfirmed != "" {
		fmt.Fprintf(s.output, "::warning::AI 摘要的憑證還沒有驗證 (%s)\n", unconfirmed)
		return unconfirmed, nil
	}
	s.passed("AI 摘要的憑證可以解開，而且供應商接受")
	return "", nil
}

// repeatCredentials 補足指定的請求次數，用來實際觸發發放量的警報
func (s *smoke) repeatCredentials(ctx context.Context) error {
	for range s.credentialRequests - 1 {
		s.sleep(requestInterval)
		if _, err := s.credential(ctx); err != nil {
			return fmt.Errorf("重複取得 AI 摘要的憑證：%w", err)
		}
	}
	if s.credentialRequests > 1 {
		s.passed(fmt.Sprintf("重複取得 AI 摘要的憑證，共 %d 次", s.credentialRequests))
	}
	return nil
}

// credential 以新的金鑰對取得一次憑證並解開，解法依契約文件，不引用後端的加密程式
//
// 和 App 相同，每次都用新的一次性 App Check token
func (s *smoke) credential(ctx context.Context) (string, error) {
	token, err := s.exchangeToken(ctx, true)
	if err != nil {
		return "", fmt.Errorf("換取一次性的 App Check token：%w", err)
	}
	privateKey, body, err := newCredentialRequest()
	if err != nil {
		return "", err
	}
	status, response, err := s.call(ctx, http.MethodPost, "/v1/ai-credentials", token, body)
	if err != nil {
		return "", err
	}
	if status == http.StatusServiceUnavailable && errorCode(response) == "credential_unavailable" {
		return "", errNoCredential
	}
	if status != http.StatusOK {
		return "", fmt.Errorf("狀態碼是 %d", status)
	}
	var sealed struct {
		CredentialType string `json:"credentialType"`
		SealedKey      []byte `json:"sealedKey"`
	}
	if json.Unmarshal(response, &sealed) != nil {
		return "", errors.New("回應的格式不對")
	}
	if sealed.CredentialType != "access_token" {
		return "", errors.New("credentialType 不是 access_token")
	}
	opened, err := hpke.Open(privateKey, hpke.HKDFSHA256(), hpke.AES256GCM(), []byte("buyledger/v1/ai-credentials/"+provider), sealed.SealedKey)
	if err != nil {
		return "", errors.New("解不開回應內的憑證")
	}
	return string(opened), nil
}

// errorCode 取出後端錯誤回應的代碼，格式不對時是空字串
func errorCode(response []byte) string {
	var body struct {
		Error struct {
			Code string `json:"code"`
		} `json:"error"`
	}
	_ = json.Unmarshal(response, &body)
	return body.Error.Code
}

func newCredentialRequest() (hpke.PrivateKey, []byte, error) {
	privateKey, err := hpke.DHKEM(ecdh.X25519()).GenerateKey()
	if err != nil {
		return nil, nil, err
	}
	// []byte 會編碼成契約規定的 Base64 寫法
	body, err := json.Marshal(struct {
		Provider  string `json:"provider"`
		PublicKey []byte `json:"publicKey"`
	}{provider, privateKey.PublicKey().Bytes()})
	return privateKey, body, err
}

func (s *smoke) read(ctx context.Context, path, token string, value any) error {
	status, body, err := s.call(ctx, http.MethodGet, path, token, nil)
	if err != nil {
		return err
	}
	if status != http.StatusOK {
		return fmt.Errorf("狀態碼是 %d", status)
	}
	if json.Unmarshal(body, value) != nil {
		return errors.New("回應的格式不對")
	}
	return nil
}

func (s *smoke) call(ctx context.Context, method, path, token string, body []byte) (int, []byte, error) {
	header := http.Header{}
	if token != "" {
		header.Set("X-Firebase-AppCheck", token)
	}
	return s.send(ctx, method, s.baseURL+path, header, body)
}

// send 送出一個請求；標準函式庫的錯誤文字含有網址，所以只回報連線失敗
func (s *smoke) send(ctx context.Context, method, address string, header http.Header, body []byte) (int, []byte, error) {
	ctx, cancel := context.WithTimeout(ctx, requestTimeout)
	defer cancel()
	request, err := http.NewRequestWithContext(ctx, method, address, bytes.NewReader(body))
	if err != nil {
		return 0, nil, errors.New("網址的格式不對")
	}
	request.Header = header
	if len(body) > 0 {
		request.Header.Set("Content-Type", "application/json")
	}
	response, err := client.Do(request)
	if err != nil {
		return 0, nil, errors.New("連線失敗")
	}
	defer response.Body.Close()
	content, err := io.ReadAll(io.LimitReader(response.Body, maxResponseBytes))
	if err != nil {
		return 0, nil, errors.New("讀取回應失敗")
	}
	return response.StatusCode, content, nil
}
