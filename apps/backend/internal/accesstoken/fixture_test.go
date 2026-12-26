package accesstoken

import (
	"bytes"
	"errors"
	"log/slog"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/service/sts"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/awstest"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/failure"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/providertest"
)

// clock 是測試的時鐘，假端點會在另一個 goroutine 推進它
type clock struct {
	mu      sync.Mutex
	current time.Time
}

func (c *clock) now() time.Time {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.current
}

func (c *clock) advance(duration time.Duration) {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.current = c.current.Add(duration)
}

type fixture struct {
	aws       *awstest.Server
	provider  *providertest.Server
	clock     *clock
	log       bytes.Buffer
	exchanger *Exchanger
	keeper    *Keeper
}

func newFixture(t *testing.T) *fixture {
	t.Helper()
	f := &fixture{aws: awstest.New(t), provider: providertest.New(t), clock: &clock{current: time.Unix(1766540000, 0)}}
	config := f.aws.Config()
	// 分類由第一次的錯誤決定，測試不等待 SDK 重試的間隔
	config.Retryer = func() aws.Retryer { return aws.NopRetryer{} }
	f.exchanger = NewExchanger(sts.NewFromConfig(config), f.provider.URL,
		Rule{ID: providertest.RuleID, OrganizationID: providertest.OrganizationID}, f.clock.now)
	f.keeper = NewKeeper(f.exchanger, slog.New(slog.NewJSONHandler(&f.log, nil)), f.clock.now)
	return f
}

// rejectExchange 讓供應商之後都拒絕換發
func (f *fixture) rejectExchange() {
	f.provider.AnswerExchange(providertest.Response{Status: 401, Body: providertest.ErrorBody})
}

func requireCategory(t *testing.T, err error, category string) {
	t.Helper()
	var known *failure.Error
	if !errors.As(err, &known) || known.Category() != category || err.Error() != category {
		t.Fatalf("得到 %v，分類應為 %s", err, category)
	}
}

// requireNothingSecret 確認輸出沒有 JWT、token、識別碼與雲端資源的名稱
func requireNothingSecret(t *testing.T, output string) {
	t.Helper()
	for _, secret := range []string{
		"example-identity-token", "example-access-token", providertest.RuleID, providertest.OrganizationID, "arn:aws",
	} {
		if strings.Contains(output, secret) {
			t.Fatalf("輸出含有 %q：%s", secret, output)
		}
	}
}
