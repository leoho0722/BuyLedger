// Package appcheck 驗證 Firebase App Check token
//
// 簽章、期限、簽發者與對象由官方 SDK 檢查；SDK 不檢查 App ID，所以另以允許清單比對
package appcheck

import (
	"context"
	"errors"
	"log/slog"
	"slices"
	"strings"
	"sync"
	"time"

	firebase "firebase.google.com/go/v4"
	sdk "firebase.google.com/go/v4/appcheck"
	"github.com/golang-jwt/jwt/v4"
	"google.golang.org/api/option"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/failure"
)

const (
	// loadTimeout 是下載公鑰的時限，要小於 Lambda 的執行時限
	loadTimeout = 5 * time.Second

	// retryInterval 是下載失敗後至少要隔多久才再試，避免每個請求都等到逾時
	retryInterval = 5 * time.Second

	// reloadAge 是公鑰載入超過多久之後，驗證失敗才值得重新下載
	reloadAge = 10 * time.Minute
)

// 沒有通過的分類，用來分辨是 App ID 清單設錯，還是亂送或過期的 token
const (
	rejectedExpired      = "token-expired"
	rejectedOtherProject = "token-other-project"
	rejectedNotListed    = "app-not-listed"
	rejectedInvalid      = "token-invalid"
)

// Result 是驗證一個 token 的結果
type Result struct {
	Accepted bool
	// Platform 是通過驗證的 App 的平台，取自 App ID，例如 ios
	Platform string
	// Rejection 是沒有通過的分類，只寫進 log，不回應給呼叫者
	Rejection string
}

// Verifier 驗證 token 的簽章、期限、簽發者、對象與 App ID
type Verifier struct {
	projectID string
	appIDs    []string
	logger    *slog.Logger
	now       func() time.Time

	mu        sync.Mutex
	client    *sdk.Client
	loadedAt  time.Time
	retryFrom time.Time
}

// New 建立 Verifier；專案或允許的 App ID 是空的時候回傳錯誤
func New(projectID string, appIDs []string, logger *slog.Logger, now func() time.Time) (*Verifier, error) {
	if projectID == "" || strings.TrimSpace(projectID) != projectID {
		return nil, errors.New("appcheck: 沒有設定 Firebase 專案，或內容帶有空白")
	}
	if len(appIDs) == 0 {
		return nil, errors.New("appcheck: 沒有設定允許的 App ID")
	}
	for _, appID := range appIDs {
		if appID == "" || strings.TrimSpace(appID) != appID {
			return nil, errors.New("appcheck: 允許的 App ID 有空的項目，或內容帶有空白")
		}
	}
	return &Verifier{projectID: projectID, appIDs: slices.Clone(appIDs), logger: logger, now: now}, nil
}

// Verify 驗證一個 token；還沒有取得公鑰時回傳錯誤，不代表 token 無效
//
// SDK 在背景每 6 小時更新公鑰，但 Lambda 閒置時程式是暫停的，不能依賴它準時執行。
// 因此驗證失敗而公鑰已經載入超過 10 分鐘時，重新載入並再驗一次
func (v *Verifier) Verify(ctx context.Context, token string) (Result, error) {
	client, loadedAt, err := v.currentClient()
	if err != nil {
		return Result{}, err
	}
	result := v.check(client, token)
	if result.Accepted || v.now().Sub(loadedAt) <= reloadAge {
		return result, nil
	}
	if client, reloaded := v.reload(ctx, loadedAt); reloaded {
		result = v.check(client, token)
	}
	return result, nil
}

// currentClient 回傳已經載入公鑰的 SDK client，還沒有載入過時先載入
func (v *Verifier) currentClient() (*sdk.Client, time.Time, error) {
	v.mu.Lock()
	defer v.mu.Unlock()
	if v.client == nil {
		if err := v.load(); err != nil {
			return nil, time.Time{}, err
		}
	}
	return v.client, v.loadedAt, nil
}

// reload 重新載入公鑰；另一個請求剛載入過時直接使用它的結果，載入失敗時沿用舊的公鑰
func (v *Verifier) reload(ctx context.Context, seen time.Time) (*sdk.Client, bool) {
	v.mu.Lock()
	defer v.mu.Unlock()
	if !v.loadedAt.Equal(seen) {
		return v.client, true
	}
	if v.now().Before(v.retryFrom) {
		return nil, false
	}
	if err := v.load(); err != nil {
		// 之後的請求只會看到 token 無效，沒有這筆紀錄就分不出是公鑰過期
		v.logger.LogAttrs(ctx, slog.LevelError, "app check key reload failed, using previous keys",
			slog.String("category", err.Category()))
		return nil, false
	}
	return v.client, true
}

// load 下載公鑰並換掉目前的 client，呼叫前要先取得鎖
func (v *Verifier) load() *failure.Error {
	now := v.now()
	if now.Before(v.retryFrom) {
		return failure.New("app-check-keys-unavailable", nil)
	}
	// 下載的公鑰由之後的請求共用，所以不跟著這一個請求取消
	ctx, cancel := context.WithTimeout(context.Background(), loadTimeout)
	defer cancel()
	client, err := newClient(ctx, v.projectID)
	if err != nil {
		v.retryFrom = v.now().Add(retryInterval)
		return failure.New("app-check-keys-unavailable", err)
	}
	v.client, v.loadedAt, v.retryFrom = client, now, time.Time{}
	return nil
}

// newClient 建立 SDK client 並下載公鑰；只驗證 token，不需要服務帳號
func newClient(ctx context.Context, projectID string) (*sdk.Client, error) {
	app, err := firebase.NewApp(ctx, &firebase.Config{ProjectID: projectID}, option.WithoutAuthentication())
	if err != nil {
		return nil, err
	}
	return app.AppCheck(ctx)
}

// check 驗證 token 與它的 App ID；SDK 遇到缺少欄位的 token 會 panic，一律視為無效
func (v *Verifier) check(client *sdk.Client, token string) (result Result) {
	defer func() {
		if recover() != nil {
			result = Result{Rejection: rejectedInvalid}
		}
	}()
	decoded, err := client.VerifyToken(token)
	switch {
	case errors.Is(err, jwt.ErrTokenExpired):
		return Result{Rejection: rejectedExpired}
	case errors.Is(err, sdk.ErrTokenAudience) || errors.Is(err, sdk.ErrTokenIssuer):
		return Result{Rejection: rejectedOtherProject}
	case err != nil:
		return Result{Rejection: rejectedInvalid}
	case !slices.Contains(v.appIDs, decoded.AppID):
		return Result{Rejection: rejectedNotListed}
	}
	return Result{Accepted: true, Platform: platform(decoded.AppID)}
}

// platform 取出 App ID 的平台，格式是 1:<專案編號>:<平台>:<識別碼>
func platform(appID string) string {
	if parts := strings.Split(appID, ":"); len(parts) == 4 {
		return parts[2]
	}
	return "unknown"
}
