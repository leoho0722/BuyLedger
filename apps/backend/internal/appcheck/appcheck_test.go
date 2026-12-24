package appcheck

import (
	"bytes"
	"context"
	"log/slog"
	"strings"
	"testing"
	"time"

	"github.com/golang-jwt/jwt/v4"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/appchecktest"
)

// clock 是測試控制的時間
type clock struct{ current time.Time }

func (c *clock) now() time.Time                 { return c.current }
func (c *clock) advance(duration time.Duration) { c.current = c.current.Add(duration) }

type fixture struct {
	first, second appchecktest.Key
	server        *appchecktest.Server
	clock         *clock
	log           bytes.Buffer
	verifier      *Verifier
}

func newFixture(t *testing.T) *fixture {
	t.Helper()
	f := &fixture{
		first:  appchecktest.NewKey(t, "first"),
		second: appchecktest.NewKey(t, "second"),
		clock:  &clock{time.Unix(1766540000, 0)},
	}
	f.server = appchecktest.New(t, f.first)
	verifier, err := New(appchecktest.ProjectID, []string{"1:1:android:other", appchecktest.AppID},
		slog.New(slog.NewJSONHandler(&f.log, nil)), f.clock.now)
	if err != nil {
		t.Fatal(err)
	}
	f.verifier = verifier
	return f
}

func (f *fixture) result(t *testing.T, token string) Result {
	t.Helper()
	result, err := f.verifier.Verify(context.Background(), token)
	if err != nil {
		t.Fatalf("Verify 回傳錯誤：%v", err)
	}
	return result
}

func (f *fixture) verify(t *testing.T, token string) bool {
	t.Helper()
	return f.result(t, token).Accepted
}

// spectra-scenario: backend-api-access / A genuine app instance calls a route
func TestValidTokenIsAccepted(t *testing.T) {
	f := newFixture(t)
	if result := f.result(t, appchecktest.Token(t, f.first, nil)); result != (Result{Accepted: true, Platform: "ios"}) {
		t.Fatalf("有效的 token 得到 %+v", result)
	}
}

// spectra-scenario: backend-api-access / A request without a usable token / verification outcomes
func TestUnusableTokensAreRejected(t *testing.T) {
	f := newFixture(t)
	impostor := appchecktest.NewKey(t, f.first.ID)
	unsigned, err := jwt.NewWithClaims(jwt.SigningMethodNone, jwt.MapClaims{"sub": appchecktest.AppID}).
		SignedString(jwt.UnsafeAllowNoneSignatureType)
	if err != nil {
		t.Fatal(err)
	}
	symmetric := jwt.NewWithClaims(jwt.SigningMethodHS256, jwt.MapClaims{"sub": appchecktest.AppID})
	symmetric.Header["kid"] = f.first.ID
	forged, err := symmetric.SignedString(f.first.Private.N.Bytes())
	if err != nil {
		t.Fatal(err)
	}
	change := func(name string, value any) string {
		return appchecktest.Token(t, f.first, func(claims jwt.MapClaims, _ map[string]any) {
			if value == nil {
				delete(claims, name)
				return
			}
			claims[name] = value
		})
	}
	cases := []struct{ name, token, rejection string }{
		{"任意文字", "random text", "token-invalid"},
		{"空字串", "", "token-invalid"},
		{"不認得的金鑰", appchecktest.Token(t, f.second, nil), "token-invalid"},
		{"同一個金鑰代號的別把鑰", appchecktest.Token(t, impostor, nil), "token-invalid"},
		{"一秒前過期", change("exp", time.Now().Add(-time.Second).Unix()), "token-expired"},
		{"別的專案", change("aud", []string{"projects/another-project"}), "token-other-project"},
		{"別的簽發者", change("iss", "https://securetoken.google.com/example-project"), "token-other-project"},
		{"不在清單的 App", change("sub", "1:1234567890:ios:ffffffffffffffff"), "app-not-listed"},
		{"沒有 App ID", change("sub", nil), "token-invalid"},
		{"沒有期限", change("exp", nil), "token-invalid"},
		{"沒有對象", change("aud", nil), "token-invalid"},
		{"對象不是清單", change("aud", "projects/"+appchecktest.ProjectID), "token-invalid"},
		{"沒有簽發者", change("iss", nil), "token-invalid"},
		{"沒有簽章", unsigned, "token-invalid"},
		{"對稱式簽章", forged, "token-invalid"},
		{"類型不是 JWT", appchecktest.Token(t, f.first, func(_ jwt.MapClaims, header map[string]any) { header["typ"] = "other" }), "token-invalid"},
	}
	for _, test := range cases {
		if result := f.result(t, test.token); result != (Result{Rejection: test.rejection}) {
			t.Errorf("%s：得到 %+v，應為 %s", test.name, result, test.rejection)
		}
	}
}

