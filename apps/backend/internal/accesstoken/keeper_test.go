package accesstoken

import (
	"context"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/providertest"
)

func (f *fixture) requireToken(t *testing.T, value string, remaining int) {
	t.Helper()
	token, err := f.keeper.Token(context.Background())
	if err != nil || token.Value != value || token.ExpiresAt.Sub(f.clock.now()) != time.Duration(remaining)*time.Second {
		t.Fatalf("得到 %+v %v，應為 %s，剩 %d 秒", token, err, value, remaining)
	}
}

// failures 是 log 內換發失敗的筆數
func (f *fixture) failures() int {
	return strings.Count(f.log.String(), `"msg":"access token exchange failed"`)
}

// spectra-scenario: backend-ai-service / Ten apps request a credential at the same time
func TestConcurrentRequestsShareOneExchange(t *testing.T) {
	f := newFixture(t)
	f.provider.BeforeAnswer(func() { time.Sleep(50 * time.Millisecond) })
	var group sync.WaitGroup
	values := make([]string, 10)
	for index := range values {
		group.Go(func() {
			token, _ := f.keeper.Token(context.Background())
			values[index] = token.Value
		})
	}
	group.Wait()
	for _, value := range values {
		if value != providertest.AccessToken(1) {
			t.Fatalf("得到不同的 token：%v", values)
		}
	}
	if f.provider.Exchanges() != 1 {
		t.Fatalf("換發了 %d 次，應為 1 次", f.provider.Exchanges())
	}
}

// spectra-scenario: backend-ai-service / Half of the lifetime has passed / remaining lifetime of the token in memory
// spectra-scenario: backend-ai-service / The AI provider is unavailable after the first exchange
// spectra-scenario: backend-ai-service / The attempt uses up the remaining lifetime
func TestTokenInMemoryIsRenewedBelowHalfOfItsLifetime(t *testing.T) {
	first, second := providertest.AccessToken(1), providertest.AccessToken(2)
	for _, test := range []struct {
		name      string
		remaining int
		exchange  string
		takes     int
		want      string
		left      int
		attempts  int
	}{
		{"剩一半", 1800, "成功", 1, first, 1800, 0},
		{"剩不到一半", 1799, "成功", 1, second, 3599, 1},
		{"剩不到一半而供應商拒絕", 1799, "拒絕", 1, first, 1798, 1},
		{"供應商沒有回應", 1000, "沒有回應", 5, first, 995, 1},
		{"剩 301 秒", 301, "拒絕", 1, first, 300, 1},
		{"剩 300 秒", 300, "拒絕", 1, first, 299, 1},
		{"等待時用掉剩餘時間", 303, "沒有回應", 5, first, 298, 1},
	} {
		t.Run(test.name, func(t *testing.T) {
			f := newFixture(t)
			f.requireToken(t, first, 3600)
			f.clock.advance(time.Duration(3600-test.remaining) * time.Second)
			f.provider.BeforeAnswer(func() { f.clock.advance(time.Duration(test.takes) * time.Second) })
			switch test.exchange {
			case "拒絕":
				f.rejectExchange()
			case "沒有回應":
				f.exchanger.timeout = 100 * time.Millisecond
				f.provider.Hang(true)
			}
			f.requireToken(t, test.want, test.left)
			if attempts := f.provider.Exchanges() - 1; attempts != test.attempts {
				t.Fatalf("換發了 %d 次，應為 %d 次", attempts, test.attempts)
			}
			wantFailures := 0
			if test.exchange != "成功" {
				wantFailures = 1
			}
			if f.failures() != wantFailures {
				t.Fatalf("記錄了 %d 筆失敗，應為 %d 筆：%s", f.failures(), wantFailures, f.log.String())
			}
			requireNothingSecret(t, f.log.String())
		})
	}
}

