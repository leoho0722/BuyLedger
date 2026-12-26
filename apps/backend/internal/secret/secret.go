// Package secret 從 Secrets Manager 讀取 Key
package secret

import (
	"context"
	"strings"
	"time"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/service/secretsmanager"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/failure"
)

// readTimeout 是一次讀取的時限，包含 SDK 的重試
const readTimeout = 5 * time.Second

// Value 是一把 Key 與它在 Secrets Manager 的版本識別碼
type Value struct {
	Key       string
	VersionID string
}

// Reader 讀取一個 secret，不在記憶體保留：使用它的函式最多一小時執行一次，每次都要用最新的 Key
type Reader struct {
	client   *secretsmanager.Client
	secretID string
	timeout  time.Duration
}

// NewReader 建立 Reader，建立時不讀取
func NewReader(client *secretsmanager.Client, secretID string) *Reader {
	return &Reader{client: client, secretID: secretID, timeout: readTimeout}
}

// Read 讀取 Key 與它的版本
func (r *Reader) Read(ctx context.Context) (Value, error) {
	ctx, cancel := context.WithTimeout(ctx, r.timeout)
	defer cancel()
	output, err := r.client.GetSecretValue(ctx, &secretsmanager.GetSecretValueInput{SecretId: aws.String(r.secretID)})
	if err != nil {
		return Value{}, failure.FromAWS(err)
	}
	value := Value{Key: aws.ToString(output.SecretString), VersionID: aws.ToString(output.VersionId)}
	// 不該出現的字元多半是複製錯誤，或把 Key 存成 JSON；送出後只會看到驗證失敗，在這裡擋下才找得到原因
	if value.Key == "" || strings.ContainsFunc(value.Key, func(c rune) bool { return c <= ' ' || c > '~' || c == '{' || c == '"' }) {
		return Value{}, failure.New("malformed-secret", nil)
	}
	return value, nil
}
