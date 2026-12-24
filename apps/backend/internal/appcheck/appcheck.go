// Package appcheck 驗證 Firebase App Check token
//
// 簽章、期限、簽發者與對象由官方 SDK 檢查；SDK 不檢查 App ID，所以另以允許清單比對
package appcheck

import (
	"context"
	"errors"
	"slices"
	"strings"
	"sync"
	"time"

	firebase "firebase.google.com/go/v4"
	sdk "firebase.google.com/go/v4/appcheck"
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

// Verifier 驗證 token 的簽章、期限、簽發者、對象與 App ID
type Verifier struct {
	projectID string
	appIDs    []string
	now       func() time.Time

	mu        sync.Mutex
	client    *sdk.Client
	loadedAt  time.Time
	retryFrom time.Time
}

// New 建立 Verifier；專案或允許的 App ID 是空的時候回傳錯誤
func New(projectID string, appIDs []string, now func() time.Time) (*Verifier, error) {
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
	return &Verifier{projectID: projectID, appIDs: slices.Clone(appIDs), now: now}, nil
}

// Verify 回報 token 是否有效；還沒有取得公鑰時回傳錯誤，不代表 token 無效
//
// SDK 在背景每 6 小時更新公鑰，但 Lambda 閒置時程式是暫停的，不能依賴它準時執行。
// 因此驗證失敗而公鑰已經載入超過 10 分鐘時，重新載入並再驗一次
func (v *Verifier) Verify(_ context.Context, token string) (bool, error) {
	client, loadedAt, err := v.currentClient()
	if err != nil {
		return false, err
	}
	if v.accepts(client, token) {
		return true, nil
	}
	if v.now().Sub(loadedAt) <= reloadAge {
		return false, nil
	}
	client, reloaded := v.reload(loadedAt)
	return reloaded && v.accepts(client, token), nil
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
func (v *Verifier) reload(seen time.Time) (*sdk.Client, bool) {
	v.mu.Lock()
	defer v.mu.Unlock()
	if v.loadedAt.Equal(seen) {
		if err := v.load(); err != nil {
			return nil, false
		}
	}
	return v.client, true
}

// load 下載公鑰並換掉目前的 client，呼叫前要先取得鎖
func (v *Verifier) load() error {
	now := v.now()
	if now.Before(v.retryFrom) {
		return failure.New("app-check-keys-unavailable", nil)
	}
	// 不用請求的 context：它在請求結束時取消，SDK 可能還在使用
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

// accepts 驗證 token 與它的 App ID；SDK 遇到缺少欄位的 token 會 panic，一律視為無效
func (v *Verifier) accepts(client *sdk.Client, token string) (accepted bool) {
	defer func() {
		if recover() != nil {
			accepted = false
		}
	}()
	decoded, err := client.VerifyToken(token)
	return err == nil && slices.Contains(v.appIDs, decoded.AppID)
}
