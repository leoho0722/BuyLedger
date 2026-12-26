package httpapi

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"slices"
	"strings"
	"testing"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/contracttest"
)

// otherSamples 是回應以外的樣本，沒有 future/ 版本
var otherSamples = []string{"ai-credentials-request.json", "rate-strings.json", "sealed-key.json"}

// responseSamples 列出目錄內所有的回應樣本，新增的樣本忘記加上 future/ 版本時才會被發現
func responseSamples(t *testing.T) []string {
	t.Helper()
	paths, err := filepath.Glob(filepath.Join(contracttest.Directory(t), "*.json"))
	if err != nil {
		t.Fatal(err)
	}
	var names []string
	for _, path := range paths {
		if name := filepath.Base(path); !slices.Contains(otherSamples, name) {
			names = append(names, name)
		}
	}
	if len(names) == 0 {
		t.Fatal("找不到任何回應樣本")
	}
	return names
}

var camelCase = regexp.MustCompile(`^[a-z][a-zA-Z0-9]*$`)

// nonCamelCaseFields 列出不是 camelCase 的欄位；rates 內的 key 是幣別代碼，不檢查
func nonCamelCaseFields(value any, path string) []string {
	var found []string
	switch value := value.(type) {
	case map[string]any:
		for key, child := range value {
			childPath := path + "." + key
			if !camelCase.MatchString(key) {
				found = append(found, childPath)
			}
			if key != "rates" {
				found = append(found, nonCamelCaseFields(child, childPath)...)
			}
		}
	case []any:
		for index, child := range value {
			found = append(found, nonCamelCaseFields(child, fmt.Sprintf("%s[%d]", path, index))...)
		}
	}
	slices.Sort(found)
	return found
}

// futureDifferences 比較樣本與它的未來版：每個物件必須剛好多一個欄位，供應商清單必須剛好多一個，其餘相同
func futureDifferences(base, future any, path string) []string {
	switch base := base.(type) {
	case map[string]any:
		futureObject, ok := future.(map[string]any)
		if !ok {
			return []string{path + " 的型別不同"}
		}
		var found []string
		added := 0
		for key := range futureObject {
			if _, known := base[key]; !known {
				added++
			}
		}
		// rates 的 key 是資料，未來版不可以增加
		if expected := map[bool]int{true: 0, false: 1}[strings.HasSuffix(path, ".rates")]; added != expected {
			found = append(found, fmt.Sprintf("%s 多了 %d 個欄位，應為 %d 個", path, added, expected))
		}
		for key, child := range base {
			futureChild, exists := futureObject[key]
			if !exists {
				found = append(found, path+"."+key+" 不存在")
				continue
			}
			found = append(found, futureDifferences(child, futureChild, path+"."+key)...)
		}
		return found
	case []any:
		futureList, ok := future.([]any)
		if !ok {
			return []string{path + " 的型別不同"}
		}
		expected := len(base)
		if strings.HasSuffix(path, ".providers") {
			expected++
		}
		if len(futureList) != expected {
			return []string{fmt.Sprintf("%s 有 %d 個項目，應為 %d 個", path, len(futureList), expected)}
		}
		var found []string
		for index, child := range base {
			found = append(found, futureDifferences(child, futureList[index], fmt.Sprintf("%s[%d]", path, index))...)
		}
		return found
	default:
		if base != future {
			return []string{path + " 的內容不同"}
		}
		return nil
	}
}

// spectra-scenario: backend-api-access / A client sends or reads a body
func TestContractSamplesUseCamelCase(t *testing.T) {
	err := filepath.WalkDir(contracttest.Directory(t), func(path string, entry os.DirEntry, err error) error {
		if err != nil || entry.IsDir() || filepath.Ext(path) != ".json" {
			return err
		}
		data, err := os.ReadFile(path)
		if err != nil {
			return err
		}
		if fields := nonCamelCaseFields(contracttest.Decode(t, data), "$"); len(fields) > 0 {
			t.Errorf("%s 有不是 camelCase 的欄位：%v", filepath.Base(path), fields)
		}
		return nil
	})
	if err != nil {
		t.Fatal(err)
	}
}

// spectra-scenario: backend-api-access / A sample uses another spelling
func TestCamelCaseCheckReportsOtherSpelling(t *testing.T) {
	sample := contracttest.Decode(t, []byte(`{"providers":[{"updated_at":1}],"rates":{"JPY":"1"},"ID":1}`))
	if fields := nonCamelCaseFields(sample, "$"); !slices.Equal(fields, []string{"$.ID", "$.providers[0].updated_at"}) {
		t.Fatalf("回報的欄位不對：%v", fields)
	}
}

