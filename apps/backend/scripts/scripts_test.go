// Package scripts 測試部署流程使用的 shell 腳本，以假的 AWS CLI 取代真的服務
package scripts

import (
	"crypto/sha256"
	"encoding/json"
	"fmt"
	"maps"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"slices"
	"strings"
	"testing"
	"time"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/failure"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/providertest"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/templatetest"
)

const (
	ratesKey     = "example-rates-key-not-real"
	iosAppID     = "1:1234567890:ios:0123456789abcdef"
	androidAppID = "1:1234567890:android:fedcba9876543210"
	smokeAppID   = "1:1234567890:web:0f1e2d3c4b5a6978"
	oldVersion   = "11111111-1111-1111-1111-111111111111"
	newVersion   = "22222222-2222-2222-2222-222222222222"
)

// fakeAWS 記錄每次收到的參數與 file:// 的內容，並依序回應 $FAKE_AWS/responses 內的檔案
//
// 回應檔的第一行是結束代碼，其餘是標準輸出；lambda invoke 的回應內容另外寫進最後一個參數指定的檔案
const fakeAWS = `#!/bin/bash
set -euo pipefail
count=$(($(cat "$FAKE_AWS/count" 2>/dev/null || echo 0) + 1))
echo "$count" >"$FAKE_AWS/count"
printf '%s\n' "$*" >>"$FAKE_AWS/arguments"
for argument in "$@"; do
  if [[ $argument == file://* ]]; then
    file=${argument#file://}
    cat "$file" >"$FAKE_AWS/file-$count"
    { stat -c %a "$file" 2>/dev/null || stat -f %Lp "$file"; } >"$FAKE_AWS/mode-$count"
    echo "$file" >>"$FAKE_AWS/paths"
  fi
done
response="$FAKE_AWS/responses/$count"
[[ -f $response ]] || { echo "沒有準備第 $count 次的回應" >&2; exit 99; }
if [[ -f $response.payload ]]; then
  cp "$response.payload" "${@: -1}"
fi
tail -n +2 "$response"
code=$(head -n 1 "$response")
if [[ -f $response.stderr ]]; then cat "$response.stderr" >&2; fi
exit "$code"
`

type run struct {
	t      *testing.T
	folder string
	env    map[string]string
	calls  int
}

func newRun(t *testing.T) *run {
	t.Helper()
	r := &run{t: t, folder: t.TempDir(), env: map[string]string{}}
	for _, name := range []string{"bin", "aws/responses", "tmp"} {
		if err := os.MkdirAll(filepath.Join(r.folder, name), 0o755); err != nil {
			t.Fatal(err)
		}
	}
	r.write("bin/aws", fakeAWS, 0o755)
	r.write("bin/gh", fakeAWS, 0o755)
	r.write("bin/sleep", "#!/bin/bash\necho \"$1\" >>\"$FAKE_AWS/sleeps\"\n", 0o755)
	r.write("output", "", 0o644)
	r.write("summary", "", 0o644)
	return r
}

func (r *run) write(name, content string, mode os.FileMode) {
	r.t.Helper()
	if err := os.WriteFile(filepath.Join(r.folder, name), []byte(content), mode); err != nil {
		r.t.Fatal(err)
	}
}

func (r *run) read(name string) string {
	r.t.Helper()
	data, err := os.ReadFile(filepath.Join(r.folder, name))
	if err != nil && !os.IsNotExist(err) {
		r.t.Fatal(err)
	}
	return string(data)
}

// respondWithError 準備下一次 AWS CLI 失敗，message 是標準錯誤的內容
func (r *run) respondWithError(message string) *run {
	r.respond("254", "")
	r.write("aws/responses/"+string(rune('0'+r.calls))+".stderr", message, 0o644)
	return r
}

// respond 準備下一次 AWS CLI 的回應
func (r *run) respond(code, output string) *run {
	r.calls++
	r.write("aws/responses/"+string(rune('0'+r.calls)), code+"\n"+output, 0o644)
	return r
}

// respondToInvoke 準備下一次 lambda invoke 成功的回應
func (r *run) respondToInvoke(payload string) *run {
	return r.respondWithPayload(`{"StatusCode":200}`, payload)
}

// failInvoke 準備下一次 lambda invoke 的回應，函式以失敗結束
func (r *run) failInvoke(payload string) *run {
	return r.respondWithPayload(`{"StatusCode":200,"FunctionError":"Unhandled"}`, payload)
}

// respondWithPayload 準備下一次 AWS CLI 成功的回應，payload 是函式回傳的內容
func (r *run) respondWithPayload(output, payload string) *run {
	r.respond("0", output)
	r.write("aws/responses/"+string(rune('0'+r.calls))+".payload", payload, 0o644)
	return r
}

// script 執行一個腳本，回傳標準輸出加標準錯誤，以及是否成功
func (r *run) script(name string, arguments ...string) (string, bool) {
	r.t.Helper()
	absolute, err := filepath.Abs(name)
	if err != nil {
		r.t.Fatal(err)
	}
	command := exec.Command("bash", append([]string{absolute}, arguments...)...)
	command.Env = []string{
		"PATH=" + filepath.Join(r.folder, "bin") + ":" + os.Getenv("PATH"),
		"HOME=" + r.folder, "TMPDIR=" + filepath.Join(r.folder, "tmp"), "FAKE_AWS=" + filepath.Join(r.folder, "aws"),
		"GITHUB_OUTPUT=" + filepath.Join(r.folder, "output"), "GITHUB_STEP_SUMMARY=" + filepath.Join(r.folder, "summary"),
	}
	for name, value := range r.env {
		command.Env = append(command.Env, name+"="+value)
	}
	output, err := command.CombinedOutput()
	if _, isExit := err.(*exec.ExitError); err != nil && !isExit {
		r.t.Fatal(err)
	}
	return string(output), err == nil
}

// templateName 是 service.yaml 在測試環境給資源的名稱，腳本要用同一個名稱才找得到
func templateName(t *testing.T, resource, property string) string {
	t.Helper()
	name := fmt.Sprint(templatetest.Load(t).Property(t, resource, property))
	return strings.ReplaceAll(name, "${Environment}", "test")
}

// ---- provider-keys.sh ----

// spectra-scenario: backend-deployment / A key was never entered in GitHub
func TestUnusableKeyIsRejectedBeforeAnythingIsWritten(t *testing.T) {
	// 後端讀取 Key 時使用同一組案例
	data, err := os.ReadFile("../internal/secret/testdata/key-cases.json")
	if err != nil {
		t.Fatal(err)
	}
	var cases []struct {
		Name   string `json:"name"`
		Key    string `json:"key"`
		Usable bool   `json:"usable"`
	}
	if err := json.Unmarshal(data, &cases); err != nil || len(cases) == 0 {
		t.Fatalf("讀不到案例：%v", err)
	}
	for _, test := range cases {
		for _, action := range []string{"check", "write"} {
			t.Run(test.Name+"/"+action, func(t *testing.T) {
				t.Parallel()
				r := newRun(t)
				r.env = map[string]string{"ENVIRONMENT": "test", "EXCHANGE_RATE_API_KEY": test.Key}
				if test.Usable {
					r.respond("0", newVersion+"\n")
				}
				output, succeeded := r.script("provider-keys.sh", action)
				if succeeded != test.Usable || (!succeeded && !strings.Contains(output, "EXCHANGE_RATE_API_KEY")) {
					t.Fatalf("得到 %v：%s", succeeded, output)
				}
				if text := strings.TrimSpace(test.Key); text != "" && strings.Contains(output, text) {
					t.Fatal("輸出含有 Key 的內容")
				}
				if calls := r.read("aws/arguments"); (!test.Usable || action == "check") && calls != "" {
					t.Fatalf("只是檢查或檢查沒過，仍送出了請求：%s", calls)
				}
				if action == "check" && r.read("summary") != "" {
					t.Errorf("只是檢查，摘要卻是 %q", r.read("summary"))
				}
			})
		}
	}
}

