// Package secret 從 Secrets Manager 讀取 Key，並在記憶體保留一段時間
package secret

import (
	"context"
	"log/slog"
	"strings"
	"sync"
	"time"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/service/secretsmanager"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/failure"
)

const (
	// maxAge 是 Key 在記憶體保留多久，也就是撤換之後最慢多久生效
	maxAge = 5 * time.Minute

	// retryInterval 是讀取失敗後至少要隔多久才再試，避免每個請求都等到逾時
	retryInterval = 30 * time.Second

	// readTimeout 是一次讀取的時限，包含 SDK 的重試
	readTimeout = 5 * time.Second
)

// Value 是一把 Key 與它在 Secrets Manager 的版本識別碼
type Value struct {
	Key       string
	VersionID string
}

// Reader 讀取一個 secret 並保留在記憶體，每個執行中的程式各自計算
type Reader struct {
	client   *secretsmanager.Client
	secretID string
	logger   *slog.Logger
	now      func() time.Time
	timeout  time.Duration

	mu        sync.Mutex
	value     Value
	loaded    bool
	loadedAt  time.Time
	retryFrom time.Time
	lastError error
}

// NewReader 建立 Reader，建立時不讀取
func NewReader(client *secretsmanager.Client, secretID string, logger *slog.Logger, now func() time.Time) *Reader {
	return &Reader{client: client, secretID: secretID, logger: logger, now: now, timeout: readTimeout}
}

// Get 回傳 Key，記憶體內的值還在 5 分鐘內時不重新讀取
//
// 重新讀取失敗時沿用舊值並記錄；從來沒有讀到時回傳錯誤，30 秒內不再讀取
func (r *Reader) Get(ctx context.Context) (Value, error) {
	r.mu.Lock()
	defer r.mu.Unlock()
	now := r.now()
	if r.loaded && now.Sub(r.loadedAt) < maxAge {
		return r.value, nil
	}
	if now.Before(r.retryFrom) {
		if r.loaded {
			return r.value, nil
		}
		return Value{}, r.lastError
	}
	if err := r.load(ctx); err != nil {
		if !r.loaded {
			return Value{}, err
		}
		r.logger.LogAttrs(ctx, slog.LevelError, "secret reload failed, using previous value",
			slog.String("category", err.Category()))
	}
	return r.value, nil
}

// Refresh 重新讀取 Key，不使用記憶體內的值；失敗時回傳錯誤，不以舊值代替
func (r *Reader) Refresh(ctx context.Context) (Value, error) {
	r.mu.Lock()
	defer r.mu.Unlock()
	if err := r.load(ctx); err != nil {
		return Value{}, err
	}
	return r.value, nil
}

// load 讀取一次並更新記憶體內的值，呼叫前要先取得鎖；失敗時舊值不變
func (r *Reader) load(ctx context.Context) *failure.Error {
	value, err := r.read(ctx)
	if err != nil {
		r.retryFrom, r.lastError = r.now().Add(retryInterval), err
		return err
	}
	r.value, r.loaded, r.loadedAt = value, true, r.now()
	r.retryFrom, r.lastError = time.Time{}, nil
	return nil
}

func (r *Reader) read(ctx context.Context) (Value, *failure.Error) {
	ctx, cancel := context.WithTimeout(ctx, r.timeout)
	defer cancel()
	output, err := r.client.GetSecretValue(ctx, &secretsmanager.GetSecretValueInput{SecretId: aws.String(r.secretID)})
	if err != nil {
		return Value{}, failure.FromAWS(err)
	}
	value := Value{Key: aws.ToString(output.SecretString), VersionID: aws.ToString(output.VersionId)}
	// 不該出現的字元多半是複製錯誤，或把 Key 存成 JSON；發給 App 之後只會看到驗證失敗，在這裡擋下才找得到原因
	if value.Key == "" || strings.ContainsFunc(value.Key, func(c rune) bool { return c <= ' ' || c > '~' || c == '{' || c == '"' }) {
		return Value{}, failure.New("malformed-secret", nil)
	}
	return value, nil
}