// spectra-scenario: backend-api-access / A client reads a response of a later backend
func TestFutureSamplesOnlyAddFields(t *testing.T) {
	for _, name := range responseSamples(t) {
		base := contracttest.Decode(t, contracttest.Load(t, name))
		future := contracttest.Decode(t, contracttest.Load(t, filepath.Join("future", name)))
		if differences := futureDifferences(base, future, "$"); len(differences) > 0 {
			t.Errorf("future/%s 和樣本不一致：%v", name, differences)
		}
	}
}

// 未來版多出來的供應商自己也要帶不認得的欄位，用戶端才會測到「忽略整個供應商」
func TestFutureMenuContainsUnknownProvider(t *testing.T) {
	future := contracttest.Decode(t, contracttest.Load(t, "future/ai-models.json")).(map[string]any)
	providers := future["providers"].([]any)
	unknown := providers[len(providers)-1].(map[string]any)
	if unknown["id"] == "anthropic" || len(unknown) != 4 {
		t.Fatalf("最後一個供應商應該是不認得的供應商，並多一個欄位：%v", unknown)
	}
}

// spectra-scenario: backend-api-access / Only one version of a sample is changed
func TestFutureCheckReportsSingleSidedChange(t *testing.T) {
	cases := map[string]struct{ base, future string }{
		"樣本加了欄位":     {`{"a":1,"b":2}`, `{"a":1,"extra":0}`},
		"樣本改了內容":     {`{"a":2}`, `{"a":1,"extra":0}`},
		"未來版沒有多的欄位":  {`{"a":1}`, `{"a":1}`},
		"未來版在匯率加了幣別": {`{"rates":{"JPY":"1"}}`, `{"rates":{"JPY":"1","USD":"2"},"extra":0}`},
		"未來版沒有多的供應商": {`{"providers":[]}`, `{"providers":[],"extra":0}`},
	}
	for name, sample := range cases {
		base := contracttest.Decode(t, []byte(sample.base))
		future := contracttest.Decode(t, []byte(sample.future))
		if len(futureDifferences(base, future, "$")) == 0 {
			t.Errorf("%s：應該回報不一致", name)
		}
	}
}

// 用戶端以這份樣本確認自己遇到不認得的代碼時只看狀態碼，所以它不可以是已經公布的代碼
func TestUnknownErrorSampleUsesAnUnpublishedCode(t *testing.T) {
	var sample struct {
		Error struct{ Code, Message string }
	}
	if err := json.Unmarshal(contracttest.Load(t, "error-unknown-code.json"), &sample); err != nil {
		t.Fatal(err)
	}
	if sample.Error.Code == "" || sample.Error.Message == "" ||
		slices.ContainsFunc(allErrors, func(e apiError) bool { return e.code == sample.Error.Code }) {
		t.Fatalf("樣本是 %+v", sample)
	}
}

// 後端只發放 access_token；另外兩份樣本讓已安裝的 App 日後遇到別的種類時也能正確處理
func TestCredentialSamplesCoverEveryType(t *testing.T) {
	readme := string(contracttest.Load(t, "README.md"))
	for name, kind := range map[string]string{
		"ai-credentials.json": "access_token", "ai-credentials-api-key.json": "api_key", "ai-credentials-unknown-type.json": "",
	} {
		var sample struct {
			CredentialType string
			ExpiresAfter   int64
		}
		if err := json.Unmarshal(contracttest.Load(t, name), &sample); err != nil {
			t.Fatal(err)
		}
		if sample.ExpiresAfter < 300 {
			t.Errorf("%s 的 expiresAfter 是 %d，至少要 300", name, sample.ExpiresAfter)
		}
		if kind != "" && (sample.CredentialType != kind || !strings.Contains(readme, "| `"+kind+"` |")) {
			t.Errorf("%s 的種類是 %q，應為 README 列出的 %q", name, sample.CredentialType, kind)
		}
		if kind == "" && (sample.CredentialType == "" || strings.Contains(readme, "`"+sample.CredentialType+"`")) {
			t.Errorf("%s 的種類 %q 應該是還沒有公布的", name, sample.CredentialType)
		}
		if !strings.Contains(readme, "]("+name+")") {
			t.Errorf("README 沒有列出 %s", name)
		}
	}
}

// README 的錯誤代碼表是用戶端的依據，要和程式相同
//
// 只改 Markdown 的提交不會執行後端檢查，改壞表格要到下一次檢查才會發現
func TestReadmeDocumentsEveryErrorCode(t *testing.T) {
	readme := string(contracttest.Load(t, "README.md"))
	for _, failure := range allErrors {
		row := fmt.Sprintf("| %d | `%s` |", failure.status, failure.code)
		if !strings.Contains(readme, row) {
			t.Errorf("README 沒有錯誤代碼 %s", row)
		}
	}
}