// spectra-scenario: backend-deployment / Searching the outputs of a deployment
// spectra-scenario: backend-deployment / Replacing the exchange rate key
func TestKeyIsWrittenFromARestrictedFile(t *testing.T) {
	r := newRun(t)
	r.env = map[string]string{"ENVIRONMENT": "test", "EXCHANGE_RATE_API_KEY": ratesKey}
	r.respond("0", newVersion+"\n")
	output, succeeded := r.script("provider-keys.sh", "write")
	if !succeeded {
		t.Fatal(output)
	}
	calls := r.read("aws/arguments")
	if want := "secretsmanager put-secret-value --secret-id " + templateName(t, "ExchangeRateSecret", "Name") + " "; !strings.HasPrefix(calls, want) || strings.Count(calls, "\n") != 1 {
		t.Errorf("寫入的方式不對：%s", calls)
	}
	if r.read("aws/file-1") != ratesKey {
		t.Error("寫入的內容不對")
	}
	if mode := strings.TrimSpace(r.read("aws/mode-1")); mode != "600" {
		t.Errorf("暫存檔的權限是 %s", mode)
	}
	if _, err := os.Stat(strings.TrimSpace(r.read("aws/paths"))); !os.IsNotExist(err) {
		t.Error("暫存檔沒有刪除")
	}
	for _, text := range []string{output, calls, r.read("output"), r.read("summary")} {
		if strings.Contains(text, ratesKey) {
			t.Fatal("參數或輸出含有 Key")
		}
	}
	if !strings.Contains(r.read("output"), "exchange_rate_version_id="+newVersion) {
		t.Errorf("沒有輸出 Key 的版本：%s", r.read("output"))
	}
	if !strings.Contains(r.read("summary"), "已寫入") {
		t.Errorf("摘要是 %q", r.read("summary"))
	}
}

func TestFailedWriteIsNotReportedAsWritten(t *testing.T) {
	r := newRun(t)
	r.env = map[string]string{"ENVIRONMENT": "test", "EXCHANGE_RATE_API_KEY": ratesKey}
	r.respond("254", "")
	if output, succeeded := r.script("provider-keys.sh", "write"); succeeded {
		t.Fatal(output)
	}
	if strings.Contains(r.read("summary"), "已寫入") {
		t.Errorf("寫入失敗，摘要卻是 %q", r.read("summary"))
	}
	if left, _ := filepath.Glob(filepath.Join(r.folder, "tmp", "*")); len(left) != 0 {
		t.Fatalf("暫存檔沒有刪除：%v", left)
	}
}

// ---- check-ai-credential.sh ----

// spectra-scenario: backend-deployment / The federation rule does not match the function
// spectra-scenario: backend-deployment / The federation rule keeps the lifetime that the provider suggests
// spectra-scenario: backend-deployment / The AI provider is down during a deployment
func TestCredentialCheckDecidesTheDeployment(t *testing.T) {
	const passed, unavailable, failed = "ok", "unavailable", ""
	category := func(name string) func(*run) {
		return func(r *run) { r.respondToInvoke(`{"status":"failed","category":"` + name + `"}`) }
	}
	type outcome struct {
		prepare  func(*run)
		result   string
		mentions []string
	}
	cases := map[string]outcome{
		"成功": {func(r *run) { r.respondToInvoke(`{"status":"ok"}`) }, passed, []string{"供應商已接受"}},
		"權限晚一點才生效": {func(r *run) {
			for range 3 {
				category("access-denied")(r)
			}
			r.respondToInvoke(`{"status":"ok"}`)
		}, passed, []string{"供應商已接受"}},
		"一直沒有權限": {func(r *run) {
			for range 4 {
				category("access-denied")(r)
			}
		}, failed, []string{"access-denied", "infra/bootstrap.yaml"}},
		"規則不符合": {category("exchange-rejected"), failed, []string{
			"exchange-rejected", "ANTHROPIC_FEDERATION_RULE_ID", "ANTHROPIC_ORGANIZATION_ID", "暫停", "README.md",
		}},
		"函式逾時": {func(r *run) {
			r.failInvoke(`{"errorType":"Sandbox.Timedout","errorMessage":"RequestId: example Error: Task timed out"}`)
		}, failed, []string{"無法判斷", "Sandbox.Timedout"}},
		"函式的錯誤沒有種類": {func(r *run) { r.failInvoke(`{"errorMessage":"example-detail"}`) }, failed, []string{"無法判斷"}},
	}
	for _, name := range failure.TemporaryCategories {
		cases[name] = outcome{category(name), unavailable, []string{name, "還沒有驗證"}}
	}
	for _, name := range []string{
		"federation-disabled", "session-too-short", "aws-ValidationError", "malformed-token", "wrong-scope", failure.ShortLifetime, "credential-rejected", "panic", "unknown",
	} {
		cases[name] = outcome{category(name), failed, []string{name}}
	}
	for name, response := range map[string]string{
		"不是 JSON": "example-detail", "空的回應": "", "API 的回應": `{"statusCode":401,"body":"example-detail"}`,
		"沒有分類": `{"status":"failed"}`, "分類不是代碼": `{"status":"failed","category":"example-detail example"}`, "不認得的結果": `{"status":"example-detail"}`,
	} {
		cases["讀不懂："+name] = outcome{func(r *run) { r.respondToInvoke(response) }, failed, []string{"無法判斷"}}
	}
	for name, test := range cases {
		t.Run(name, func(t *testing.T) {
			t.Parallel()
			r := newRun(t)
			r.env = map[string]string{"ENVIRONMENT": "test"}
			test.prepare(r)
			output, succeeded := r.script("check-ai-credential.sh")
			if succeeded != (test.result != failed) {
				t.Fatalf("得到 %v：%s", succeeded, output)
			}
			want := ""
			if test.result != failed {
				want = "result=" + test.result + "\n"
			}
			if got := r.read("output"); got != want {
				t.Errorf("交給冒煙測試的結果是 %q，應為 %q", got, want)
			}
			// 失敗時也要寫進摘要，它和冒煙測試的結果分開判斷
			for _, text := range test.mentions {
				if !strings.Contains(r.read("summary"), text) {
					t.Errorf("摘要沒有寫出 %q：%s", text, r.read("summary"))
				}
			}
			if strings.Contains(output+r.read("summary"), "example-detail") || strings.Contains(output, "RequestId") {
				t.Errorf("印出了函式回應的內容：%s", output)
			}
			calls := r.read("aws/arguments")
			if used := strings.Count(calls, "lambda invoke"); used != r.calls || strings.Count(r.read("aws/sleeps"), "5\n") != r.calls-1 {
				t.Errorf("執行了 %d 次，應為 %d 次；等待 %q", used, r.calls, r.read("aws/sleeps"))
			}
			if !strings.Contains(calls, `--payload {"check":"ai-credential"} `) || !strings.Contains(calls, "--function-name "+templateName(t, "ApiFunction", "FunctionName")+" ") {
				t.Errorf("執行的方式不對：%s", calls)
			}
		})
	}
}

