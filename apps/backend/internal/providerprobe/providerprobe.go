// Package providerprobe 以 access token 讀取 AI 供應商的模型清單，確認供應商接受它
//
// 這個請求不計費，部署後的檢查與冒煙測試共用
package providerprobe

import (
	"context"
	"net/http"
	"time"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/failure"
)

const (
	// probeTimeout 是一次確認的時限，加上換發的時限後要小於函式的逾時
	probeTimeout = 5 * time.Second

	// apiVersion 和 App 使用的 LKAIKit 相同
	apiVersion = "2026-10-21"
)

// 確認失敗的分類，連線失敗的分類由 internal/failure 決定
const (
	categoryUnavailable = "provider-unavailable"
	categoryRejected    = "credential-rejected"
)

// Prober 確認 access token 能不能使用
type Prober struct {
	endpoint string
	client   *http.Client
	timeout  time.Duration
}

// New 建立 Prober，endpoint 是不含結尾斜線的網址
func New(endpoint string) *Prober {
	return &Prober{
		endpoint: endpoint,
		client: &http.Client{
			// 不跟隨重新導向，避免把 token 送到別的位置
			CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse },
		},
		timeout: probeTimeout,
	}
}

// Confirm 在供應商接受 token 時回傳 nil；錯誤都帶有分類，文字不含 token
func (p *Prober) Confirm(ctx context.Context, token string) error {
	ctx, cancel := context.WithTimeout(ctx, p.timeout)
	defer cancel()
	request, err := http.NewRequestWithContext(ctx, http.MethodGet, p.endpoint+"/v1/models?limit=1", nil)
	if err != nil {
		return failure.New("internal", err)
	}
	request.Header.Set("Authorization", "Bearer "+token)
	request.Header.Set("Anthropic-Version", apiVersion)
	response, err := p.client.Do(request)
	if err != nil {
		return failure.FromConnection(err)
	}
	defer response.Body.Close()
	switch status := response.StatusCode; {
	case failure.IsTemporary(status):
		return failure.New(categoryUnavailable, nil)
	case status < http.StatusOK || status >= http.StatusMultipleChoices:
		return failure.New(categoryRejected, nil)
	}
	return nil
}
