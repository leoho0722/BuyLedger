package accesstoken

import (
	"context"
	"log/slog"
	"sync"
	"time"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/failure"
)

const (
	// renewBelow 是剩餘多久以下就換新，也就是 token 期限的一半
	renewBelow = 30 * time.Minute

	// retryInterval 是換發失敗後至少要隔多久才再試，避免每個請求都等到逾時
	retryInterval = 30 * time.Second
)

// Keeper 在記憶體保留一個 token 給所有請求使用，每個執行中的程式各自計算
type Keeper struct {
	exchanger *Exchanger
	logger    *slog.Logger
	now       func() time.Time

	mu        sync.Mutex
	token     Token
	retryFrom time.Time
}

// NewKeeper 建立 Keeper，建立時不換發；now 不可以帶單調時鐘，Lambda 暫停時它不一定前進
func NewKeeper(exchanger *Exchanger, logger *slog.Logger, now func() time.Time) *Keeper {
	return &Keeper{exchanger: exchanger, logger: logger, now: now}
}

// Token 回傳記憶體內的 token，剩不到一半時先換新；同時的請求等待同一次換發
//
// 換發失敗時回傳還沒過期的那一個，它可能即將到期，發給 App 之前要檢查剩餘時間。
// 換發的失敗在這裡記錄，回傳的錯誤只代表沒有 token 可用
func (k *Keeper) Token(ctx context.Context) (Token, error) {
	k.mu.Lock()
	defer k.mu.Unlock()
	now := k.now()
	if k.token.ExpiresAt.Sub(now) >= renewBelow {
		return k.token, nil
	}
	if !now.Before(k.retryFrom) {
		token, err := k.exchanger.Exchange(ctx)
		if err == nil {
			k.token = token
			return token, nil
		}
		k.retryFrom = k.now().Add(retryInterval)
		k.logger.LogAttrs(ctx, slog.LevelError, "access token exchange failed", slog.String("category", failure.CategoryOf(err)))
	}
	if !k.token.ExpiresAt.After(k.now()) {
		return Token{}, failure.New("no-token", nil)
	}
	return k.token, nil
}