// ---- check-deployed-commit.sh ----

// environmentWithoutGit 回傳去掉 git 位置設定的環境變數，在 git hook 裡執行測試時才不會改到真正的版本庫
func environmentWithoutGit() []string {
	return slices.DeleteFunc(os.Environ(), func(entry string) bool {
		name, _, _ := strings.Cut(entry, "=")
		return name == "GIT_DIR" || name == "GIT_WORK_TREE" || name == "GIT_INDEX_FILE"
	})
}

func git(t *testing.T, folder string, arguments ...string) string {
	t.Helper()
	command := exec.Command("git", append([]string{"-C", folder, "-c", "user.name=example", "-c", "user.email=example@example.invalid",
		"-c", "commit.gpgsign=false"}, arguments...)...)
	command.Env = environmentWithoutGit()
	output, err := command.CombinedOutput()
	if err != nil {
		t.Fatalf("git %v：%s", arguments, output)
	}
	return strings.TrimSpace(string(output))
}

// spectra-scenario: backend-deployment / An old deployment is approved late
// spectra-scenario: backend-deployment / The other branch lacks a change of production
// spectra-scenario: backend-deployment / Rolling back on purpose
func TestProductionNeverLosesADeployedChange(t *testing.T) {
	repository := t.TempDir()
	git(t, repository, "init", "-q", "-b", "main")
	commit := func(message string) string {
		git(t, repository, "commit", "-q", "--allow-empty", "-m", message)
		return git(t, repository, "rev-parse", "HEAD")
	}
	first := commit("first")
	second := commit("second")
	git(t, repository, "checkout", "-q", "-b", "other", first)
	other := commit("other")

	deployed := func(value string) func(*run) { return func(r *run) { r.respond("0", value+"\n") } }
	missing := strings.Repeat("a", 40)
	// 查到目前的提交之後，再查這個 run 的每個 job；各組是名稱與結果
	deployedAfter := func(value string, jobs ...string) func(*run) {
		return func(r *run) {
			r.respond("0", value+"\n").respond("0", `{"jobs":[`+strings.Join(jobs, ",")+`]}`)
		}
	}
	job := func(name, conclusion string) string { return `{"name":"` + name + `","conclusion":` + conclusion + `}` }
	running := job("Deploy Production", "null")
	cases := []struct {
		name     string
		prepare  func(*run)
		commit   string
		allowed  bool
		mentions []string
	}{
		{"第一次部署沒有 stack", func(r *run) { r.respondWithError("ValidationError: Stack with id example does not exist") }, second, true, nil},
		{"第一次部署曾經失敗", deployed("None"), second, true, nil},
		{"相同的提交", deployed(second), second, true, nil},
		{"目前的提交是祖先", deployed(first), second, true, nil},
		{"較舊的提交晚核准", deployedAfter(second, job("Deploy Test", `"success"`), running), first, false, []string{second}},
		{"測試環境重新執行過，正式環境從沒成功", deployedAfter(second, job("Deploy Test", `"failure"`), job("Deploy Test", `"success"`),
			job("Deploy Production", `"skipped"`), running), first, false, []string{second}},
		{"正式環境先前失敗", deployedAfter(second, job("Deploy Production", `"failure"`), running), first, false, []string{second}},
		{"另一個分支少了改動", deployedAfter(second, running), other, false, []string{second}},
		{"找不到目前的提交", deployedAfter(missing, running), second, false, []string{missing}},
		{"重新執行成功過的部署是刻意回復", deployedAfter(second, job("Deploy Production", `"success"`), running), first, true, []string{first, second, "回復"}},
		{"查不到先前的結果時不當成回復", func(r *run) { r.respond("0", second+"\n").respondWithError("HTTP 403") }, first, false, []string{"查不到"}},
		{"查不到目前的提交時不當成第一次部署", func(r *run) { r.respondWithError("AccessDenied") }, second, false, []string{"查不到"}},
	}
	for _, test := range cases {
		t.Run(test.name, func(t *testing.T) {
			t.Parallel()
			r := newRun(t)
			test.prepare(r)
			r.env = map[string]string{
				"ENVIRONMENT": "production", "COMMIT": test.commit, "GIT_DIR": filepath.Join(repository, ".git"),
				"GITHUB_REPOSITORY": "example/example", "GITHUB_RUN_ID": "1234", "JOB_NAME": "Deploy Production",
			}
			output, succeeded := r.script("check-deployed-commit.sh")
			if succeeded != test.allowed {
				t.Fatalf("得到 %v：%s", succeeded, output)
			}
			for _, text := range test.mentions {
				if !strings.Contains(output, text) {
					t.Errorf("沒有寫出 %s：%s", text, output)
				}
			}
			if calls := strings.Count(r.read("aws/arguments"), "\n"); calls != r.calls {
				t.Errorf("查詢了 %d 次，應為 %d 次", calls, r.calls)
			}
			rollsBack := slices.Contains(test.mentions, "回復")
			if summary := r.read("summary"); rollsBack && (!strings.Contains(summary, first) || !strings.Contains(summary, second)) {
				t.Error("摘要沒有寫明從哪個提交換成哪個提交")
			}
		})
	}
}

// ---- refresh-rates.sh ----

func report(version string, items ...string) string {
	return `{"keyVersionId":"` + version + `","items":[` + strings.Join(items, ",") + `]}`
}

func item(id, outcome, category string, stored bool) string {
	text := `{"id":"` + id + `","outcome":"` + outcome + `"`
	if category != "" {
		text += `,"category":"` + category + `"`
	}
	if stored {
		return text + `,"hasStoredData":true}`
	}
	return text + `,"hasStoredData":false}`
}

func failedRun(report string) string {
	return `{"errorMessage":"` + strings.ReplaceAll(report, `"`, `\"`) + `","errorType":"RefreshFailed"}`
}

var (
	updated       = []string{item("rates#TWD", "updated", "", true), item("currencies", "updated", "", true)}
	unavailable   = []string{item("rates#TWD", "failed", "provider-unavailable", true), item("currencies", "failed", "quota-reached", true)}
	withoutStored = []string{item("rates#TWD", "failed", "provider-unavailable", true), item("currencies", "failed", "provider-unavailable", false)}
	rejected      = []string{item("rates#TWD", "failed", "key-rejected", true), item("currencies", "failed", "provider-unavailable", true)}
	internal      = []string{item("rates#TWD", "failed", "internal", true), item("currencies", "updated", "", true)}
)

