package rates

import (
	"context"
	"encoding/json/jsontext"
	"encoding/json/v2"
	"fmt"
	"io"
	"net/http"
	"slices"
	"time"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/failure"
)

const (
	// DefaultEndpoint 是匯率供應商的網址
	DefaultEndpoint = "https://v6.exchangerate-api.com/v6"

	requestTimeout = 10 * time.Second

	// maxResponseBytes 是回應的上限，正常的回應約 3 KB
	maxResponseBytes = 1 << 20
)

// 失敗分類，部署流程以它分辨供應商暫時不能用與我們自己的問題
const (
	categoryUnavailable = "provider-unavailable"
	categoryQuota       = "quota-reached"
	categoryKeyRejected = "key-rejected"
	categoryUnusable    = "unusable-response"
	categoryInternal    = "internal"
)

// Provider 查詢匯率供應商
type Provider struct {
	endpoint string
	client   *http.Client
	timeout  time.Duration
}

// NewProvider 建立 Provider，endpoint 是不含結尾斜線的網址
func NewProvider(endpoint string) *Provider {
	return &Provider{
		endpoint: endpoint,
		client: &http.Client{
			// 不跟隨重新導向，避免把帶有 Key 的標頭送到別的位置
			CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse },
		},
		timeout: requestTimeout,
	}
}

// providerResponse 是供應商回應中會用到的欄位，欄位名稱照供應商的寫法
type providerResponse struct {
	Result         string                    `json:"result"`
	ErrorType      string                    `json:"error-type"`
	LastUpdate     int64                     `json:"time_last_update_unix"`
	NextUpdate     int64                     `json:"time_next_update_unix"`
	BaseCode       string                    `json:"base_code"`
	Rates          map[string]jsontext.Value `json:"conversion_rates"`
	SupportedCodes [][]string                `json:"supported_codes"`
}

// rates 查詢一個基準幣別的匯率；第二個回傳值是因為匯率不能使用而略過的幣別代碼
func (p *Provider) rates(ctx context.Context, key, base string) (Rates, []string, error) {
	response, err := p.get(ctx, key, "latest/"+base)
	if err != nil {
		return Rates{}, nil, err
	}
	if response.BaseCode != base || response.LastUpdate <= 0 || response.NextUpdate <= 0 {
		return Rates{}, nil, failure.New(categoryUnusable, nil)
	}
	usable := make(map[string]string, len(response.Rates))
	var skipped []string
	for code, value := range response.Rates {
		// 保留供應商的原始文字；文字、null 等其他型別也會在這裡被視為不能使用
		if rate, ok := normalize(string(value)); ok && code != "" {
			usable[code] = rate
		} else {
			skipped = append(skipped, code)
		}
	}
	slices.Sort(skipped)
	if len(usable) == 0 {
		return Rates{}, skipped, failure.New(categoryUnusable, nil)
	}
	return Rates{
		Base:         base,
		UpdatedAt:    response.LastUpdate,
		NextUpdateAt: response.NextUpdate,
		Source:       SourceName,
		Rates:        usable,
	}, skipped, nil
}

// currencies 查詢供應商支援的幣別代碼，由小到大排序
func (p *Provider) currencies(ctx context.Context, key string) ([]string, error) {
	response, err := p.get(ctx, key, "codes")
	if err != nil {
		return nil, err
	}
	codes := make([]string, 0, len(response.SupportedCodes))
	for _, entry := range response.SupportedCodes {
		// 每一項是代碼與英文名稱
		if len(entry) == 0 || entry[0] == "" {
			return nil, failure.New(categoryUnusable, nil)
		}
		codes = append(codes, entry[0])
	}
	if len(codes) == 0 {
		return nil, failure.New(categoryUnusable, nil)
	}
	slices.Sort(codes)
	return slices.Compact(codes), nil
}

// get 查詢一次供應商，不重試；Key 只放在標頭
func (p *Provider) get(ctx context.Context, key, path string) (providerResponse, error) {
	var parsed providerResponse
	ctx, cancel := context.WithTimeout(ctx, p.timeout)
	defer cancel()
	request, err := http.NewRequestWithContext(ctx, http.MethodGet, fmt.Sprintf("%s/%s", p.endpoint, path), nil)
	if err != nil {
		return parsed, failure.New(categoryInternal, err)
	}
	request.Header.Set("Authorization", "Bearer "+key)
	response, err := p.client.Do(request)
	if err != nil {
		return parsed, failure.New(categoryUnavailable, err)
	}
	defer response.Body.Close()
	if response.StatusCode >= http.StatusInternalServerError {
		return parsed, failure.New(categoryUnavailable, nil)
	}
	body, err := io.ReadAll(io.LimitReader(response.Body, maxResponseBytes+1))
	if err != nil {
		return parsed, failure.New(categoryUnavailable, err)
	}
	if len(body) > maxResponseBytes {
		return parsed, failure.New(categoryUnusable, nil)
	}
	if err := json.Unmarshal(body, &parsed); err != nil {
		return parsed, failure.New(categoryUnusable, err)
	}
	switch {
	case parsed.ErrorType == "quota-reached":
		return parsed, failure.New(categoryQuota, nil)
	case parsed.ErrorType == "invalid-key" || parsed.ErrorType == "inactive-account":
		return parsed, failure.New(categoryKeyRejected, nil)
	case response.StatusCode != http.StatusOK || parsed.Result != "success":
		return parsed, failure.New(categoryUnusable, nil)
	}
	return parsed, nil
}
