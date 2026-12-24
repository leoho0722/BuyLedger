package lambdaenv

import (
	"bytes"
	"context"
	"encoding/json"
	"strings"
	"testing"
	"time"

	"github.com/aws/aws-lambda-go/lambdacontext"
)

func TestRequireListsEveryUnusableVariable(t *testing.T) {
	environment := map[string]string{"FIRST": "value-of-first", "SECOND": "", "THIRD": "  ", "FIFTH": "value\n"}
	getenv := func(name string) string { return environment[name] }
	_, err := Require(getenv, "FIRST", "SECOND", "THIRD", "FOURTH", "FIFTH")
	if err == nil {
		t.Fatal("缺少變數時應該回傳錯誤")
	}
	for _, name := range []string{"SECOND", "THIRD", "FOURTH", "FIFTH"} {
		if !strings.Contains(err.Error(), name) {
			t.Errorf("錯誤沒有指出 %s：%v", name, err)
		}
	}
	if strings.Contains(err.Error(), "FIRST") || strings.Contains(err.Error(), "value-of-first") {
		t.Errorf("錯誤含有不該出現的內容：%v", err)
	}
	if values, err := Require(getenv, "FIRST"); err != nil || values["FIRST"] != "value-of-first" {
		t.Errorf("得到 %v %v", values, err)
	}
}

func TestLoggerWritesLambdaFieldNames(t *testing.T) {
	var output bytes.Buffer
	NewLogger(&output).Info("request")
	var entry map[string]any
	if err := json.Unmarshal(output.Bytes(), &entry); err != nil {
		t.Fatal(err)
	}
	if _, exists := entry["requestId"]; exists {
		t.Error("不在執行期間時不應該有 requestId")
	}
	if entry["message"] != "request" || entry["level"] != "INFO" || entry["timestamp"] == nil {
		t.Fatalf("log 欄位不對：%v", entry)
	}
}

// 平台自己的紀錄 (例如逾時) 也用這個識別碼，兩邊才對得起來
func TestLoggerAddsTheRequestIDOfTheRuntime(t *testing.T) {
	ctx := lambdacontext.NewContext(context.Background(), &lambdacontext.LambdaContext{AwsRequestID: "runtime-1"})
	var output bytes.Buffer
	logger := NewLogger(&output)
	logger.With("item", "example").InfoContext(ctx, "refresh")
	logger.WithGroup("group").InfoContext(ctx, "refresh", "item", "example")
	for line := range strings.Lines(output.String()) {
		if strings.Count(line, `"requestId":"runtime-1"`) != 1 || !strings.Contains(line, `"item":"example"`) {
			t.Fatalf("log 內容不對：%s", line)
		}
	}
}

// 單調時鐘在程式暫停時可能不前進，保存期限要以牆上時鐘計算
func TestNowHasNoMonotonicReading(t *testing.T) {
	if now := Now(); strings.Contains(now.String(), "m=") || time.Since(now).Abs() > time.Minute {
		t.Fatalf("得到 %v", now)
	}
}