// spectra-scenario: backend-deployment / The exchange rate provider is down during a deployment
// spectra-scenario: backend-deployment / The new exchange rate key is wrong
// spectra-scenario: backend-deployment / Replacing the exchange rate key
func TestRefreshResultDecidesTheDeployment(t *testing.T) {
	cases := []struct {
		name     string
		prepare  func(*run)
		allowed  bool
		mentions string
	}{
		{"成功", func(r *run) { r.respondToInvoke(report(newVersion, updated...)) }, true, "Key 已驗證"},
		{"第二次才讀到新的版本", func(r *run) {
			r.respondToInvoke(report(oldVersion, updated...)).respondToInvoke(report(newVersion, updated...))
		}, true, "Key 已驗證"},
		{"三次都是舊的版本", func(r *run) {
			for range 3 {
				r.respondToInvoke(report(oldVersion, updated...))
			}
		}, false, "版本"},
		{"舊的版本被拒絕之後換成新的", func(r *run) {
			r.failInvoke(failedRun(report(oldVersion, rejected...))).respondToInvoke(report(newVersion, updated...))
		}, true, "Key 已驗證"},
		{"供應商暫時不能用，已有舊資料", func(r *run) { r.failInvoke(failedRun(report(newVersion, unavailable...))) }, true, "Key 還沒有驗證"},
		{"供應商暫時不能用，沒有舊資料", func(r *run) { r.failInvoke(failedRun(report(newVersion, withoutStored...))) }, false, "provider-unavailable"},
		{"Key 被拒絕", func(r *run) { r.failInvoke(failedRun(report(newVersion, rejected...))) }, false, "key-rejected"},
		{"我們自己的錯誤", func(r *run) { r.failInvoke(failedRun(report(newVersion, internal...))) }, false, "internal"},
		{"失敗但沒有列出失敗的項目", func(r *run) { r.failInvoke(failedRun(report(newVersion, updated...))) }, false, "匯率更新失敗"},
		{"讀不到 Key", func(r *run) {
			r.failInvoke(failedRun(`{"items":[` + strings.Join(internal, ",") + `]}`))
		}, false, "internal"},
		{"函式逾時", func(r *run) {
			r.failInvoke(`{"errorType":"Sandbox.Timedout","errorMessage":"RequestId: example Error: Task timed out"}`)
		}, false, "Sandbox.Timedout"},
		{"成功但沒有版本", func(r *run) {
			for range 3 {
				r.respondToInvoke(`{"items":[]}`)
			}
		}, false, "版本"},
	}
	for _, test := range cases {
		t.Run(test.name, func(t *testing.T) {
			t.Parallel()
			r := newRun(t)
			r.env = map[string]string{"ENVIRONMENT": "test", "EXPECTED_VERSION_ID": newVersion}
			test.prepare(r)
			output, succeeded := r.script("refresh-rates.sh")
			if succeeded != test.allowed {
				t.Fatalf("得到 %v：%s", succeeded, output)
			}
			if !strings.Contains(output+r.read("summary"), test.mentions) {
				t.Errorf("沒有寫出 %q：%s", test.mentions, output)
			}
			if used := strings.Count(r.read("aws/arguments"), "lambda invoke"); used != r.calls {
				t.Errorf("執行了 %d 次，應為 %d 次", used, r.calls)
			}
			if calls := r.read("aws/arguments"); !strings.Contains(calls, `{"force":true}`) || !strings.Contains(calls, "--function-name "+templateName(t, "RefreshRatesFunction", "FunctionName")+" ") {
				t.Errorf("執行的方式不對：%s", calls)
			}
		})
	}
}

// ---- firebase-app-ids.sh ----

// spectra-scenario: backend-deployment / The App ID of the iOS app is entered in the wrong secret
func TestAppIDsMustMatchTheirPlatform(t *testing.T) {
	cases := []struct {
		name        string
		environment string
		env         map[string]string
		list        string
		mentions    string
	}{
		{"只有 iOS", "production", map[string]string{"FIREBASE_IOS_APP_ID": iosAppID}, iosAppID, "iOS"},
		{"加上 Android", "production", map[string]string{"FIREBASE_IOS_APP_ID": iosAppID, "FIREBASE_ANDROID_APP_ID": androidAppID},
			iosAppID + "," + androidAppID, "Android"},
		{"測試環境加上部署測試用的 App", "test", map[string]string{"FIREBASE_IOS_APP_ID": iosAppID, "SMOKE_APP_ID": smokeAppID},
			iosAppID + "," + smokeAppID, "部署測試"},
		{"缺少 iOS", "production", map[string]string{"FIREBASE_ANDROID_APP_ID": androidAppID}, "", "FIREBASE_IOS_APP_ID"},
		{"iOS 填成 Android", "production", map[string]string{"FIREBASE_IOS_APP_ID": androidAppID}, "", "FIREBASE_IOS_APP_ID"},
		{"Android 填成 iOS", "production", map[string]string{"FIREBASE_IOS_APP_ID": iosAppID, "FIREBASE_ANDROID_APP_ID": iosAppID}, "", "FIREBASE_ANDROID_APP_ID"},
		{"一次填了兩個", "production", map[string]string{"FIREBASE_IOS_APP_ID": iosAppID + "," + iosAppID}, "", "FIREBASE_IOS_APP_ID"},
		{"測試環境缺少部署測試用的 App", "test", map[string]string{"FIREBASE_IOS_APP_ID": iosAppID}, "", "SMOKE_APP_ID"},
		{"部署測試用的 App 和 iOS 相同", "test", map[string]string{"FIREBASE_IOS_APP_ID": iosAppID, "SMOKE_APP_ID": iosAppID}, "", "SMOKE_APP_ID"},
		{"正式環境不接受部署測試用的 App", "production", map[string]string{"FIREBASE_IOS_APP_ID": iosAppID, "SMOKE_APP_ID": smokeAppID}, "", "SMOKE_APP_ID"},
	}
	for _, test := range cases {
		t.Run(test.name, func(t *testing.T) {
			t.Parallel()
			r := newRun(t)
			r.env = map[string]string{"ENVIRONMENT": test.environment}
			for name, value := range test.env {
				r.env[name] = value
			}
			list := filepath.Join(r.folder, "app-ids")
			output, succeeded := r.script("firebase-app-ids.sh", list)
			if succeeded != (test.list != "") || r.read("app-ids") != test.list {
				t.Fatalf("得到 %v %q：%s", succeeded, r.read("app-ids"), output)
			}
			visible := output + r.read("summary") + r.read("output")
			if !strings.Contains(visible, test.mentions) {
				t.Errorf("沒有寫出 %q：%s", test.mentions, visible)
			}
			if slices.ContainsFunc([]string{iosAppID, androidAppID, smokeAppID}, func(id string) bool { return strings.Contains(visible, id) }) {
				t.Error("輸出含有 App ID")
			}
		})
	}
}

// ---- require-settings.sh ----

