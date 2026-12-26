package httpapi

import (
	"context"
	"encoding/base64"
	"encoding/json"
	jsonv2 "encoding/json/v2"
	"errors"
	"log/slog"
	"maps"
	"net/http"
	"slices"
	"strings"
	"time"

	"github.com/aws/aws-lambda-go/events"
)

const (
	appCheckHeader = "X-Firebase-AppCheck"

	// maxBodyBytes 是請求內容的上限，憑證請求約 100 bytes
	maxBodyBytes = 4096

	// credentialTypeAccessToken 是契約中 access token 的種類；後端目前不發放另一種 (api_key)
	credentialTypeAccessToken = "access_token"

	// minimumCredentialSeconds 是憑證至少要剩多久才發放，更短的 App 可能還沒用到就過期
	minimumCredentialSeconds = 300
)

// failure 是一個請求的失敗：給 App 的錯誤，以及只寫進 log 的原因
type failure struct {
	apiError
	cause error
}

// credentialRequest 是 POST /v1/ai-credentials 的請求內容
type credentialRequest struct {
	Provider  string `json:"provider"`
	PublicKey string `json:"publicKey"`
}

// credentialResponse 是 POST /v1/ai-credentials 的回應內容
type credentialResponse struct {
	Provider       string `json:"provider"`
	CredentialType string `json:"credentialType"`
	SealedKey      string `json:"sealedKey"`
	ExpiresAfter   int64  `json:"expiresAfter"`
}

// Handle 處理一個請求；所有失敗都轉成契約規定的錯誤回應，不回傳錯誤給 Lambda
func (h *Handler) Handle(ctx context.Context, request events.APIGatewayV2HTTPRequest) (events.APIGatewayV2HTTPResponse, error) {
	start := h.deps.Now()
	// 被拒絕的請求沒有平台
	platform := ""
	body, failed := h.respond(ctx, request, &platform)
	status := http.StatusOK
	if failed != nil {
		status = failed.status
		body = errorBody(failed.apiError)
	}

	attributes := []slog.Attr{
		slog.String("gatewayRequestId", request.RequestContext.RequestID),
		slog.String("route", request.RouteKey),
		slog.Int("status", status),
		slog.Int64("durationMs", h.deps.Now().Sub(start).Milliseconds()),
	}
	if platform != "" {
		attributes = append(attributes, slog.String("platform", platform))
	}
	level := slog.LevelInfo
	if failed != nil {
		attributes = append(attributes, slog.String("errorCode", failed.code))
		if failed.cause != nil {
			attributes = append(attributes, slog.String("category", category(failed.cause)))
		}
		if status >= http.StatusInternalServerError {
			level = slog.LevelError
		}
	}
	h.deps.Logger.LogAttrs(ctx, level, "request", attributes...)

	return events.APIGatewayV2HTTPResponse{
		StatusCode: status,
		Headers:    map[string]string{"Content-Type": "application/json", "Cache-Control": "no-store"},
		Body:       body,
	}, nil
}

// respond 驗證呼叫者後執行路由，回傳 JSON 內容，並把呼叫者的平台寫進 platform；程式當掉時也回傳失敗
func (h *Handler) respond(ctx context.Context, request events.APIGatewayV2HTTPRequest, platform *string) (body string, failed *failure) {
	defer func() {
		if recover() != nil {
			// recover 的值可能帶有資源名稱，只記錄發生過
			body, failed = "", &failure{errInternal, categorized("panic")}
		}
	}()

	if *platform, failed = h.authenticate(ctx, request); failed != nil {
		return "", failed
	}
	value, failed := h.route(ctx, request)
	if failed != nil {
		return "", failed
	}
	encoded, err := json.Marshal(value)
	if err != nil {
		return "", &failure{errInternal, categorized("encoding")}
	}
	return string(encoded), nil
}

// authenticate 確認請求帶有有效的 App Check token，回傳呼叫者的平台
func (h *Handler) authenticate(ctx context.Context, request events.APIGatewayV2HTTPRequest) (string, *failure) {
	token := ""
	for name, value := range request.Headers {
		if strings.EqualFold(name, appCheckHeader) {
			token = strings.TrimSpace(value)
		}
	}
	if token == "" {
		return "", &failure{apiError: errAppCheckRequired}
	}
	verification, err := h.deps.Verifier.Verify(ctx, token)
	if err != nil {
		return "", &failure{errVerificationUnavailable, err}
	}
	if !verification.Accepted {
		return "", &failure{errAppCheckInvalid, categorized(verification.Rejection)}
	}
	return verification.Platform, nil
}

// handlers 是每條路由的處理方式，名稱和 API Gateway 的 RouteKey 相同
var handlers = map[string]func(*Handler, context.Context, events.APIGatewayV2HTTPRequest) (any, *failure){
	"GET /v1/exchange-rates/{base}": func(h *Handler, ctx context.Context, request events.APIGatewayV2HTTPRequest) (any, *failure) {
		return h.exchangeRates(ctx, request.PathParameters["base"])
	},
	"GET /v1/currencies": func(h *Handler, ctx context.Context, _ events.APIGatewayV2HTTPRequest) (any, *failure) {
		return h.currencies(ctx)
	},
	"GET /v1/ai-models": func(h *Handler, _ context.Context, _ events.APIGatewayV2HTTPRequest) (any, *failure) {
		return h.deps.Models, nil
	},
	"POST /v1/ai-credentials": (*Handler).credential,
}

