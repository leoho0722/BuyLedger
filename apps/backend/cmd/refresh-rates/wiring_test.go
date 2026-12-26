package main

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"io"
	"maps"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"reflect"
	"slices"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/aws/aws-lambda-go/lambda"
	"github.com/aws/aws-lambda-go/lambda/messages"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/awstest"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/lambdaenv"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/rates"
)

const (
	table    = "example-table"
	secretID = "buyledger/backend/example/exchange-rate"
	oldKey   = "example-old-key-not-real"
	newKey   = "example-new-key-not-real"
)

func environment() map[string]string {
	return map[string]string{"RATES_TABLE": table, "EXCHANGE_RATE_SECRET_ID": secretID}
}

// upstream 是假的匯率供應商，記錄每次查詢所帶的標頭
type upstream struct {
	mu        sync.Mutex
	headers   []string
	ratesBody string
}

func (u *upstream) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	u.mu.Lock()
	defer u.mu.Unlock()
	u.headers = append(u.headers, r.Header.Get("Authorization"))
	if strings.HasSuffix(r.URL.Path, "/codes") {
		_, _ = io.WriteString(w, `{"result":"success","supported_codes":[["TWD","New Taiwan Dollar"],["JPY","Japanese Yen"]]}`)
		return
	}
	_, _ = io.WriteString(w, u.ratesBody)
}

type fixture struct {
	aws      *awstest.Server
	upstream *upstream
	log      bytes.Buffer
	handler  lambda.Handler
}

func newFixture(t *testing.T) *fixture {
	t.Helper()
	f := &fixture{aws: awstest.New(t), upstream: &upstream{
		ratesBody: `{"result":"success","time_last_update_unix":1766534401,"time_next_update_unix":4102444800,
			"base_code":"TWD","conversion_rates":{"TWD":1,"JPY":4.7123}}`,
	}}
	server := httptest.NewServer(f.upstream)
	t.Cleanup(server.Close)
	f.aws.SetSecret(secretID, awstest.Secret{Value: oldKey, VersionID: "version-old"})
	values := environment()
	run, err := newRun(f.aws.Config(), server.URL, func(name string) string { return values[name] },
		lambdaenv.NewLogger(&f.log), func() time.Time { return time.Unix(1766540000, 0) })
	if err != nil {
		t.Fatal(err)
	}
	f.handler = lambda.NewHandler(run)
	return f
}

// invoke 以 Lambda 收到的 JSON 執行一次，成功與失敗都從輸出的文字解析報告
func (f *fixture) invoke(t *testing.T, payload string) (rates.Report, bool) {
	t.Helper()
	output, err := f.handler.Invoke(context.Background(), []byte(payload))
	if err != nil {
		var response messages.InvokeResponse_Error
		if !errors.As(err, &response) || response.Type != "RefreshFailed" {
			t.Fatalf("失敗的格式不對：%v", err)
		}
		output = []byte(response.Message)
	}
	var report rates.Report
	if decodeErr := json.Unmarshal(output, &report); decodeErr != nil {
		t.Fatalf("報告不是 JSON：%s", output)
	}
	return report, err == nil
}

func (f *fixture) requireCleanLog(t *testing.T) {
	t.Helper()
	for _, text := range []string{oldKey, newKey, secretID, table, awstest.ResourceName, "not authorized"} {
		if strings.Contains(f.log.String(), text) {
			t.Fatalf("log 含有 %q", text)
		}
	}
}

// requireCause 確認 log 寫出內部失敗的原因：分類是 internal 時，操作手冊要靠它排查
func (f *fixture) requireCause(t *testing.T, cause string) {
	t.Helper()
	if !strings.Contains(f.log.String(), `"cause":"`+cause+`"`) {
		t.Fatalf("log 沒有原因 %s：%s", cause, f.log.String())
	}
}

// 部署流程寫入新的 Key 後強制執行，結果要能證明用的是剛寫入的版本
func TestForcedRunUsesTheNewestKeyAndReportsItsVersion(t *testing.T) {
	f := newFixture(t)
	report, succeeded := f.invoke(t, `{}`)
	if !succeeded || report.KeyVersionID != "version-old" {
		t.Fatalf("第一次執行得到 %+v", report)
	}
	f.aws.SetSecret(secretID, awstest.Secret{Value: newKey, VersionID: "version-new"})

	report, succeeded = f.invoke(t, `{}`)
	if !succeeded || report.KeyVersionID != "" || len(f.upstream.headers) != 2 {
		t.Fatalf("資料還沒到期時得到 %+v，查詢了 %d 次", report, len(f.upstream.headers))
	}

	report, succeeded = f.invoke(t, `{"force":true}`)
	if !succeeded || report.KeyVersionID != "version-new" {
		t.Fatalf("強制執行得到 %+v", report)
	}
	if want := []string{"Bearer " + newKey, "Bearer " + newKey}; !reflect.DeepEqual(f.upstream.headers[2:], want) {
		t.Fatal("強制執行沒有使用新的 Key")
	}
	f.requireCleanLog(t)
}