// 填錯欄位的識別碼要在這裡就擋下：到了換發才失敗時，新版已經上線
//
// U+00A0 從網頁複製時常常混進來，看起來和空白一樣，函式會因此無法啟動
func TestSettingInTheWrongFormatIsNamed(t *testing.T) {
	const (
		rule         = "ANTHROPIC_FEDERATION_RULE_ID"
		organization = "ANTHROPIC_ORGANIZATION_ID"
		other        = "FIREBASE_PROJECT_ID"
	)
	for name, test := range map[string]struct {
		setting, value string
		allowed        bool
	}{
		"規則":             {rule, "fdrl_example", true},
		"規則欄位填了組織":       {rule, "00000000-0000-0000-0000-000000000000", false},
		"規則欄位填了服務帳號":     {rule, "svac_example", false},
		"規則只有開頭":         {rule, "fdrl_", false},
		"規則前面多了文字":       {rule, "ID:fdrl_example", false},
		"規則結尾有 U+00A0":   {rule, "fdrl_example\u00a0", false},
		"組織":             {organization, "00000000-0000-0000-0000-00000000abCD", true},
		"組織欄位填了規則":       {organization, "fdrl_example", false},
		"組織少了一段":         {organization, "00000000-0000-0000-000000000000", false},
		"組織結尾多了文字":       {organization, "00000000-0000-0000-0000-000000000000/", false},
		"其他設定":           {other, "example-project", true},
		"其他設定中間有 U+00A0": {other, "example\u00a0project", false},
		"其他設定有全形字元":      {other, "example－project", false},
		"其他設定有控制字元":      {other, "example\x01", false},
	} {
		t.Run(name, func(t *testing.T) {
			t.Parallel()
			r := newRun(t)
			r.env = map[string]string{test.setting: test.value, "LC_ALL": "en_US.UTF-8"}
			output, succeeded := r.script("require-settings.sh", test.setting)
			if succeeded != test.allowed || strings.Contains(output, test.setting) == test.allowed {
				t.Fatalf("得到 %v：%s", succeeded, output)
			}
			if strings.Contains(output, test.value) {
				t.Errorf("印出了設定的值：%s", output)
			}
		})
	}
}

func TestMissingSettingIsNamed(t *testing.T) {
	r := newRun(t)
	r.env = map[string]string{"FIRST": "value", "SECOND": "", "THIRD": " value"}
	output, succeeded := r.script("require-settings.sh", "FIRST", "SECOND", "THIRD", "FOURTH")
	if succeeded || strings.Contains(output, "FIRST") {
		t.Fatalf("得到 %v：%s", succeeded, output)
	}
	for _, name := range []string{"SECOND", "THIRD", "FOURTH"} {
		if !strings.Contains(output, name) {
			t.Errorf("沒有指出 %s：%s", name, output)
		}
	}
	if output, succeeded := r.script("require-settings.sh", "FIRST"); !succeeded {
		t.Fatal(output)
	}
}

// ---- check-environment-protection.sh ----

// spectra-scenario: backend-deployment / The required reviewer was removed
func TestEnvironmentsMustStayProtected(t *testing.T) {
	const (
		reviewers = `{"type":"required_reviewers","reviewers":[{"type":"User","reviewer":{"id":1}}]}`
		byName    = `{"protected_branches":false,"custom_branch_policies":true}`
		noBypass  = `"can_admins_bypass":false`
	)
	settings := func(rules, branches, bypass string) string {
		return `{"protection_rules":[` + rules + `],"deployment_branch_policy":` + branches + `,` + bypass + `}`
	}
	policies := func(names ...string) string {
		var list []string
		for _, name := range names {
			list = append(list, `{"id":1,"name":"`+name+`","type":"branch"}`)
		}
		return `{"total_count":` + fmt.Sprint(len(names)) + `,"branch_policies":[` + strings.Join(list, ",") + `]}`
	}
	protected := settings(`{"type":"branch_policy"},`+reviewers, byName, noBypass)
	permanent := policies("main", "features/kmp-3.0.0")
	cases := []struct {
		name        string
		environment string
		responses   []string
		mentions    string
	}{
		{"正式環境的保護齊全", "production", []string{protected, permanent}, ""},
		{"正式環境只剩 main", "production", []string{protected, policies("main")}, ""},
		{"測試環境多了工作分支，不需要核准", "test",
			[]string{settings(`{"type":"branch_policy"}`, byName, `"can_admins_bypass":true`), policies("main", "features/kmp-3.0.0", "features/backend-*")}, ""},
		{"沒有核准者", "production", []string{settings(`{"type":"branch_policy"}`, byName, noBypass), permanent}, "核准者"},
		{"核准者是空的", "production", []string{settings(`{"type":"required_reviewers","reviewers":[]}`, byName, noBypass), permanent}, "核准者"},
		{"管理員可以略過", "production", []string{settings(reviewers, byName, `"can_admins_bypass":true`), permanent}, "略過"},
		{"回應沒有寫明管理員能不能略過", "production", []string{settings(reviewers, byName, `"id":1`), permanent}, "略過"},
		{"沒有限制分支", "production", []string{settings(reviewers, "null", noBypass)}, "以名稱限制"},
		{"只限受保護的分支", "production", []string{settings(reviewers, `{"protected_branches":true,"custom_branch_policies":false}`, noBypass)}, "以名稱限制"},
		{"分支清單是空的", "production", []string{protected, policies()}, "main"},
		{"正式環境允許所有分支", "production", []string{protected, policies("main", "*")}, "main"},
		{"正式環境允許工作分支", "production", []string{protected, policies("main", "features/backend-*")}, "main"},
		{"正式環境允許標籤", "production", []string{protected, `{"branch_policies":[{"id":1,"name":"main","type":"tag"}]}`}, "main"},
		{"測試環境允許所有分支", "test", []string{settings("", byName, noBypass), policies("*")}, "features/backend-*"},
		{"還沒建立", "production", nil, "backend-production"},
	}
	for _, test := range cases {
		t.Run(test.name, func(t *testing.T) {
			t.Parallel()
			r := newRun(t)
			r.env = map[string]string{"ENVIRONMENT": test.environment, "GITHUB_REPOSITORY": "example/example"}
			for _, response := range test.responses {
				r.respond("0", response)
			}
			if test.responses == nil {
				r.respondWithError("HTTP 404")
			}
			output, succeeded := r.script("check-environment-protection.sh")
			if succeeded != (test.mentions == "") || !strings.Contains(output, test.mentions) {
				t.Fatalf("得到 %v：%s", succeeded, output)
			}
			if !strings.Contains(r.read("aws/arguments"), "environments/backend-"+test.environment) {
				t.Errorf("查詢的是 %s", r.read("aws/arguments"))
			}
		})
	}
}

// ---- check-alarm-recipient.sh ----