// RouteKeys 回傳所有路由的名稱，由小到大排序，供測試和部署模板比對
func RouteKeys() []string {
	return slices.Sorted(maps.Keys(handlers))
}

// route 依 API Gateway 比對出的路由取得回應的資料
func (h *Handler) route(ctx context.Context, request events.APIGatewayV2HTTPRequest) (any, *failure) {
	handle, known := handlers[request.RouteKey]
	if !known {
		// API Gateway 只轉來設定過的路由，走到這裡代表路由設定和程式不一致
		return nil, &failure{errInternal, categorized("unknown-route")}
	}
	return handle(h, ctx, request)
}

func (h *Handler) exchangeRates(ctx context.Context, base string) (any, *failure) {
	if !slices.Contains(h.deps.Bases, base) {
		return nil, &failure{apiError: errUnsupportedBase}
	}
	rates, stored, err := h.deps.Rates.ExchangeRates(ctx, base)
	if err != nil {
		return nil, &failure{errInternal, err}
	}
	if !stored {
		return nil, &failure{apiError: errRatesUnavailable}
	}
	return rates, nil
}

func (h *Handler) currencies(ctx context.Context) (any, *failure) {
	currencies, stored, err := h.deps.Rates.Currencies(ctx)
	if err != nil {
		return nil, &failure{errInternal, err}
	}
	if !stored {
		return nil, &failure{apiError: errRatesUnavailable}
	}
	return currencies, nil
}

// credential 先檢查請求內容，全部合格才取得憑證
func (h *Handler) credential(ctx context.Context, request events.APIGatewayV2HTTPRequest) (any, *failure) {
	body, ok := requestBody(request)
	if !ok {
		return nil, &failure{apiError: errInvalidRequest}
	}
	// json/v2 區分欄位大小寫，也拒絕重複的欄位與多餘的內容；不認得的欄位會忽略
	var input credentialRequest
	if err := jsonv2.Unmarshal(body, &input); err != nil || input.Provider == "" || input.PublicKey == "" {
		return nil, &failure{apiError: errInvalidRequest}
	}
	if !slices.ContainsFunc(h.deps.Models.Providers, func(p AIProvider) bool { return p.ID == input.Provider }) {
		return nil, &failure{apiError: errUnsupportedProvider}
	}
	publicKey, ok := decodeBase64(input.PublicKey)
	if !ok {
		return nil, &failure{apiError: errInvalidRequest}
	}
	sealer, err := h.deps.NewSealer(publicKey)
	if err != nil {
		return nil, &failure{apiError: errInvalidRequest}
	}

	credential, err := h.deps.Credentials.Credential(ctx, input.Provider)
	if err != nil {
		return nil, &failure{errCredentialUnavailable, err}
	}
	// 取得憑證可能花了幾秒，所以以現在的時刻計算
	remaining := int64(credential.ExpiresAt.Sub(h.deps.Now()) / time.Second)
	if remaining < minimumCredentialSeconds {
		return nil, &failure{errCredentialUnavailable, categorized("token-expiring")}
	}
	sealed, err := sealer.Seal(input.Provider, credential.AccessToken)
	if err != nil {
		return nil, &failure{errInternal, err}
	}
	return credentialResponse{
		Provider:       input.Provider,
		CredentialType: credentialTypeAccessToken,
		SealedKey:      base64.StdEncoding.EncodeToString(sealed),
		ExpiresAfter:   remaining,
	}, nil
}

// requestBody 取出請求內容，超過上限或不是合法的 Base64 時回傳 false
func requestBody(request events.APIGatewayV2HTTPRequest) ([]byte, bool) {
	if !request.IsBase64Encoded {
		return []byte(request.Body), len(request.Body) <= maxBodyBytes
	}
	if len(request.Body) > base64.StdEncoding.EncodedLen(maxBodyBytes) {
		return nil, false
	}
	body, err := base64.StdEncoding.DecodeString(request.Body)
	return body, err == nil && len(body) <= maxBodyBytes
}

// decodeBase64 只接受契約規定的寫法；標準函式庫解碼時會略過換行，所以再編碼一次比對
func decodeBase64(text string) ([]byte, bool) {
	data, err := base64.StdEncoding.DecodeString(text)
	return data, err == nil && base64.StdEncoding.EncodeToString(data) == text
}

func errorBody(e apiError) string {
	var body struct {
		Error struct {
			Code    string `json:"code"`
			Message string `json:"message"`
		} `json:"error"`
	}
	body.Error.Code, body.Error.Message = e.code, e.message
	// 只有字串欄位，編碼不會失敗
	encoded, _ := json.Marshal(body)
	return string(encoded)
}

// categorized 是這個套件自己產生的失敗分類
type categorized string

func (c categorized) Error() string    { return string(c) }
func (c categorized) Category() string { return string(c) }

// category 取出錯誤的分類；沒有分類的錯誤不記錄文字，它可能帶有資源名稱
func category(err error) string {
	var known interface {
		error
		Category() string
	}
	if errors.As(err, &known) {
		return known.Category()
	}
	return "unknown"
}
