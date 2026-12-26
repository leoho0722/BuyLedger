// Package httpapi 處理 App 的請求：驗證呼叫者、對應路由，並把資料組成契約規定的回應
//
// 這個套件只依賴自己宣告的介面，實作由 cmd/api 注入。介面交換的是資料，不是組好的 JSON 文字
package httpapi

import (
	"context"
	"errors"
	"log/slog"
	"time"
)

// TokenVerifier 驗證 App Check token
type TokenVerifier interface {
	// Verify 回報 token 是否通過；沒有公鑰可以驗證時回傳錯誤，不代表 token 無效
	Verify(ctx context.Context, token string) (Verification, error)
}

// Verification 是驗證一個 token 的結果
type Verification struct {
	Accepted bool
	// Platform 是通過驗證的 App 的平台，例如 ios
	Platform string
	// Rejection 是沒有通過的分類，只寫進 log，不回應給呼叫者
	Rejection string
}

// RatesReader 讀取已存的匯率與幣別清單；還沒有資料時第二個回傳值是 false
type RatesReader interface {
	ExchangeRates(ctx context.Context, base string) (ExchangeRates, bool, error)
	Currencies(ctx context.Context) (Currencies, bool, error)
}

// CredentialSource 取得可以發給 App 的 AI 供應商憑證
type CredentialSource interface {
	Credential(ctx context.Context, provider string) (Credential, error)
}

// Credential 是 AI 供應商的 access token，到了 ExpiresAt 供應商就不再接受它
type Credential struct {
	AccessToken string
	ExpiresAt   time.Time
}

// Sealer 把憑證加密給一個公鑰的持有者
type Sealer interface {
	Seal(provider, credential string) ([]byte, error)
}

// SealerFactory 檢查 App 送來的公鑰並建立 Sealer；公鑰不能使用時回傳錯誤
type SealerFactory func(publicKey []byte) (Sealer, error)

// ExchangeRates 是一個基準幣別的匯率；匯率是十進位文字，不轉成浮點數
type ExchangeRates struct {
	Base         string            `json:"base"`
	UpdatedAt    int64             `json:"updatedAt"`
	NextUpdateAt int64             `json:"nextUpdateAt"`
	Source       string            `json:"source,omitempty"`
	Rates        map[string]string `json:"rates"`
}

// Currencies 是可用的幣別代碼，由小到大排序
type Currencies struct {
	UpdatedAt int64    `json:"updatedAt"`
	Codes     []string `json:"codes"`
}

// AIModels 是 AI 摘要的模型選單
type AIModels struct {
	Providers []AIProvider `json:"providers"`
}

// AIProvider 是一個 AI 供應商與它可以選擇的模型
type AIProvider struct {
	ID           string    `json:"id"`
	DefaultModel string    `json:"defaultModel"`
	Models       []AIModel `json:"models"`
}

// AIModel 是一個可以選擇的模型
type AIModel struct {
	ID   string `json:"id"`
	Name string `json:"name"`
}

// Dependencies 是處理請求需要的實作與設定，全部必填
type Dependencies struct {
	Verifier    TokenVerifier
	Rates       RatesReader
	Bases       []string
	Models      AIModels
	Credentials CredentialSource
	NewSealer   SealerFactory
	Logger      *slog.Logger
	Now         func() time.Time
}

// Handler 處理 API Gateway 轉來的請求
type Handler struct {
	deps Dependencies
}

// New 建立 Handler；缺少任何一項時回傳錯誤
func New(deps Dependencies) (*Handler, error) {
	if deps.Verifier == nil || deps.Rates == nil || len(deps.Bases) == 0 || len(deps.Models.Providers) == 0 ||
		deps.Credentials == nil || deps.NewSealer == nil || deps.Logger == nil || deps.Now == nil {
		return nil, errors.New("httpapi: 缺少必要的實作或設定")
	}
	return &Handler{deps: deps}, nil
}