// spectra-scenario: backend-deployment / Nobody receives the alarms
func TestDeploymentStopsWhenNobodyReceivesTheAlarms(t *testing.T) {
	for confirmed, allowed := range map[string]bool{"1": true, "2": true, "0": false, "None": false} {
		t.Run(confirmed, func(t *testing.T) {
			t.Parallel()
			r := newRun(t)
			r.env = map[string]string{"ENVIRONMENT": "production", "ALARM_TOPIC_ARN": "example-topic"}
			r.respond("0", confirmed+"\n")
			output, succeeded := r.script("check-alarm-recipient.sh")
			if succeeded != allowed || (!allowed && !strings.Contains(output, "訂閱")) {
				t.Fatalf("得到 %v：%s", succeeded, output)
			}
		})
	}
}

// ---- upload-package.sh ----

func TestPackageIsUploadedOnceUnderItsHash(t *testing.T) {
	const content = "example package"
	sum := fmt.Sprintf("%x", sha256.Sum256([]byte(content)))
	cases := []struct {
		name     string
		expected string
		prepare  func(*run)
		allowed  bool
	}{
		{"第一次上傳", sum, func(r *run) { r.respond("0", "{}") }, true},
		{"內容相同的檔案已經存在", sum, func(r *run) {
			r.respondWithError("An error occurred (PreconditionFailed) when calling the PutObject operation")
		}, true},
		{"同時上傳時重試", sum, func(r *run) { r.respondWithError("An error occurred (ConditionalRequestConflict)").respond("0", "{}") }, true},
		{"沒有權限", sum, func(r *run) { r.respondWithError("An error occurred (AccessDenied)") }, false},
		{"和建置時的內容不同", strings.Repeat("0", 64), func(*run) {}, false},
	}
	for _, test := range cases {
		t.Run(test.name, func(t *testing.T) {
			t.Parallel()
			r := newRun(t)
			test.prepare(r)
			r.write("api.zip", content, 0o644)
			r.env = map[string]string{"ARTIFACT_BUCKET": "example-bucket"}
			output, succeeded := r.script("upload-package.sh", "api", filepath.Join(r.folder, "api.zip"), test.expected)
			if succeeded != test.allowed {
				t.Fatalf("得到 %v：%s", succeeded, output)
			}
			if uploaded := strings.Count(r.read("aws/arguments"), "s3api put-object"); uploaded != r.calls {
				t.Errorf("上傳了 %d 次，應為 %d 次", uploaded, r.calls)
			}
			if want := "api_package_key=functions/" + sum + ".zip"; test.allowed && !strings.Contains(r.read("output"), want) {
				t.Errorf("輸出是 %q", r.read("output"))
			}
			if r.calls > 0 && !strings.Contains(r.read("aws/arguments"), "--if-none-match *") {
				t.Error("沒有避免覆寫已經存在的檔案")
			}
		})
	}
}

// ---- deploy-stack.sh ----

func deployEnvironment(environment, concurrency string, folder string) map[string]string {
	return map[string]string{
		"ENVIRONMENT": environment, "COMMIT": strings.Repeat("c", 40), "ARTIFACT_BUCKET": "example-bucket",
		"API_ID": "example-api", "ALARM_TOPIC_ARN": "example-topic",
		"API_PACKAGE_KEY": "functions/api.zip", "REFRESH_RATES_PACKAGE_KEY": "functions/refresh-rates.zip",
		"EXECUTION_ROLE_ARN": "example-role", "FIREBASE_PROJECT_ID": "example-project",
		"APP_IDS_FILE": filepath.Join(folder, "app-ids"), "API_RESERVED_CONCURRENCY": concurrency,
		"ANTHROPIC_FEDERATION_RULE_ID": providertest.RuleID, "ANTHROPIC_ORGANIZATION_ID": providertest.OrganizationID,
	}
}

func TestStackIsUpdatedThenProtected(t *testing.T) {
	for _, test := range []struct{ environment, concurrency string }{{"test", ""}, {"production", "20"}} {
		t.Run(test.environment, func(t *testing.T) {
			t.Parallel()
			r := newRun(t)
			r.write("app-ids", iosAppID, 0o600)
			r.env = deployEnvironment(test.environment, test.concurrency, r.folder)
			r.respond("0", "")
			if test.environment == "production" {
				r.respond("0", "")
			}
			output, succeeded := r.script("deploy-stack.sh")
			if !succeeded {
				t.Fatal(output)
			}
			calls := strings.Split(strings.TrimSpace(r.read("aws/arguments")), "\n")
			want := []string{"cloudformation deploy ", "cloudformation update-termination-protection "}
			if test.environment == "test" {
				want = want[:1]
			}
			if len(calls) != len(want) {
				t.Fatalf("呼叫是 %q", calls)
			}
			for index, prefix := range want {
				if !strings.HasPrefix(calls[index], prefix) || !strings.Contains(calls[index], "--stack-name buyledger-backend-"+test.environment+" ") {
					t.Errorf("第 %d 個呼叫是 %q", index+1, calls[index])
				}
			}
			for _, option := range []string{"--role-arn example-role", "--no-fail-on-empty-changeset", "--tags Project=BuyLedger Environment=" + test.environment} {
				if !strings.Contains(calls[0], option) {
					t.Errorf("更新 stack 時沒有 %q", option)
				}
			}
			var parameters []struct{ ParameterKey, ParameterValue string }
			if err := json.Unmarshal([]byte(r.read("aws/file-1")), &parameters); err != nil {
				t.Fatal(err)
			}
			got := map[string]string{}
			for _, parameter := range parameters {
				got[parameter.ParameterKey] = parameter.ParameterValue
			}
			if want := map[string]string{
				"Environment": test.environment, "Commit": strings.Repeat("c", 40), "ApiId": "example-api", "AlarmTopicArn": "example-topic", "ArtifactBucket": "example-bucket",
				"ApiPackageKey": "functions/api.zip", "RefreshRatesPackageKey": "functions/refresh-rates.zip",
				"FirebaseProjectId": "example-project", "FirebaseAppIds": iosAppID, "ApiReservedConcurrency": test.concurrency,
				"AnthropicFederationRuleId": providertest.RuleID, "AnthropicOrganizationId": providertest.OrganizationID,
			}; !maps.Equal(got, want) {
				t.Errorf("參數是 %v", got)
			}
			// 沒有傳入的參數會沿用 stack 上一次的值，之後改模板的預設值不會生效，也不會報錯
			if declared := slices.Sorted(maps.Keys(templatetest.Load(t).Parameters)); !slices.Equal(slices.Sorted(maps.Keys(got)), declared) {
				t.Errorf("模板的參數是 %v，傳入的是 %v", declared, slices.Sorted(maps.Keys(got)))
			}
			if summary := r.read("summary"); !strings.Contains(summary, test.environment) || !strings.Contains(summary, strings.Repeat("c", 40)) {
				t.Errorf("摘要沒有環境與提交：%q", summary)
			}
			for _, identifier := range []string{iosAppID, providertest.RuleID, providertest.OrganizationID} {
				if strings.Contains(output+r.read("summary")+strings.Join(calls, ""), identifier) {
					t.Errorf("輸出或參數含有 %s", identifier)
				}
			}
		})
	}
}

