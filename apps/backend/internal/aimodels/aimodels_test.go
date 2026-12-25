package aimodels

import (
	"reflect"
	"strings"
	"testing"
)

// 改選單時要一起改這裡，避免不小心換掉模型。這個測試不代表模型實測過：
// 正式部署前，選單內每個模型都要以 App 的請求確認能在時限內產生完整摘要
//
// spectra-scenario: backend-ai-service / Reading the menu
func TestMenuListsTheChosenModels(t *testing.T) {
	menu, err := Load()
	if err != nil {
		t.Fatal(err)
	}
	expected := Menu{Providers: []Provider{{
		ID: "anthropic", DefaultModel: "claude-sonnet-5-6",
		Models: []Model{
			{"claude-haiku-5-5", "Claude Haiku 5.5"},
			{"claude-sonnet-5-6", "Claude Sonnet 5.6"},
			{"claude-opus-5-6", "Claude Opus 5.6"},
		},
	}}}
	if !reflect.DeepEqual(menu, expected) {
		t.Fatalf("選單是 %+v", menu)
	}
}

// spectra-scenario: backend-ai-service / A menu with an unknown default
func TestInvalidMenusAreRejected(t *testing.T) {
	const valid = `{"providers":[{"id":"example","defaultModel":"a","models":[{"id":"a","name":"A"},{"id":"b","name":"B"}]}]}`
	if menu, err := parse([]byte(valid)); err != nil || len(menu.Providers) != 1 {
		t.Fatalf("合格的選單得到 %+v %v", menu, err)
	}
	cases := []struct {
		name, old, new string
		namesProvider  bool
	}{
		{"預設模型不在清單", `"defaultModel":"a"`, `"defaultModel":"c"`, true},
		{"沒有預設模型", `"defaultModel":"a",`, ``, true},
		{"模型重複", `"id":"b"`, `"id":"a"`, true},
		{"模型沒有識別碼", `"id":"b"`, `"id":""`, true},
		{"模型名稱空白", `"name":"B"`, `"name":" "`, true},
		{"沒有模型", `[{"id":"a","name":"A"},{"id":"b","name":"B"}]`, `[]`, true},
		{"供應商重複", `"providers":[`, `"providers":[{"id":"example","defaultModel":"a","models":[{"id":"a","name":"A"}]},`, true},
		{"沒有供應商", valid, `{"providers":[]}`, false},
		{"供應商沒有識別碼", `"id":"example"`, `"id":""`, false},
		{"欄位打錯字", `"defaultModel"`, `"default_model"`, false},
		{"不是 JSON", valid, `providers`, false},
	}
	for _, test := range cases {
		_, err := parse([]byte(strings.Replace(valid, test.old, test.new, 1)))
		if err == nil {
			t.Errorf("%s：應該回傳錯誤", test.name)
		} else if test.namesProvider && !strings.Contains(err.Error(), "example") {
			t.Errorf("%s：錯誤沒有指出供應商：%v", test.name, err)
		}
	}
}
