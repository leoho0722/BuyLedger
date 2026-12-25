// Package templatetest 提供讀取部署模板的測試工具，讓測試確認 infra/ 的模板和程式、部署腳本一致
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

// Template 是解析後的模板
type Template struct {
	Parameters map[string]map[string]any `yaml:"Parameters"`
	Resources  map[string]struct {
		Type                string         `yaml:"Type"`
		Properties          map[string]any `yaml:"Properties"`
		DependsOn           []string       `yaml:"DependsOn"`
		Metadata            map[string]any `yaml:"Metadata"`
		DeletionPolicy      string         `yaml:"DeletionPolicy"`
		UpdateReplacePolicy string         `yaml:"UpdateReplacePolicy"`
	} `yaml:"Resources"`
	Mappings map[string]map[string]map[string]any `yaml:"Mappings"`
	Outputs  map[string]map[string]any            `yaml:"Outputs"`
}

// Load 讀取 infra/service.yaml，每次部署都會更新的模板
func Load(t testing.TB) Template {
	t.Helper()
	return load(t, "service.yaml")
}

// LoadBootstrap 讀取 infra/bootstrap.yaml，開發者手動部署的模板
func LoadBootstrap(t testing.TB) Template {
	t.Helper()
	return load(t, "bootstrap.yaml")
}

// PlainReferences 列出和參數或資源同名，卻沒有以 !Ref 引用的文字
//
// 解析後的模板看不出差別，部署時則會變成一般的文字
func PlainReferences(t testing.TB, name string) []string {
	t.Helper()
	var root yaml.Node
	if err := yaml.Unmarshal(read(t, name), &root); err != nil {
		t.Fatalf("模板不是合法的 YAML：%v", err)
	}
	template := load(t, name)
	var found []string
	var visit func(key string, node *yaml.Node)
	visit = func(key string, node *yaml.Node) {
		_, isParameter := template.Parameters[node.Value]
		_, isResource := template.Resources[node.Value]
		// 標籤的 Key 與指標維度的 Name 本來就是名稱，DependsOn 不用 !Ref
		if node.Kind == yaml.ScalarNode && node.Tag == "!!str" && (isParameter || isResource) && !slices.Contains([]string{"Key", "Name", "DependsOn"}, key) {
			found = append(found, fmt.Sprintf("第 %d 行的 %s: %s", node.Line, key, node.Value))
		}
		for index, child := range node.Content {
			switch {
			case node.Kind != yaml.MappingNode:
				visit(key, child)
			case index%2 == 1:
				visit(node.Content[index-1].Value, child)
			}
		}
	}
	visit("", &root)
	return found
}

func load(t testing.TB, name string) Template {
	t.Helper()
	var template Template
	if err := yaml.Unmarshal(read(t, name), &template); err != nil {
		t.Fatalf("模板不是合法的 YAML：%v", err)
	}
	return template
}

func read(t testing.TB, name string) []byte {
	t.Helper()
	_, file, _, ok := runtime.Caller(0)
	if !ok {
		t.Fatal("找不到原始碼的位置")
	}
	data, err := os.ReadFile(filepath.Join(filepath.Dir(file), "..", "..", "infra", name))
	if err != nil {
		t.Fatalf("讀取模板失敗：%v", err)
	}
	return data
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

// Statement 是權限的一條規則，動作與資源都整理成清單
type Statement struct {
	Sid       string
	Actions   []string
	Resources []string
	Condition map[string]any
}

// Statements 回傳角色允許的每一條權限，包含寫在角色內的與另外附加的 AWS::IAM::RolePolicy
//
// 不接受其他附加權限的方式，否則檢查權限的測試會漏掉它們
func (m Template) Statements(t testing.TB, role string) []Statement {
	t.Helper()
	var documents []any
	policies, _ := m.Property(t, role, "Policies").([]any)
	for _, policy := range policies {
		documents = append(documents, policy.(map[string]any)["PolicyDocument"])
	}
	if m.Resources[role].Properties["ManagedPolicyArns"] != nil {
		t.Errorf("%s 不可以附加受管政策", role)
	}
	for name, resource := range m.Resources {
		switch resource.Type {
		case "AWS::IAM::RolePolicy":
			// 直接寫出角色的名稱時，看不出它屬於哪個角色
			if owner := fmt.Sprint(resource.Properties["RoleName"]); m.Resources[owner].Type != "AWS::IAM::Role" {
				t.Errorf("%s 的 RoleName 要以 !Ref 指向模板內的角色，現在是 %s", name, owner)
			} else if owner == role {
				documents = append(documents, m.Property(t, name, "PolicyDocument"))
			}
		case "AWS::IAM::ManagedPolicy":
			for _, field := range []string{"Roles", "Groups", "Users"} {
				if resource.Properties[field] != nil {
					t.Errorf("%s 不可以直接附加到 %s", name, field)
				}
			}
		case "AWS::IAM::Policy":
			t.Errorf("%s 要改成 AWS::IAM::RolePolicy", name)
		}
	}
	var statements []Statement
	for _, document := range documents {
		statements = append(statements, allowed(t, document)...)
	}
	return statements
}

// PolicyStatements 回傳受管政策允許的每一條權限
func (m Template) PolicyStatements(t testing.TB, policy string) []Statement {
	t.Helper()
	return allowed(t, m.Property(t, policy, "PolicyDocument"))
}

func allowed(t testing.TB, document any) []Statement {
	t.Helper()
	var statements []Statement
	list, isList := document.(map[string]any)["Statement"].([]any)
	if !isList {
		t.Fatal("政策的 Statement 要寫成清單")
	}
	for _, item := range list {
		fields, _ := item.(map[string]any)
		if fields["Effect"] != "Allow" {
			continue
		}
		if fields["NotAction"] != nil || fields["NotResource"] != nil {
			t.Errorf("權限要列出允許的動作與資源：%v", fields)
		}
		condition, _ := fields["Condition"].(map[string]any)
		statements = append(statements, Statement{
			Sid: fmt.Sprint(fields["Sid"]), Actions: texts(fields["Action"]), Resources: texts(fields["Resource"]), Condition: condition,
		})
	}
	return statements
}

func texts(value any) []string {
	values, isList := value.([]any)
	if !isList {
		values = []any{value}
	}
	var result []string
	for _, value := range values {
		result = append(result, fmt.Sprint(value))
	}
	return result
}

// AllowedActions 回傳角色允許的所有動作，由小到大排序
func (m Template) AllowedActions(t testing.TB, role string) []string {
	t.Helper()
	var actions []string
	for _, statement := range m.Statements(t, role) {
		actions = append(actions, statement.Actions...)
	}
	slices.Sort(actions)
	return slices.Compact(actions)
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