// spectra-scenario: backend-ai-service / The AI provider has never answered
func TestExchangeIsAttemptedOncePerThirtySeconds(t *testing.T) {
	f := newFixture(t)
	f.rejectExchange()
	for range 10 {
		_, err := f.keeper.Token(context.Background())
		requireCategory(t, err, "no-token")
		f.clock.advance(time.Second)
	}
	if f.provider.Exchanges() != 1 || strings.Count(f.log.String(), "exchange-rejected") != 1 || f.failures() != 1 {
		t.Fatalf("換發了 %d 次，log：%s", f.provider.Exchanges(), f.log.String())
	}
	if !strings.Contains(f.log.String(), `"level":"ERROR"`) {
		t.Fatalf("警報只計入 ERROR：%s", f.log.String())
	}
	requireNothingSecret(t, f.log.String())

	f.clock.advance(19 * time.Second)
	_, err := f.keeper.Token(context.Background())
	requireCategory(t, err, "no-token")
	if f.provider.Exchanges() != 1 {
		t.Fatal("30 秒內又換發了一次")
	}
	f.provider.AnswerExchange(providertest.Response{})
	f.clock.advance(time.Second)
	f.requireToken(t, providertest.AccessToken(1), 3600)
	if f.failures() != 1 {
		t.Fatalf("成功之後不應該再記錄失敗：%s", f.log.String())
	}
}

// 供應商沒有回應時，等待的 5 秒不算在 30 秒內
func TestRetryIntervalStartsWhenTheAttemptEnds(t *testing.T) {
	f := newFixture(t)
	f.provider.BeforeAnswer(func() { f.clock.advance(5 * time.Second) })
	f.rejectExchange()
	for _, step := range []struct {
		advance  time.Duration
		attempts int
	}{{0, 1}, {29 * time.Second, 1}, {time.Second, 2}} {
		f.clock.advance(step.advance)
		_, err := f.keeper.Token(context.Background())
		requireCategory(t, err, "no-token")
		if f.provider.Exchanges() != step.attempts {
			t.Fatalf("再過 %v 之後換發了 %d 次，應為 %d 次", step.advance, f.provider.Exchanges(), step.attempts)
		}
	}
}

// 沿用記憶體內的 token 時也一樣，30 秒內不再嘗試，之後每次失敗各記一筆
func TestEveryFailedAttemptIsLoggedOnce(t *testing.T) {
	f := newFixture(t)
	f.requireToken(t, providertest.AccessToken(1), 3600)
	f.clock.advance(2000 * time.Second)
	f.rejectExchange()
	for step := range 61 {
		f.requireToken(t, providertest.AccessToken(1), 1600-step)
		f.clock.advance(time.Second)
	}
	if f.failures() != 3 || f.provider.Exchanges() != 4 {
		t.Fatalf("失敗 %d 筆、換發 %d 次，應為 3 筆、4 次", f.failures(), f.provider.Exchanges())
	}
}

// spectra-scenario: backend-ai-service / The federation rule grants more than calling models
func TestTokenWithAnotherPermissionIsDiscarded(t *testing.T) {
	f := newFixture(t)
	f.provider.AnswerExchange(providertest.Response{Status: 200, Body: providertest.TokenBody(
		providertest.AccessToken(1), map[string]any{"scope": "workspace:developer"})})
	token, err := f.keeper.Token(context.Background())
	requireCategory(t, err, "no-token")
	if token != (Token{}) || !strings.Contains(f.log.String(), `"category":"wrong-scope"`) {
		t.Fatalf("得到 %+v，log：%s", token, f.log.String())
	}
	requireNothingSecret(t, f.log.String())

	// 權限改正後，之前的 token 不會再出現
	f.provider.AnswerExchange(providertest.Response{})
	f.clock.advance(30 * time.Second)
	f.requireToken(t, providertest.AccessToken(1), 3600)
}

// Lambda 暫停很久之後才收到下一個請求，記憶體內的 token 已經過期
func TestExpiredTokenIsReplacedAfterASuspension(t *testing.T) {
	f := newFixture(t)
	f.requireToken(t, providertest.AccessToken(1), 3600)
	f.clock.advance(3 * time.Hour)
	f.requireToken(t, providertest.AccessToken(2), 3600)

	f.clock.advance(3 * time.Hour)
	f.rejectExchange()
	token, err := f.keeper.Token(context.Background())
	requireCategory(t, err, "no-token")
	if token != (Token{}) {
		t.Fatalf("回傳了過期的 token：%+v", token)
	}
}