// 定時執行之間隔一小時以上，撤換後的下一次就要用新的 Key，不必等執行個體更換
func TestEveryRunReadsTheKeyAgain(t *testing.T) {
	f := newFixture(t)
	f.upstream.ratesBody = strings.Replace(f.upstream.ratesBody, "4102444800", "1766539999", 1)
	for _, value := range []awstest.Secret{{Value: oldKey, VersionID: "version-old"}, {Value: newKey, VersionID: "version-new"}} {
		f.aws.SetSecret(secretID, value)
		if report, succeeded := f.invoke(t, `{}`); !succeeded || report.KeyVersionID != value.VersionID {
			t.Fatalf("得到成功 %v %+v，應使用 %s", succeeded, report, value.VersionID)
		}
	}
	// 只有 Key 讀不到、資料表正常時以失敗結束，不使用上一次的 Key
	sent := len(f.upstream.headers)
	f.aws.Fail("AccessDeniedException", "GetSecretValue")
	report, succeeded := f.invoke(t, `{}`)
	want := rates.ItemReport{ID: "rates#TWD", Outcome: rates.OutcomeFailed, Category: "internal", HasStoredData: true}
	if succeeded || report.KeyVersionID != "" || len(report.Items) == 0 || report.Items[0] != want {
		t.Fatalf("讀不到 Key 時得到成功 %v %+v", succeeded, report)
	}
	if reads := len(f.aws.Calls("GetSecretValue")); reads != 3 || len(f.upstream.headers) != sent {
		t.Fatalf("讀取 Key %d 次，讀不到之後查詢了 %d 次", reads, len(f.upstream.headers)-sent)
	}
	f.requireCause(t, "access-denied")
	f.requireCleanLog(t)
}

// spectra-scenario: backend-exchange-rates / The provider reports an exhausted quota
func TestFailedRunReportsEveryItem(t *testing.T) {
	f := newFixture(t)
	if report, succeeded := f.invoke(t, `{}`); !succeeded {
		t.Fatalf("第一次執行得到 %+v", report)
	}
	f.upstream.ratesBody = `{"result":"error","error-type":"quota-reached"}`
	report, succeeded := f.invoke(t, `{"force":true}`)
	want := []rates.ItemReport{
		{ID: "rates#TWD", Outcome: rates.OutcomeFailed, Category: "quota-reached", HasStoredData: true},
		{ID: "currencies", Outcome: rates.OutcomeUpdated, HasStoredData: true},
	}
	if succeeded || !reflect.DeepEqual(report.Items, want) {
		t.Fatalf("得到成功 %v %+v", succeeded, report.Items)
	}
	f.requireCleanLog(t)
}

func TestDeniedSecretIsReportedWithoutItsName(t *testing.T) {
	f := newFixture(t)
	f.aws.Fail("AccessDeniedException", "GetSecretValue")
	report, succeeded := f.invoke(t, `{"force":true}`)
	if succeeded || len(report.Items) != 2 || report.Items[0].Category != "internal" {
		t.Fatalf("得到成功 %v %+v", succeeded, report)
	}
	f.requireCause(t, "access-denied")
	f.requireCleanLog(t)
}

func TestStartupRejectsIncompleteConfiguration(t *testing.T) {
	for _, name := range []string{"RATES_TABLE", "EXCHANGE_RATE_SECRET_ID"} {
		values := environment()
		delete(values, name)
		_, err := newRun(awstest.New(t).Config(), "http://127.0.0.1", func(name string) string { return values[name] },
			lambdaenv.NewLogger(io.Discard), time.Now)
		if err == nil || !strings.Contains(err.Error(), name) {
			t.Errorf("缺少 %s 時得到 %v", name, err)
		}
	}
}

// 只讀取自己需要的環境變數
func TestOnlyOwnSettingsAreRead(t *testing.T) {
	values := environment()
	read := map[string]string{}
	if _, err := newRun(awstest.New(t).Config(), "http://127.0.0.1", func(name string) string { read[name] = values[name]; return values[name] },
		lambdaenv.NewLogger(io.Discard), time.Now); err != nil {
		t.Fatal(err)
	}
	if !maps.Equal(read, values) {
		t.Fatalf("讀取了 %v", slices.Sorted(maps.Keys(read)))
	}
}

// 會連到外部供應商的程式不可以認得 AI 供應商的 Key
func TestSourceDoesNotReferToAIProviderKey(t *testing.T) {
	files, err := filepath.Glob("*.go")
	if err != nil || len(files) == 0 {
		t.Fatal("找不到原始碼")
	}
	for _, file := range files {
		if strings.HasSuffix(file, "_test.go") {
			continue
		}
		data, err := os.ReadFile(file)
		if err != nil {
			t.Fatal(err)
		}
		if strings.Contains(strings.ToUpper(string(data)), "ANTHROPIC") {
			t.Errorf("%s 提到 AI 供應商的 Key", file)
		}
	}
}
