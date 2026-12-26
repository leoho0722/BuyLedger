package main

import (
	"context"
	"log/slog"
	"time"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/accesstoken"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/failure"
)

const (
	// credentialCheckName 是部署流程要求檢查時，事件內 check 的值
	credentialCheckName = "ai-credential"

	// minimumRuleLifetime 是新換的 token 至少要剩多久；規則應該設成 3,600 秒，扣掉換發花的時間
	minimumRuleLifetime = 3500 * time.Second
)

// checkResult 是檢查的結果，部署流程依分類決定要不要繼續
type checkResult struct {
	Status   string `json:"status"`
	Category string `json:"category,omitempty"`
}

// credentialCheck 重新換一個 token 並確認供應商接受它，不使用發給 App 的那一個
type credentialCheck struct {
	exchange func(context.Context) (accesstoken.Token, error)
	confirm  func(context.Context, string) error
	logger   *slog.Logger
	now      func() time.Time
}

// run 執行一次檢查；失敗的等級低於 ERROR，不會計入警報，部署流程自己會通知
func (c credentialCheck) run(ctx context.Context) checkResult {
	err := c.attempt(ctx)
	if err == nil {
		return checkResult{Status: "ok"}
	}
	category := failure.CategoryOf(err)
	c.logger.LogAttrs(ctx, slog.LevelWarn, "ai credential check failed", slog.String("category", category))
	return checkResult{Status: "failed", Category: category}
}

func (c credentialCheck) attempt(ctx context.Context) (err error) {
	defer func() {
		if recover() != nil {
			// recover 的值可能帶有 token，只回報發生過
			err = failure.New("panic", nil)
		}
	}()
	token, err := c.exchange(ctx)
	if err != nil {
		return err
	}
	if token.ExpiresAt.Sub(c.now()) < minimumRuleLifetime {
		return failure.New(failure.ShortLifetime, nil)
	}
	return c.confirm(ctx, token.Value)
}
