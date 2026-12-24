package secret

import (
	"bytes"
	"context"
	"errors"
	"log/slog"
	"strings"
	"testing"
	"time"

	"github.com/aws/aws-sdk-go-v2/service/secretsmanager"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/awstest"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/failure"
)

const secretID = "example/secret"

var (
	oldValue = Value{Key: "example-old-key", VersionID: "version-1"}
	newValue = Value{Key: "example-new-key", VersionID: "version-2"}
)

type fixture struct {
	server  *awstest.Server
	current time.Time
	log     bytes.Buffer
	reader  *Reader
}

func newFixture(t *testing.T) *fixture {
	t.Helper()
	f := &fixture{server: awstest.New(t), current: time.Unix(1766540000, 0)}
	f.store(oldValue)
	f.reader = NewReader(secretsmanager.NewFromConfig(f.server.Config()), secretID,
		slog.New(slog.NewJSONHandler(&f.log, nil)), func() time.Time { return f.current })
	return f
}

func (f *fixture) store(value Value) {
	f.server.SetSecret(secretID, awstest.Secret{Value: value.Key, VersionID: value.VersionID})
}

func (f *fixture) reads() int { return len(f.server.Calls("GetSecretValue")) }

func (f *fixture) requireGet(t *testing.T, expected Value) {
	t.Helper()
	if value, err := f.reader.Get(context.Background()); err != nil || value != expected {
		t.Fatalf("得到 %+v %v，應為 %+v", value, err, expected)
	}
}

func requireCategory(t *testing.T, err error, category string) {
	t.Helper()
	var known *failure.Error
	if !errors.As(err, &known) || known.Category() != category || strings.Contains(err.Error(), "arn:aws") {
		t.Fatalf("得到 %v，分類應為 %s", err, category)
	}
}

func TestReadsConfiguredSecret(t *testing.T) {
	f := newFixture(t)
	f.requireGet(t, oldValue)
	if calls := f.server.Calls("GetSecretValue"); len(calls) != 1 || calls[0].Input["SecretId"] != secretID {
		t.Fatalf("送出的請求不對：%v", calls)
	}
}

// spectra-scenario: backend-ai-service / The key is replaced
func TestReplacedKeyIsUsedAfterFiveMinutes(t *testing.T) {
	f := newFixture(t)
	f.requireGet(t, oldValue)
	f.store(newValue)
	f.current = f.current.Add(5*time.Minute - time.Second)
	f.requireGet(t, oldValue)
	if f.reads() != 1 {
		t.Fatalf("5 分鐘內讀取了 %d 次", f.reads())
	}
	f.current = f.current.Add(time.Second)
	f.requireGet(t, newValue)
	f.requireGet(t, newValue)
	if f.reads() != 2 {
		t.Fatalf("讀取了 %d 次，應為 2 次", f.reads())
	}
}

// spectra-scenario: backend-ai-service / The secret store is unavailable after the first read
func TestPreviousKeyIsKeptWhenReloadFails(t *testing.T) {
	f := newFixture(t)
	f.requireGet(t, oldValue)
	f.server.Fail("AccessDeniedException")
	f.current = f.current.Add(6 * time.Minute)
	for range 10 {
		f.requireGet(t, oldValue)
	}
	if f.reads() != 2 {
		t.Fatalf("讀取失敗後 30 秒內共讀取 %d 次，應為 2 次", f.reads())
	}
	if !strings.Contains(f.log.String(), `"category":"access-denied"`) || strings.Contains(f.log.String(), "arn:aws") ||
		strings.Contains(f.log.String(), oldValue.Key) {
		t.Fatalf("log 內容不對：%s", f.log.String())
	}
	f.server.Fail("")
	f.store(newValue)
	f.current = f.current.Add(30 * time.Second)
	f.requireGet(t, newValue)
}

// spectra-scenario: backend-ai-service / The secret store has never answered
func TestSecretStoreIsReadOncePerThirtySecondsWithoutKey(t *testing.T) {
	f := newFixture(t)
	f.server.Hang(true)
	f.reader.timeout = 50 * time.Millisecond
	for range 10 {
		_, err := f.reader.Get(context.Background())
		requireCategory(t, err, "timeout")
		f.current = f.current.Add(time.Second)
	}
	if f.reads() != 1 {
		t.Fatalf("10 秒內讀取了 %d 次，應為 1 次", f.reads())
	}
	f.server.Hang(false)
	f.reader.timeout = 5 * time.Second
	f.current = f.current.Add(20 * time.Second)
	f.requireGet(t, oldValue)
}

func TestReadTimeoutIsFiveSeconds(t *testing.T) {
	if f := newFixture(t); f.reader.timeout != 5*time.Second {
		t.Fatalf("時限是 %v", f.reader.timeout)
	}
}

// 複製錯誤的 Key 不可以發給 App，也不可以取代還能用的舊值
func TestMalformedKeyIsAFailedRead(t *testing.T) {
	for name, content := range map[string]string{
		"空字串": "", "結尾有換行": "example-key\n", "開頭有空白": " example-key", "中間有空白": "example key",
		"定位字元": "example\tkey", "控制字元": "example\x00key", "全形空白": "example　key", "刪除字元": "example\x7fkey",
		"看不見的字元": "example\u200bkey", "JSON 格式": `{"key":"example-key"}`, "帶引號": `"example-key"`,
	} {
		t.Run(name, func(t *testing.T) {
			f := newFixture(t)
			f.store(Value{content, "version-2"})
			_, err := f.reader.Get(context.Background())
			requireCategory(t, err, "malformed-secret")

			f = newFixture(t)
			f.requireGet(t, oldValue)
			f.store(Value{content, "version-2"})
			f.current = f.current.Add(5 * time.Minute)
			f.requireGet(t, oldValue)
		})
	}
}

func TestMissingSecretIsCategorized(t *testing.T) {
	f := newFixture(t)
	f.reader.secretID = "example/other"
	_, err := f.reader.Get(context.Background())
	requireCategory(t, err, "not-found")
}

// 部署流程換上新的 Key 之後，強制查詢要用到剛寫入的版本
func TestRefreshIgnoresCachedKey(t *testing.T) {
	f := newFixture(t)
	f.requireGet(t, oldValue)
	f.store(newValue)
	if value, err := f.reader.Refresh(context.Background()); err != nil || value != newValue {
		t.Fatalf("得到 %+v %v，應為 %+v", value, err, newValue)
	}
	f.requireGet(t, newValue)
	if f.reads() != 2 {
		t.Fatalf("讀取了 %d 次，應為 2 次", f.reads())
	}

	// 重新讀取失敗時不可以拿舊值充數，否則部署流程會以為新的 Key 有效
	f.server.Fail("AccessDeniedException")
	_, err := f.reader.Refresh(context.Background())
	requireCategory(t, err, "access-denied")
	f.server.Fail("")
	if value, err := f.reader.Refresh(context.Background()); err != nil || value != newValue {
		t.Fatalf("強制讀取不受 30 秒間隔限制：%+v %v", value, err)
	}
}