func TestFailedUpdateStopsAndNamesTheResource(t *testing.T) {
	started := time.Now().Truncate(time.Second)
	r := newRun(t)
	r.write("app-ids", iosAppID, 0o600)
	r.env = deployEnvironment("test", "", r.folder)
	r.respondWithError("Failed to create/update the stack").respond("0", "ApiFunction\tAWS::Lambda::Function\tUPDATE_FAILED\n")
	output, succeeded := r.script("deploy-stack.sh")
	if succeeded || !strings.Contains(output, "ApiFunction") {
		t.Fatalf("得到 %v：%s", succeeded, output)
	}
	// 失敗原因可能帶有 ARN，只列出資源名稱與狀態
	if strings.Contains(r.read("aws/arguments"), "ResourceStatusReason") {
		t.Error("查詢了失敗原因")
	}
	// 事件包含以前的部署，不限制時間的話會列出早就排除的失敗
	since := regexp.MustCompile(`Timestamp>='([^']+)'`).FindStringSubmatch(r.read("aws/arguments"))
	if since == nil {
		t.Fatal("查詢事件時沒有限制在這次部署")
	}
	if from, err := time.Parse(time.RFC3339, since[1]); err != nil || from.Before(started) || from.After(time.Now()) {
		t.Errorf("事件從 %q 開始列出，部署是 %v 開始的", since[1], started)
	}
}

func TestMissingConcurrencySettingIsNotTreatedAsNone(t *testing.T) {
	r := newRun(t)
	r.write("app-ids", iosAppID, 0o600)
	r.env = deployEnvironment("production", "", r.folder)
	delete(r.env, "API_RESERVED_CONCURRENCY")
	if output, succeeded := r.script("deploy-stack.sh"); succeeded || !strings.Contains(output, "API_RESERVED_CONCURRENCY") || r.read("aws/arguments") != "" {
		t.Fatalf("得到 %v：%s", succeeded, output)
	}
}

// 公開的 log 要能分辨沒有權限與暫時性的錯誤，但不能印出帶有 ARN 的內容
func TestFailuresNameOnlyTheErrorCode(t *testing.T) {
	const (
		account = "123456789012"
		detail  = "User: arn:aws:sts::" + account + ":assumed-role/example is not authorized"
	)
	cases := []struct {
		name      string
		script    string
		arguments []string
		before    int
		after     int
		operation string
		env       func(folder string) map[string]string
	}{
		{"讀取 bootstrap stack", "bootstrap-outputs.sh", nil, 0, 0, "DescribeStacks", nil},
		{"查詢目前的提交", "check-deployed-commit.sh", nil, 0, 0, "DescribeStacks", nil},
		{"寫入 Key", "provider-keys.sh", []string{"write"}, 0, 0, "PutSecretValue", func(string) map[string]string {
			return map[string]string{"EXCHANGE_RATE_API_KEY": ratesKey}
		}},
		{"執行匯率更新", "refresh-rates.sh", nil, 0, 0, "Invoke", nil},
		{"檢查 AI 供應商的憑證", "check-ai-credential.sh", nil, 0, 0, "Invoke", nil},
		{"上傳執行檔", "upload-package.sh", []string{"api"}, 0, 0, "PutObject", nil},
		{"更新 stack", "deploy-stack.sh", nil, 0, 1, "GetTemplateSummary",
			func(folder string) map[string]string { return deployEnvironment("production", "20", folder) }},
		{"開啟終止保護", "deploy-stack.sh", nil, 1, 0, "UpdateTerminationProtection",
			func(folder string) map[string]string { return deployEnvironment("production", "20", folder) }},
		{"查詢警報的訂閱", "check-alarm-recipient.sh", nil, 0, 0, "GetTopicAttributes", nil},
	}
	for _, test := range cases {
		t.Run(test.name, func(t *testing.T) {
			t.Parallel()
			r := newRun(t)
			r.env = map[string]string{
				"ENVIRONMENT": "production", "COMMIT": strings.Repeat("c", 40), "ALARM_TOPIC_ARN": "example-topic",
				"EXPECTED_VERSION_ID": newVersion, "ARTIFACT_BUCKET": "example-bucket",
			}
			if test.env != nil {
				maps.Copy(r.env, test.env(r.folder))
			}
			r.write("app-ids", iosAppID, 0o600)
			for range test.before {
				r.respond("0", "")
			}
			r.respondWithError("\nAn error occurred (AccessDenied) when calling the " + test.operation + " operation: " + detail + "\n")
			for range test.after {
				r.respond("0", "")
			}
			if test.script == "upload-package.sh" {
				r.write("api.zip", "example", 0o644)
				test.arguments = append(test.arguments, filepath.Join(r.folder, "api.zip"), fmt.Sprintf("%x", sha256.Sum256([]byte("example"))))
			}
			output, succeeded := r.script(test.script, test.arguments...)
			if succeeded || !strings.Contains(output, "::error::") || !strings.Contains(output, "AccessDenied ("+test.operation+")") {
				t.Fatalf("得到 %v：%s", succeeded, output)
			}
			if strings.Contains(output, account) || strings.Contains(output, "arn:") {
				t.Errorf("輸出含有 ARN：%s", output)
			}
		})
	}
}

// ---- 部署角色的權限 ----

// 腳本用到的每個指令需要的權限；cloudformation deploy 會呼叫的 API 取自 AWS CLI 的原始碼，傳入標籤需要的動作取自 IAM 的動作清單
var commandActions = map[string][]string{
	"cloudformation deploy": {
		"cloudformation:CreateChangeSet", "cloudformation:DescribeChangeSet", "cloudformation:DescribeStacks",
		"cloudformation:ExecuteChangeSet", "cloudformation:GetTemplateSummary", "cloudformation:TagResource",
		"cloudformation:UntagResource", "iam:PassRole",
	},
	"cloudformation describe-stack-events":         {"cloudformation:DescribeStackEvents"},
	"cloudformation describe-stacks":               {"cloudformation:DescribeStacks"},
	"cloudformation update-termination-protection": {"cloudformation:UpdateTerminationProtection"},
	"lambda invoke":                   {"lambda:InvokeFunction"},
	"s3api put-object":                {"s3:PutObject"},
	"secretsmanager put-secret-value": {"secretsmanager:PutSecretValue"},
	"sns get-topic-attributes":        {"sns:GetTopicAttributes"},
}

// 假的 AWS CLI 不檢查權限，少給的權限要到真的部署時才會發現
func TestDeployRoleAllowsExactlyWhatTheScriptsCall(t *testing.T) {
	files, err := filepath.Glob("*.sh")
	if err != nil {
		t.Fatal(err)
	}
	needed := map[string]bool{}
	call := regexp.MustCompile(`\baws ([a-z0-9]+ [a-z-]+)`)
	for _, file := range files {
		data, err := os.ReadFile(file)
		if err != nil {
			t.Fatal(err)
		}
		for line := range strings.Lines(string(data)) {
			if strings.HasPrefix(strings.TrimSpace(line), "#") {
				continue
			}
			for _, match := range call.FindAllStringSubmatch(line, -1) {
				actions, known := commandActions[match[1]]
				if !known {
					t.Errorf("%s 用到 aws %s，沒有寫明它需要的權限", file, match[1])
				}
				for _, action := range actions {
					needed[action] = true
				}
			}
		}
	}
	if want, got := slices.Sorted(maps.Keys(needed)), templatetest.LoadBootstrap(t).AllowedActions(t, "DeployRole"); !slices.Equal(got, want) {
		t.Errorf("部署角色的權限是\n%v\n腳本需要\n%v", got, want)
	}
}