// spectra-scenario: backend-api-access / A request without a usable token / verification outcomes
func TestMissingKeysAreReportedAsUnavailable(t *testing.T) {
	f := newFixture(t)
	f.server.Fail()
	valid := appchecktest.Token(t, f.first, nil)
	for range 10 {
		if _, err := f.verifier.Verify(context.Background(), valid); err == nil {
			t.Fatal("沒有公鑰時應該回傳錯誤")
		} else if strings.Contains(err.Error(), "http") {
			t.Fatalf("錯誤不應該帶有網址：%v", err)
		}
	}
	if count := f.server.Downloads(); count != 1 {
		t.Fatalf("5 秒內下載了 %d 次，應為 1 次", count)
	}

	f.server.SetKeys(f.first)
	f.clock.advance(4 * time.Second)
	if _, err := f.verifier.Verify(context.Background(), valid); err == nil {
		t.Fatal("5 秒內不應該重試")
	}
	f.clock.advance(time.Second)
	if !f.verify(t, valid) {
		t.Fatal("5 秒後應該重試並通過")
	}
}

// spectra-scenario: backend-api-access / Firebase rotates its signing key
func TestRotatedKeyIsLoadedAfterTenMinutes(t *testing.T) {
	f := newFixture(t)
	f.verify(t, appchecktest.Token(t, f.first, nil))
	f.server.SetKeys(f.second)

	f.clock.advance(10 * time.Minute)
	if f.verify(t, appchecktest.Token(t, f.second, nil)) || f.server.Downloads() != 1 {
		t.Fatal("公鑰剛好 10 分鐘時不應該重新下載")
	}
	f.clock.advance(time.Minute)
	if !f.verify(t, appchecktest.Token(t, f.second, nil)) {
		t.Fatal("新金鑰簽的 token 應該通過")
	}
	if count := f.server.Downloads(); count != 2 {
		t.Fatalf("下載了 %d 次，應為 2 次", count)
	}
}

// 重新下載失敗時沿用舊公鑰，舊金鑰簽的 token 仍然有效，也不會每個請求都重試
func TestFailedReloadKeepsPreviousKeys(t *testing.T) {
	f := newFixture(t)
	f.verify(t, appchecktest.Token(t, f.first, nil))
	f.server.Fail()
	f.clock.advance(11 * time.Minute)
	for range 10 {
		if f.verify(t, "random text") {
			t.Fatal("無效的 token 不應該通過")
		}
	}
	if count := f.server.Downloads(); count != 2 {
		t.Fatalf("下載了 %d 次，應為 2 次", count)
	}
	if !f.verify(t, appchecktest.Token(t, f.first, nil)) {
		t.Fatal("舊公鑰應該還能使用")
	}

	// 沒有這筆紀錄時，公鑰過期和偽造的 token 在 log 看起來一樣；只有真的下載時才記錄
	if count := strings.Count(f.log.String(), `"level":"ERROR"`); count != 1 ||
		!strings.Contains(f.log.String(), `"category":"app-check-keys-unavailable"`) || strings.Contains(f.log.String(), "http") {
		t.Fatalf("log 內容不對：%s", f.log.String())
	}
}

// spectra-scenario: backend-api-access / Repeated invalid tokens do not cause repeated key downloads
func TestInvalidTokensDoNotDownloadKeys(t *testing.T) {
	f := newFixture(t)
	f.verify(t, appchecktest.Token(t, f.first, nil))
	f.clock.advance(time.Minute)
	before := f.server.Downloads()
	unknown := appchecktest.Token(t, f.second, nil)
	for range 100 {
		if f.verify(t, unknown) {
			t.Fatal("無效的 token 不應該通過")
		}
	}
	if count := f.server.Downloads() - before; count != 0 {
		t.Fatalf("下載了 %d 次，應為 0 次", count)
	}
}

func TestIncompleteConfigurationIsRejected(t *testing.T) {
	cases := map[string]struct {
		project string
		appIDs  []string
	}{
		"沒有專案":         {"", []string{appchecktest.AppID}},
		"沒有 App ID":    {appchecktest.ProjectID, nil},
		"App ID 有空字串":  {appchecktest.ProjectID, []string{appchecktest.AppID, ""}},
		"App ID 前後有空白": {appchecktest.ProjectID, []string{" " + appchecktest.AppID}},
	}
	for name, test := range cases {
		if _, err := New(test.project, test.appIDs, slog.New(slog.DiscardHandler), time.Now); err == nil {
			t.Errorf("%s：應該回傳錯誤", name)
		}
	}
}
