package lambdaenv

import (
	"bytes"
	"encoding/json"
	"strings"
	"testing"
)

func TestRequireListsEveryMissingVariable(t *testing.T) {
	environment := map[string]string{"FIRST": "value-of-first", "SECOND": "", "THIRD": "  "}
	getenv := func(name string) string { return environment[name] }
	_, err := Require(getenv, "FIRST", "SECOND", "THIRD", "FOURTH")
	if err == nil {
		t.Fatal("缺少變數時應該回傳錯誤")
	}
	for _, name := range []string{"SECOND", "THIRD", "FOURTH"} {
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
	if entry["message"] != "request" || entry["level"] != "INFO" || entry["timestamp"] == nil {
		t.Fatalf("log 欄位不對：%v", entry)
	}
}
