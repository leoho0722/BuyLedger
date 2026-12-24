// Package templatetest 提供讀取部署模板的測試工具，讓測試確認 infra/service.yaml 和程式一致
package templatetest

import (
	"encoding/json"
	"fmt"
	"maps"
	"os"
	"path/filepath"
	"runtime"
	"slices"
	"strings"
	"testing"

	"go.yaml.in/yaml/v3"
)

// Template 是解析後的 service.yaml
type Template struct {
	Resources map[string]struct {
		Type       string         `yaml:"Type"`
		Properties map[string]any `yaml:"Properties"`
	} `yaml:"Resources"`
}

// Load 讀取 infra/service.yaml
func Load(t testing.TB) Template {
	t.Helper()
	_, file, _, ok := runtime.Caller(0)
	if !ok {
		t.Fatal("找不到原始碼的位置")
	}
	data, err := os.ReadFile(filepath.Join(filepath.Dir(file), "..", "..", "infra", "service.yaml"))
	if err != nil {
		t.Fatalf("讀取模板失敗：%v", err)
	}
	var template Template
	if err := yaml.Unmarshal(data, &template); err != nil {
		t.Fatalf("模板不是合法的 YAML：%v", err)
	}
	return template
}

// Property 取出資源的一個屬性，path 是逐層的名稱
func (m Template) Property(t testing.TB, resource string, path ...string) any {
	t.Helper()
	var value any = m.Resources[resource].Properties
	for _, name := range path {
		properties, _ := value.(map[string]any)
		if value = properties[name]; value == nil {
			t.Fatalf("模板的 %s 沒有 %s", resource, strings.Join(path, "."))
		}
	}
	return value
}

// EnvironmentVariables 回傳函式的環境變數名稱，由小到大排序
func (m Template) EnvironmentVariables(t testing.TB, function string) []string {
	t.Helper()
	variables, _ := m.Property(t, function, "Environment", "Variables").(map[string]any)
	return slices.Sorted(maps.Keys(variables))
}

// RouteKeys 回傳 API 的所有路由，由小到大排序
func (m Template) RouteKeys(t testing.TB) []string {
	t.Helper()
	var keys []string
	for name, resource := range m.Resources {
		if resource.Type == "AWS::ApiGatewayV2::Route" {
			keys = append(keys, fmt.Sprint(m.Property(t, name, "RouteKey")))
		}
	}
	return slices.Sorted(slices.Values(keys))
}

// CountMatches 計算 log 內有幾筆符合指標篩選器的條件，log 是每行一筆 JSON
//
// 只支援模板用到的寫法：以 && 連接的「欄位 = 值」與「欄位 != 值」
func (m Template) CountMatches(t testing.TB, metricFilter string, log string) int {
	t.Helper()
	pattern := fmt.Sprint(m.Property(t, metricFilter, "FilterPattern"))
	inner, isJSON := strings.CutPrefix(pattern, "{ ")
	inner, isClosed := strings.CutSuffix(inner, " }")
	if !isJSON || !isClosed {
		t.Fatalf("看不懂的篩選條件：%s", pattern)
	}
	count := 0
	for line := range strings.Lines(log) {
		var entry map[string]any
		if err := json.Unmarshal([]byte(line), &entry); err != nil {
			t.Fatalf("log 不是 JSON：%s", line)
		}
		if !slices.ContainsFunc(strings.Split(inner, " && "), func(term string) bool { return !matches(t, term, entry) }) {
			count++
		}
	}
	return count
}

// matches 判斷一筆 log 是否符合一個條件；沒有這個欄位時一律不符合
func matches(t testing.TB, term string, entry map[string]any) bool {
	t.Helper()
	parts := strings.SplitN(term, " ", 3)
	if len(parts) != 3 || !strings.HasPrefix(parts[0], "$.") || (parts[1] != "=" && parts[1] != "!=") {
		t.Fatalf("看不懂的篩選條件：%s", term)
	}
	var want any
	if err := json.Unmarshal([]byte(parts[2]), &want); err != nil {
		t.Fatalf("看不懂的篩選條件：%s", term)
	}
	value, exists := entry[strings.TrimPrefix(parts[0], "$.")]
	return exists && (value == want) == (parts[1] == "=")
}