// ---- bootstrap-outputs.sh ----

// bootstrapOutputs 是 bootstrap stack 的輸出值，changes 覆寫個別的值，空字串代表沒有這個輸出
func bootstrapOutputs(changes map[string]string) string {
	values := map[string]string{
		"Version": "2", "ApiId": "example-api", "ApiEndpoint": "https://example-api.invalid", "AlarmTopicArn": "example-topic",
		"ArtifactBucketName": "example-bucket", "ExecutionRoleArn": "example-role", "DeployRoleArn": "example-deploy-role",
	}
	maps.Copy(values, changes)
	var list []map[string]string
	for _, name := range slices.Sorted(maps.Keys(values)) {
		if values[name] != "" {
			list = append(list, map[string]string{"OutputKey": name, "OutputValue": values[name]})
		}
	}
	data, _ := json.Marshal(list)
	return string(data)
}

// spectra-scenario: backend-deployment / Reading a public deployment log
func TestBootstrapOutputsAreMaskedBeforeUse(t *testing.T) {
	r := newRun(t)
	r.env = map[string]string{"ENVIRONMENT": "test"}
	r.respond("0", bootstrapOutputs(map[string]string{"Version": "12"}))
	output, succeeded := r.script("bootstrap-outputs.sh")
	if !succeeded {
		t.Fatal(output)
	}
	const want = "api_endpoint=https://example-api.invalid\napi_id=example-api\nartifact_bucket=example-bucket\n" +
		"execution_role_arn=example-role\nalarm_topic_arn=example-topic\n"
	if got := r.read("output"); got != want {
		t.Errorf("輸出是 %q", got)
	}
	for _, value := range []string{"https://example-api.invalid", "example-api.invalid", "example-api"} {
		if !strings.Contains(output, "::add-mask::"+value+"\n") {
			t.Errorf("沒有遮蔽 %s：%s", value, output)
		}
	}
	for line := range strings.Lines(output) {
		if strings.Contains(line, "example-api") && !strings.HasPrefix(line, "::add-mask::") {
			t.Errorf("輸出含有主機名稱：%s", line)
		}
	}
}

// spectra-scenario: backend-deployment / The bootstrap stack is outdated
func TestOutdatedBootstrapStopsTheDeployment(t *testing.T) {
	cases := map[string]struct {
		prepare  func(*run)
		mentions string
	}{
		"還沒部署": {func(r *run) {
			r.respondWithError("An error occurred (ValidationError) when calling the DescribeStacks operation: example")
		}, "ValidationError"},
		"沒有輸出值":  {func(r *run) { r.respond("0", "null\n") }, "Version"},
		"版本太舊":   {func(r *run) { r.respond("0", bootstrapOutputs(map[string]string{"Version": "1"})) }, "舊的版本"},
		"版本不是數字": {func(r *run) { r.respond("0", bootstrapOutputs(map[string]string{"Version": "one"})) }, "舊的版本"},
		"缺少 API": {func(r *run) { r.respond("0", bootstrapOutputs(map[string]string{"ApiId": ""})) }, "ApiId"},
		"缺少執行角色": {func(r *run) { r.respond("0", bootstrapOutputs(map[string]string{"ExecutionRoleArn": ""})) }, "ExecutionRoleArn"},
	}
	for name, test := range cases {
		t.Run(name, func(t *testing.T) {
			t.Parallel()
			r := newRun(t)
			r.env = map[string]string{"ENVIRONMENT": "test"}
			test.prepare(r)
			output, succeeded := r.script("bootstrap-outputs.sh")
			if succeeded || !strings.Contains(output, "infra/bootstrap.yaml") || !strings.Contains(output, test.mentions) {
				t.Fatalf("得到 %v：%s", succeeded, output)
			}
		})
	}
}

// 腳本要求的版本比模板新時，照文件重新部署也過不了；比模板舊時，忘記重新部署就不會被發現
func TestRequiredBootstrapVersionMatchesTheTemplate(t *testing.T) {
	script, err := os.ReadFile("bootstrap-outputs.sh")
	if err != nil {
		t.Fatal(err)
	}
	version := fmt.Sprint(templatetest.LoadBootstrap(t).Outputs["Version"]["Value"])
	if !strings.Contains(string(script), "\nrequired_version="+version+"\n") {
		t.Errorf("模板的版本是 %s，和腳本要求的不同", version)
	}
}

// 部署流程不會套用 bootstrap.yaml，忘記重新部署時測試與部署都會成功；所以改了內容就先在這裡停下來
func TestChangingTheBootstrapTemplateIsDeliberate(t *testing.T) {
	const reviewed = "526b01d00633c4fa9c0108461a2db8d1dfaba7415a6418bb15aa652c5b611338"
	data, err := os.ReadFile("../infra/bootstrap.yaml")
	if err != nil {
		t.Fatal(err)
	}
	digest := sha256.New()
	for line := range strings.Lines(string(data)) {
		// 只改註解不需要重新部署
		if text := strings.TrimSpace(line); text != "" && !strings.HasPrefix(text, "#") {
			fmt.Fprintln(digest, strings.TrimRight(line, " \n"))
		}
	}
	if current := fmt.Sprintf("%x", digest.Sum(nil)); current != reviewed {
		t.Errorf("bootstrap.yaml 的內容改變了，兩個環境都要由開發者重新部署。\n"+
			"腳本或 service.yaml 需要新的內容時，把 Version 與 bootstrap-outputs.sh 的 required_version 一起加 1，再把這裡的摘要換成\n%s", current)
	}
}

// 名稱不一致時，查詢會得到空的值：提交檢查會當成第一次部署，其餘的會讓每次部署都失敗
func TestScriptsReadOutputsThatExist(t *testing.T) {
	outputs := map[string]map[string]map[string]any{
		"require_output": templatetest.LoadBootstrap(t).Outputs, "stack_output": templatetest.Load(t).Outputs,
	}
	call := regexp.MustCompile(`(?m)^(?:[^#\n]*[( ])?(require_output|stack_output "\$service_stack") ([A-Za-z]+)`)
	files, _ := filepath.Glob("*.sh")
	found := map[string]int{}
	for _, file := range files {
		data, err := os.ReadFile(file)
		if err != nil {
			t.Fatal(err)
		}
		for _, match := range call.FindAllStringSubmatch(string(data), -1) {
			function, _, _ := strings.Cut(match[1], " ")
			found[function]++
			if outputs[function][match[2]] == nil {
				t.Errorf("%s 讀取的 %s 不在模板的 Outputs", file, match[2])
			}
		}
	}
	if found["require_output"] != 6 || found["stack_output"] != 1 {
		t.Errorf("找到的查詢是 %v", found)
	}
	if value := templatetest.Load(t).Outputs["Commit"]["Value"]; value != "Commit" {
		t.Errorf("Commit 輸出的是 %v", value)
	}
}
