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
	"slices"
	"strings"
	"testing"
)

const (
	anthropicKey = "example-anthropic-key-not-real"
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

// fail 準備下一次 AWS CLI 失敗，message 是標準錯誤的內容
func (r *run) fail(message string) *run {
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

// invoke 準備下一次 lambda invoke 的回應，failed 是函式以失敗結束
func (r *run) invoke(failed bool, payload string) *run {
	output := `{"StatusCode":200}`
	if failed {
		output = `{"StatusCode":200,"FunctionError":"Unhandled"}`
	}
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

// ---- provider-keys.sh ----

// spectra-scenario: backend-deployment / A key was never entered in GitHub
func TestUnusableKeysAreRejectedBeforeAnythingIsWritten(t *testing.T) {
	cases := map[string]struct{ name, value string }{
		"沒有設定 AI 供應商的 Key": {"ANTHROPIC_API_KEY", ""},
		"沒有設定匯率供應商的 Key":   {"EXCHANGE_RATE_API_KEY", ""},
		"結尾有換行":            {"ANTHROPIC_API_KEY", anthropicKey + "\n"},
		"中間有空白":            {"EXCHANGE_RATE_API_KEY", "example key"},
		"含有控制字元":           {"ANTHROPIC_API_KEY", "example\x01key"},
		"含有看不見的字元":         {"ANTHROPIC_API_KEY", "example\u200bkey"},
		"貼成 JSON":          {"ANTHROPIC_API_KEY", `{"key":"example"}`},
	}
	for name, test := range cases {
		for _, action := range []string{"check", "write"} {
			t.Run(name+"/"+action, func(t *testing.T) {
				r := newRun(t)
				r.env = map[string]string{
					"ENVIRONMENT": "test", "ANTHROPIC_API_KEY": anthropicKey, "EXCHANGE_RATE_API_KEY": ratesKey, test.name: test.value,
				}
				output, succeeded := r.script("provider-keys.sh", action)
				if succeeded || !strings.Contains(output, test.name) {
					t.Fatalf("應該失敗並指出 %s：%s", test.name, output)
				}
				if test.value != "" && strings.Contains(output, strings.TrimSpace(test.value)) {
					t.Fatal("輸出含有 Key 的內容")
				}
				if calls := r.read("aws/arguments"); calls != "" {
					t.Fatalf("檢查沒過仍呼叫了 AWS：%s", calls)
				}
			})
		}
	}
}

// spectra-scenario: backend-deployment / Searching the outputs of a deployment
func TestKeysAreWrittenFromRestrictedFiles(t *testing.T) {
	r := newRun(t)
	r.env = map[string]string{"ENVIRONMENT": "test", "ANTHROPIC_API_KEY": anthropicKey, "EXCHANGE_RATE_API_KEY": ratesKey}
	r.respond("0", oldVersion+"\n").respond("0", newVersion+"\n")
	output, succeeded := r.script("provider-keys.sh", "write")
	if !succeeded {
		t.Fatal(output)
	}
	calls := r.read("aws/arguments")
	for _, id := range []string{"buyledger/backend/test/anthropic", "buyledger/backend/test/exchange-rate"} {
		if !strings.Contains(calls, "secretsmanager put-secret-value --secret-id "+id+" ") {
			t.Errorf("沒有寫入 %s：%s", id, calls)
		}
	}
	if r.read("aws/file-1") != anthropicKey || r.read("aws/file-2") != ratesKey {
		t.Error("寫入的內容不對")
	}
	for _, name := range []string{"aws/mode-1", "aws/mode-2"} {
		if mode := strings.TrimSpace(r.read(name)); mode != "600" {
			t.Errorf("暫存檔的權限是 %s", mode)
		}
	}
	for path := range strings.Lines(r.read("aws/paths")) {
		if _, err := os.Stat(strings.TrimSpace(path)); !os.IsNotExist(err) {
			t.Error("暫存檔沒有刪除")
		}
	}
	for _, text := range []string{output, calls, r.read("output"), r.read("summary")} {
		if strings.Contains(text, anthropicKey) || strings.Contains(text, ratesKey) {
			t.Fatal("參數或輸出含有 Key")
		}
	}
	if !strings.Contains(r.read("output"), "exchange_rate_version_id="+newVersion) {
		t.Errorf("沒有輸出匯率 Key 的版本：%s", r.read("output"))
	}
}

func TestFailedWriteRemovesTheTemporaryFile(t *testing.T) {
	r := newRun(t)
	r.env = map[string]string{"ENVIRONMENT": "test", "ANTHROPIC_API_KEY": anthropicKey, "EXCHANGE_RATE_API_KEY": ratesKey}
	r.respond("254", "")
	if output, succeeded := r.script("provider-keys.sh", "write"); succeeded {
		t.Fatal(output)
	}
	if left, _ := filepath.Glob(filepath.Join(r.folder, "tmp", "*")); len(left) != 0 {
		t.Fatalf("暫存檔沒有刪除：%v", left)
	}
}

// ---- check-deployed-commit.sh ----

func git(t *testing.T, folder string, arguments ...string) string {
	t.Helper()
	command := exec.Command("git", append([]string{"-C", folder, "-c", "user.name=example", "-c", "user.email=example@example.invalid",
		"-c", "commit.gpgsign=false"}, arguments...)...)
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
	cases := []struct {
		name            string
		prepare         func(*run)
		commit, attempt string
		allowed         bool
		mentions        []string
	}{
		{"第一次部署沒有 stack", func(r *run) { r.fail("ValidationError: Stack with id example does not exist") }, second, "1", true, nil},
		{"第一次部署曾經失敗", deployed("None"), second, "1", true, nil},
		{"相同的提交", deployed(second), second, "1", true, nil},
		{"目前的提交是祖先", deployed(first), second, "1", true, nil},
		{"較舊的提交晚核准", deployed(second), first, "1", false, []string{second}},
		{"另一個分支少了改動", deployed(second), other, "1", false, []string{second}},
		{"找不到目前的提交", deployed(missing), second, "1", false, []string{missing}},
		{"重新執行是刻意回復", deployed(second), first, "2", true, []string{first, second}},
		{"查不到目前的提交時不當成第一次部署", func(r *run) { r.fail("AccessDenied") }, second, "1", false, []string{"查不到"}},
	}
	for _, test := range cases {
		t.Run(test.name, func(t *testing.T) {
			r := newRun(t)
			test.prepare(r)
			r.env = map[string]string{
				"ENVIRONMENT": "production", "COMMIT": test.commit, "RUN_ATTEMPT": test.attempt, "GIT_DIR": filepath.Join(repository, ".git"),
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
			if test.attempt == "2" && (!strings.Contains(r.read("summary"), first) || !strings.Contains(r.read("summary"), second)) {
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
func TestRefreshResultDecidesTheDeployment(t *testing.T) {
	cases := []struct {
		name     string
		prepare  func(*run)
		allowed  bool
		status   string
		mentions string
	}{
		{"成功", func(r *run) { r.invoke(false, report(newVersion, updated...)) }, true, "confirmed", ""},
		{"第二次才讀到新的版本", func(r *run) {
			r.invoke(false, report(oldVersion, updated...)).invoke(false, report(newVersion, updated...))
		}, true, "confirmed", ""},
		{"三次都是舊的版本", func(r *run) {
			for range 3 {
				r.invoke(false, report(oldVersion, updated...))
			}
		}, false, "", "版本"},
		{"舊的版本被拒絕之後換成新的", func(r *run) {
			r.invoke(true, failedRun(report(oldVersion, rejected...))).invoke(false, report(newVersion, updated...))
		}, true, "confirmed", ""},
		{"供應商暫時不能用，已有舊資料", func(r *run) { r.invoke(true, failedRun(report(newVersion, unavailable...))) }, true, "unconfirmed", "匯率沒有更新"},
		{"供應商暫時不能用，沒有舊資料", func(r *run) { r.invoke(true, failedRun(report(newVersion, withoutStored...))) }, false, "", "provider-unavailable"},
		{"Key 被拒絕", func(r *run) { r.invoke(true, failedRun(report(newVersion, rejected...))) }, false, "", "key-rejected"},
		{"我們自己的錯誤", func(r *run) { r.invoke(true, failedRun(report(newVersion, internal...))) }, false, "", "internal"},
		{"讀不到 Key", func(r *run) {
			r.invoke(true, failedRun(`{"items":[`+strings.Join(internal, ",")+`]}`))
		}, false, "", "internal"},
		{"函式逾時", func(r *run) {
			r.invoke(true, `{"errorType":"Sandbox.Timedout","errorMessage":"RequestId: example Error: Task timed out"}`)
		}, false, "", "Sandbox.Timedout"},
		{"成功但沒有版本", func(r *run) {
			for range 3 {
				r.invoke(false, `{"items":[]}`)
			}
		}, false, "", "版本"},
	}
	for _, test := range cases {
		t.Run(test.name, func(t *testing.T) {
			r := newRun(t)
			r.env = map[string]string{"ENVIRONMENT": "test", "EXPECTED_VERSION_ID": newVersion}
			test.prepare(r)
			output, succeeded := r.script("refresh-rates.sh")
			if succeeded != test.allowed {
				t.Fatalf("得到 %v：%s", succeeded, output)
			}
			if test.status != "" && !strings.Contains(r.read("output"), "rates="+test.status) {
				t.Errorf("輸出是 %q", r.read("output"))
			}
			if !strings.Contains(output+r.read("summary"), test.mentions) {
				t.Errorf("沒有寫出 %q：%s", test.mentions, output)
			}
			if used := strings.Count(r.read("aws/arguments"), "lambda invoke"); used != r.calls {
				t.Errorf("執行了 %d 次，應為 %d 次", used, r.calls)
			}
			if calls := r.read("aws/arguments"); !strings.Contains(calls, `{"force":true}`) || !strings.Contains(calls, "buyledger-backend-test-refresh-rates") {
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

// ---- check-production-approval.sh ----

// spectra-scenario: backend-deployment / The required reviewer was removed
func TestProductionNeedsAReviewerAndABranchLimit(t *testing.T) {
	const (
		reviewers = `{"type":"required_reviewers","reviewers":[{"type":"User","reviewer":{"id":1}}]}`
		branches  = `{"protected_branches":false,"custom_branch_policies":true}`
	)
	cases := []struct {
		name    string
		prepare func(*run)
		allowed bool
	}{
		{"有核准者與分支限制", func(r *run) {
			r.respond("0", `{"protection_rules":[{"type":"branch_policy"},`+reviewers+`],"deployment_branch_policy":`+branches+`}`)
		}, true},
		{"沒有核准者", func(r *run) {
			r.respond("0", `{"protection_rules":[{"type":"branch_policy"}],"deployment_branch_policy":`+branches+`}`)
		}, false},
		{"核准者是空的", func(r *run) {
			r.respond("0", `{"protection_rules":[{"type":"required_reviewers","reviewers":[]}],"deployment_branch_policy":`+branches+`}`)
		}, false},
		{"沒有限制分支", func(r *run) {
			r.respond("0", `{"protection_rules":[`+reviewers+`],"deployment_branch_policy":null}`)
		}, false},
		{"還沒建立", func(r *run) { r.fail("HTTP 404") }, false},
	}
	for _, test := range cases {
		t.Run(test.name, func(t *testing.T) {
			r := newRun(t)
			r.env = map[string]string{"GITHUB_REPOSITORY": "example/example"}
			test.prepare(r)
			if output, succeeded := r.script("check-production-approval.sh"); succeeded != test.allowed {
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
		{"內容相同的檔案已經存在", sum, func(r *run) { r.fail("An error occurred (PreconditionFailed) when calling the PutObject operation") }, true},
		{"同時上傳時重試", sum, func(r *run) { r.fail("An error occurred (ConditionalRequestConflict)").respond("0", "{}") }, true},
		{"沒有權限", sum, func(r *run) { r.fail("An error occurred (AccessDenied)") }, false},
		{"和建置時的內容不同", strings.Repeat("0", 64), func(*run) {}, false},
	}
	for _, test := range cases {
		t.Run(test.name, func(t *testing.T) {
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
		"API_PACKAGE_KEY": "functions/api.zip", "REFRESH_RATES_PACKAGE_KEY": "functions/refresh-rates.zip",
		"EXECUTION_ROLE_ARN": "example-role", "FIREBASE_PROJECT_ID": "example-project",
		"APP_IDS_FILE": filepath.Join(folder, "app-ids"), "API_RESERVED_CONCURRENCY": concurrency,
	}
}

// spectra-scenario: backend-deployment / Reading a public deployment log
func TestStackIsUpdatedThenProtected(t *testing.T) {
	const host = "example-host.invalid"
	for _, test := range []struct{ environment, concurrency string }{{"test", ""}, {"production", "20"}} {
		t.Run(test.environment, func(t *testing.T) {
			r := newRun(t)
			r.write("app-ids", iosAppID, 0o600)
			r.env = deployEnvironment(test.environment, test.concurrency, r.folder)
			r.respond("0", "").respond("0", "")
			if test.environment == "production" {
				r.respond("0", "")
			}
			r.respond("0", "https://"+host+"\n")
			output, succeeded := r.script("deploy-stack.sh")
			if !succeeded {
				t.Fatal(output)
			}
			calls := strings.Split(strings.TrimSpace(r.read("aws/arguments")), "\n")
			want := []string{"cloudformation deploy ", "cloudformation set-stack-policy ", "cloudformation update-termination-protection ", "cloudformation describe-stacks "}
			if test.environment == "test" {
				want = slices.Delete(want, 2, 3)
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
				"Environment": test.environment, "Commit": strings.Repeat("c", 40), "ArtifactBucket": "example-bucket",
				"ApiPackageKey": "functions/api.zip", "RefreshRatesPackageKey": "functions/refresh-rates.zip",
				"FirebaseProjectId": "example-project", "FirebaseAppIds": iosAppID, "ApiReservedConcurrency": test.concurrency,
			}; !maps.Equal(got, want) {
				t.Errorf("參數是 %v", got)
			}
			if !strings.Contains(r.read("output"), "api_endpoint=https://"+host) {
				t.Errorf("輸出是 %q", r.read("output"))
			}
			// 遮蔽的指令要在任何可能印出主機名稱的步驟之前
			for line := range strings.Lines(output) {
				if strings.Contains(line, host) && !strings.HasPrefix(line, "::add-mask::") {
					t.Errorf("輸出含有主機名稱：%s", line)
				}
			}
			if !strings.Contains(output, "::add-mask::"+host+"\n") || !strings.Contains(output, "::add-mask::https://"+host+"\n") {
				t.Error("沒有遮蔽主機名稱")
			}
			if strings.Contains(output, iosAppID) || strings.Contains(strings.Join(calls, ""), iosAppID) {
				t.Error("輸出或參數含有 App ID")
			}
		})
	}
}

func TestFailedUpdateStopsAndNamesTheResource(t *testing.T) {
	r := newRun(t)
	r.write("app-ids", iosAppID, 0o600)
	r.env = deployEnvironment("test", "", r.folder)
	r.fail("Failed to create/update the stack").respond("0", "ApiFunction\tAWS::Lambda::Function\tUPDATE_FAILED\n")
	output, succeeded := r.script("deploy-stack.sh")
	if succeeded || !strings.Contains(output, "ApiFunction") {
		t.Fatalf("得到 %v：%s", succeeded, output)
	}
	if strings.Contains(r.read("aws/arguments"), "set-stack-policy") {
		t.Error("更新失敗後仍繼續")
	}
	// 失敗原因可能帶有 ARN，只列出資源名稱與狀態
	if strings.Contains(r.read("aws/arguments"), "ResourceStatusReason") {
		t.Error("查詢了失敗原因")
	}
}

// ---- bootstrap-outputs.sh ----

func TestBootstrapOutputsAreRequired(t *testing.T) {
	r := newRun(t)
	r.env = map[string]string{"ENVIRONMENT": "test"}
	r.respond("0", "example-bucket\n").respond("0", "example-role\n")
	if output, succeeded := r.script("bootstrap-outputs.sh"); !succeeded {
		t.Fatal(output)
	}
	if got := r.read("output"); got != "artifact_bucket=example-bucket\nexecution_role_arn=example-role\n" {
		t.Errorf("輸出是 %q", got)
	}
	for _, prepare := range []func(*run){
		func(r *run) { r.fail("ValidationError: Stack with id example does not exist") },
		func(r *run) { r.respond("0", "None\n") },
	} {
		r := newRun(t)
		r.env = map[string]string{"ENVIRONMENT": "test"}
		prepare(r)
		if output, succeeded := r.script("bootstrap-outputs.sh"); succeeded || !strings.Contains(output, "bootstrap") {
			t.Errorf("得到 %v：%s", succeeded, output)
		}
	}
}
