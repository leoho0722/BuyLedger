package providerprobe

import (
	"context"
	"net/http"
	"testing"
	"time"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/failure"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/providertest"
)

const token = "example-access-token"

func requireCategory(t *testing.T, err error, category string) {
	t.Helper()
	if err == nil || failure.CategoryOf(err) != category || err.Error() != category {
		t.Fatalf("得到 %v，分類應為 %s", err, category)
	}
}

func TestProbeSendsTheTokenLikeTheApp(t *testing.T) {
	provider := providertest.New(t)
	provider.AnswerModels(http.StatusOK)
	if err := New(provider.URL).Confirm(context.Background(), token); err != nil {
		t.Fatal(err)
	}
	requests := provider.Requests("/v1/models")
	if len(requests) != 1 || requests[0].Method != http.MethodGet || len(requests[0].Body) != 0 {
		t.Fatalf("送出的請求不對：%v", requests)
	}
	header := requests[0].Header
	if header.Get("Authorization") != "Bearer "+token || header.Get("Anthropic-Version") != "2026-10-21" || header.Get("X-Api-Key") != "" {
		t.Fatalf("標頭不對：%v", header)
	}
}

func TestProbeFailuresAreCategorized(t *testing.T) {
	for status, category := range map[int]string{
		http.StatusTemporaryRedirect:   "credential-rejected",
		http.StatusBadRequest:          "credential-rejected",
		http.StatusUnauthorized:        "credential-rejected",
		http.StatusForbidden:           "credential-rejected",
		http.StatusRequestTimeout:      "provider-unavailable",
		http.StatusTooManyRequests:     "provider-unavailable",
		http.StatusInternalServerError: "provider-unavailable",
		529:                            "provider-unavailable",
	} {
		provider := providertest.New(t)
		provider.AnswerModels(status)
		requireCategory(t, New(provider.URL).Confirm(context.Background(), token), category)
		// 轉址後的位置不是我們選的，不可以把 token 送過去
		if redirected := provider.Requests("/redirected"); len(redirected) != 0 {
			t.Fatal("跟隨了轉址")
		}
	}
	requireCategory(t, New("http://127.0.0.1:1").Confirm(context.Background(), token), "unreachable")
}

func TestProbeStopsAtItsDeadline(t *testing.T) {
	provider := providertest.New(t)
	prober := New(provider.URL)
	if prober.timeout != 5*time.Second {
		t.Fatalf("時限是 %v", prober.timeout)
	}
	prober.timeout = 100 * time.Millisecond
	provider.Hang(true)
	requireCategory(t, prober.Confirm(context.Background(), token), "timeout")
}
