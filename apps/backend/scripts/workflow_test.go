package scripts

import (
	"fmt"
	"maps"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"slices"
	"strings"
	"testing"

	"go.yaml.in/yaml/v3"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/templatetest"
)

type workflowStep struct {
	ID   string            `yaml:"id"`
	Name string            `yaml:"name"`
	If   string            `yaml:"if"`
	Uses string            `yaml:"uses"`
	Run  string            `yaml:"run"`
	Env  map[string]string `yaml:"env"`
	// 設定之後，步驟失敗時 job 仍會繼續
	ContinueOnError any `yaml:"continue-on-error"`
}

type workflow struct {
	On          map[string]any `yaml:"on"`
	Concurrency any            `yaml:"concurrency"`
	Jobs        map[string]struct {
		Name            string            `yaml:"name"`
		If              string            `yaml:"if"`
		Needs           any               `yaml:"needs"`
		Concurrency     map[string]any    `yaml:"concurrency"`
		Environment     string            `yaml:"environment"`
		ContinueOnError any               `yaml:"continue-on-error"`
		Permissions     map[string]string `yaml:"permissions"`
		Env             map[string]string `yaml:"env"`
		Outputs         map[string]string `yaml:"outputs"`
		Steps           []workflowStep    `yaml:"steps"`
	} `yaml:"jobs"`
}

func readDeployWorkflow(t *testing.T) workflow {
	t.Helper()
	return readWorkflow(t, "backend-deploy.yml")
}

func readWorkflow(t *testing.T, name string) workflow {
	t.Helper()
	data, err := os.ReadFile("../../../.github/workflows/" + name)
	if err != nil {
		t.Fatal(err)
	}
	var flow workflow
	if err := yaml.Unmarshal(data, &flow); err != nil {
		t.Fatal(err)
	}
	return flow
}

// spectra-scenario: backend-deployment / A pull request from a fork
func TestDeployWorkflowNeverRunsForAPullRequest(t *testing.T) {
	flow := readDeployWorkflow(t)
	if triggers := slices.Sorted(maps.Keys(flow.On)); !slices.Equal(triggers, []string{"push", "workflow_dispatch"}) {
		t.Errorf("觸發條件是 %v", triggers)
	}
	pinned := regexp.MustCompile(`^[\w./-]+@[0-9a-f]{40}$`)
	for id, job := range flow.Jobs {
		deploys := strings.HasPrefix(id, "deploy-")
		if (job.Permissions["id-token"] == "write") != deploys || (job.Environment != "") != deploys {
			t.Errorf("%s 的權限或 environment 不對：%v %q", id, job.Permissions, job.Environment)
		}
		for name, access := range job.Permissions {
			if access == "write" && name != "id-token" {
				t.Errorf("%s 可以寫入 %s", id, name)
			}
		}
		for _, step := range job.Steps {
			if step.Uses != "" && !pinned.MatchString(step.Uses) {
				t.Errorf("%s 的 %s 沒有釘選提交", id, step.Uses)
			}
		}
	}
}

// 腳本各自有測試，但漏掉步驟、順序顛倒或條件寫錯時，部署仍會成功
func TestEveryCheckRunsBeforeTheStackChanges(t *testing.T) {
	flow := readDeployWorkflow(t)
	order := []string{
		"check-environment-protection.sh",
		"require-settings.sh AWS_DEPLOY_ROLE_ARN FIREBASE_PROJECT_ID ANTHROPIC_FEDERATION_RULE_ID ANTHROPIC_ORGANIZATION_ID", "provider-keys.sh check", "firebase-app-ids.sh",
		"bootstrap-outputs.sh", "check-alarm-recipient.sh", "check-deployed-commit.sh", "upload-package.sh api ", "upload-package.sh refresh-rates ",
		"deploy-stack.sh", "provider-keys.sh write", "refresh-rates.sh", "check-ai-credential.sh", `"$RUNNER_TEMP/packages/smoke"` + "\n", "smoke\" -authenticated",
	}
	conditions := map[string]string{
		"check-deployed-commit.sh":                 "env.ENVIRONMENT == 'production'",
		"SMOKE_DEBUG_TOKEN SMOKE_FIREBASE_API_KEY": "env.ENVIRONMENT == 'test'",
		// 憑證的檢查失敗時仍執行冒煙測試，前面的步驟失敗時則不執行；檢查的步驟已經失敗，job 不會變成成功
		`"$RUNNER_TEMP/packages/smoke"` + "\n": "${{ !cancelled() && steps.refresh.outcome == 'success' }}",
		"smoke\" -authenticated":               "${{ !cancelled() && steps.smoke.outcome == 'success' && env.ENVIRONMENT == 'test' }}",
	}
	ids := map[string]string{"refresh-rates.sh": "refresh", "check-ai-credential.sh": "credential", `"$RUNNER_TEMP/packages/smoke"` + "\n": "smoke"}
	for _, id := range []string{"deploy-test", "deploy-production"} {
		steps := flow.Jobs[id].Steps
		next := 0
		for _, command := range order {
			found := -1
			for index := next; index < len(steps); index++ {
				if strings.Contains(steps[index].Run, command) {
					found = index
					break
				}
			}
			if found < 0 {
				t.Fatalf("%s 在第 %d 個步驟之後沒有執行 %q", id, next, command)
			}
			next = found + 1
		}
		for _, step := range steps {
			want := ""
			for command, condition := range conditions {
				if strings.Contains(step.Run, command) {
					want = condition
				}
			}
			if step.If != want {
				t.Errorf("%s 的 %q 條件是 %q，應為 %q", id, step.Name, step.If, want)
			}
			for command, name := range ids {
				if strings.Contains(step.Run+"\n", command) && step.ID != name {
					t.Errorf("%s 的 %q 代號是 %q，條件引用的是 %q", id, step.Name, step.ID, name)
				}
			}
		}
	}

	for id, job := range flow.Jobs {
		if job.ContinueOnError != nil {
			t.Errorf("%s 失敗時仍會繼續", id)
		}
		for _, step := range job.Steps {
			if step.ContinueOnError != nil || strings.Contains(step.Run, "||") {
				t.Errorf("%s 的 %q 失敗時仍會繼續", id, step.Name)
			}
		}
	}

	build := flow.Jobs["build"].Steps
	first := slices.IndexFunc(build, func(step workflowStep) bool { return step.Run != "" })
	if run := build[first].Run; !strings.Contains(run, "for name in test production") || !strings.Contains(run, "check-environment-protection.sh") {
		t.Errorf("建置最先執行的是 %q", run)
	}
	if !slices.ContainsFunc(build, func(step workflowStep) bool { return strings.HasPrefix(step.Run, "go test ") }) {
		t.Error("建置沒有執行測試")
	}

	production := flow.Jobs["deploy-production"]
	if needs := fmt.Sprint(production.Needs); needs != "[build deploy-test]" {
		t.Errorf("正式環境等待的是 %s", needs)
	}
	if production.If != "github.ref == 'refs/heads/main' || github.ref == 'refs/heads/features/kmp-3.0.0'" {
		t.Errorf("正式環境的條件是 %q", production.If)
	}
}

// 工作分支的部署不可以取消另一個分支合併後排隊的部署，否則正式環境不會出現核准
//
// spectra-scenario: backend-deployment / Two branches deploy at the same time
func TestQueuedDeploymentsAreNotCancelled(t *testing.T) {
	flow := readDeployWorkflow(t)
	if flow.Concurrency != nil {
		t.Errorf("整個 workflow 不可以共用一組排隊：%v", flow.Concurrency)
	}
	for id, queue := range map[string]any{"deploy-test": "max", "deploy-production": nil} {
		concurrency := flow.Jobs[id].Concurrency
		if concurrency["group"] != "backend-"+id || concurrency["cancel-in-progress"] != false || concurrency["queue"] != queue {
			t.Errorf("%s 的排隊方式是 %v", id, concurrency)
		}
	}
}

// 腳本讀到空的設定時，要等到更新 stack 或呼叫後端才會失敗
func TestStepsReceiveTheSettingsTheyRead(t *testing.T) {
	script, err := os.ReadFile("deploy-stack.sh")
	if err != nil {
		t.Fatal(err)
	}
	settings := regexp.MustCompile(`\benv\.([A-Z_]+)`).FindAllStringSubmatch(string(script), -1)
	if len(settings) == 0 {
		t.Fatal("找不到腳本讀取的設定")
	}
	flow := readDeployWorkflow(t)
	for _, id := range []string{"deploy-test", "deploy-production"} {
		job := flow.Jobs[id]
		for _, step := range job.Steps {
			switch {
			case strings.Contains(step.Run, "deploy-stack.sh"):
				for _, setting := range settings {
					if step.Env[setting[1]] == "" && !slices.Contains([]string{"ENVIRONMENT", "API_RESERVED_CONCURRENCY"}, setting[1]) {
						t.Errorf("%s 更新 stack 時沒有 %s", id, setting[1])
					}
				}
			case strings.Contains(step.Run, "smoke\" -authenticated"):
				if got := step.Env["CREDENTIAL_CHECK"]; got != "${{ steps.credential.outputs.result }}" {
					t.Errorf("%s 的冒煙測試收到的檢查結果是 %q", id, got)
				}
			}
			for name, value := range step.Env {
				// 識別碼以 secret 傳入，GitHub 才會在公開的 log 遮蔽它
				if strings.HasPrefix(name, "ANTHROPIC_") && value != "${{ secrets."+name+" }}" {
					t.Errorf("%s 的 %s 來自 %q", id, name, value)
				}
				if name == "ANTHROPIC_API_KEY" {
					t.Errorf("%s 的 %q 仍使用 AI 供應商的 Key", id, step.Name)
				}
			}
		}
	}
}

// 名稱不同時，重新執行成功過的部署也不會被當成回復
func TestRollbackLooksForTheProductionJob(t *testing.T) {
	job := readDeployWorkflow(t).Jobs["deploy-production"]
	for _, step := range job.Steps {
		if name, exists := step.Env["JOB_NAME"]; exists {
			if name != job.Name {
				t.Errorf("查詢的是 %q，job 的名稱是 %q", name, job.Name)
			}
			return
		}
	}
	t.Error("沒有步驟檢查目前的提交")
}

// spectra-scenario: backend-deployment / Another project uses many concurrent executions / initial settings
func TestInitialSettings(t *testing.T) {
	template := templatetest.Load(t)
	limits := map[string][2]int{
		"GET /v1/exchange-rates/{base}": {5, 20}, "GET /v1/currencies": {2, 10}, "GET /v1/ai-models": {2, 10}, "POST /v1/ai-credentials": {1, 5},
	}
	require := func(name string, setting any, want [2]int) {
		t.Helper()
		if values := setting.(map[string]any); values["ThrottlingRateLimit"] != want[0] || values["ThrottlingBurstLimit"] != want[1] {
			t.Errorf("%s 的限制是 %v，應為 %v", name, values, want)
		}
	}
	for route, want := range limits {
		require(route, template.Property(t, "DefaultStage", "RouteSettings", route), want)
	}
	require("預設值", template.Property(t, "DefaultStage", "DefaultRouteSettings"), limits["POST /v1/ai-credentials"])

	flow := readDeployWorkflow(t)
	for environment, want := range map[string][3]string{"test": {"", "rate(12 hours)", "43200"}, "production": {"20", "rate(1 hour)", "3600"}} {
		job := flow.Jobs["deploy-"+environment]
		if job.Env["ENVIRONMENT"] != environment || job.Environment != "backend-"+environment {
			t.Errorf("deploy-%s 部署的是 %q，使用 %q 的 secret", environment, job.Env["ENVIRONMENT"], job.Environment)
		}
		reserved, exists := job.Env["API_RESERVED_CONCURRENCY"]
		settings := template.Mappings["Settings"][environment]
		// 警報以秒數計算排程的週期，只改其中一個時不會報錯
		schedule, period := fmt.Sprint(settings["RefreshSchedule"]), fmt.Sprint(settings["RefreshPeriodSeconds"])
		if !exists || reserved != want[0] || schedule != want[1] || period != want[2] {
			t.Errorf("%s 保留 %q 個並行數，排程是 %s，警報的週期是 %s 秒", environment, reserved, schedule, period)
		}
	}
}

// 條件太寬時，只改後端也要等 App 的測試；太窄時，改壞 App 也沒有測試失敗
//
// spectra-scenario: ci-guardrails / A pull request changes only documents
// spectra-scenario: ci-guardrails / A pull request changes only the deployment of the backend
// spectra-scenario: ci-guardrails / A pull request changes shared code
// spectra-scenario: ci-guardrails / A pull request changes only iOS code
// spectra-scenario: ci-guardrails / A change to the iOS string catalog only
// spectra-scenario: ci-guardrails / A change to the iOS app only
// spectra-scenario: ci-guardrails / A change to documents only
func TestChangedFilesDecideWhichTestsRun(t *testing.T) {
	jobs := readWorkflow(t, "ci.yml").Jobs
	for id, output := range map[string]string{
		"ios-unit-tests": "ios", "shared-tests": "shared", "shared-ios-tests": "shared", "backend-tests": "backend",
		"android": "android", "kotlin-format": "kotlin",
	} {
		if condition := "needs.changes.outputs." + output + " == 'true'"; jobs[id].If != condition {
			t.Errorf("%s 的條件是 %q，應為 %q", id, jobs[id].If, condition)
		}
		// 沒有對應的輸出時條件永遠不成立，job 會一直略過
		if value := "${{ steps.compare.outputs." + output + " }}"; jobs["changes"].Outputs[output] != value {
			t.Errorf("changes 的輸出 %s 是 %q，應為 %q", output, jobs["changes"].Outputs[output], value)
		}
	}
	steps := jobs["changes"].Steps
	index := slices.IndexFunc(steps, func(step workflowStep) bool { return step.Name == "Compare with base commit" })
	if index < 0 {
		t.Fatal("ci.yml 沒有判斷改動的步驟")
	}

	const deployment = ".github/workflows/backend-deploy.yml"
	cases := []struct {
		name     string
		files    []string
		expected string
	}{
		{"只改部署流程", []string{deployment}, "backend"},
		{"部署流程與後端", []string{deployment, "apps/backend/cmd/api/main.go"}, "backend"},
		{"部署流程與 iOS", []string{deployment, "apps/ios/BuyLedger/App.swift"}, "ios backend"},
		{"檢查流程", []string{".github/workflows/ci.yml"}, "shared ios android backend kotlin"},
		{"日後新增的流程", []string{".github/workflows/example.yml"}, "shared ios android backend kotlin"},
		{"共用的建置步驟", []string{".github/actions/setup-shared-build/action.yml"}, "shared ios android backend kotlin"},
		{"iOS", []string{"apps/ios/BuyLedger/App.swift"}, "ios"},
		{"iOS 的文字", []string{"apps/ios/BuyLedger/Resources/Localizable.xcstrings"}, "ios android"},
		{"Android", []string{"apps/android/app/src/main/kotlin/Example.kt"}, "android kotlin"},
		{"Android 的建置設定", []string{"apps/android/app/build.gradle.kts"}, "android kotlin"},
		{"共用模組", []string{"shared/core/Example.kt"}, "shared ios android kotlin"},
		{"共用模組的資料表", []string{"shared/data/Example.sq"}, "shared ios android"},
		{"排版規則", []string{".editorconfig"}, "kotlin"},
		{"ktlint 的版本", []string{"shared/gradle/libs.versions.toml"}, "shared ios android kotlin"},
		{"契約樣本", []string{"shared/backend-contract/example.json"}, "shared ios android backend"},
		{"後端", []string{"apps/backend/cmd/api/main.go"}, "backend"},
		{"只有文件", []string{"apps/ios/README.md", "apps/android/README.md", "shared/README.md", "apps/backend/README.md"}, ""},
		{"沒有測試涵蓋的檔案", []string{"openspec/changes/archive/example/.openspec.yaml"}, ""},
		{"找不到基準提交", nil, "shared ios android backend kotlin"},
	}
	for _, test := range cases {
		t.Run(test.name, func(t *testing.T) {
			t.Parallel()
			repository := t.TempDir()
			git(t, repository, "init", "-q", "-b", "main")
			git(t, repository, "commit", "-q", "--allow-empty", "-m", "base")
			base := strings.Repeat("0", 40)
			if test.files != nil {
				base = git(t, repository, "rev-parse", "HEAD")
			}
			for _, name := range test.files {
				file := filepath.Join(repository, name)
				if err := os.MkdirAll(filepath.Dir(file), 0o700); err != nil {
					t.Fatal(err)
				}
				if err := os.WriteFile(file, []byte("example"), 0o600); err != nil {
					t.Fatal(err)
				}
			}
			git(t, repository, "add", "--all")
			git(t, repository, "commit", "-q", "--allow-empty", "-m", "change")

			output := filepath.Join(t.TempDir(), "output")
			command := exec.Command("bash", "-e", "-c", steps[index].Run)
			command.Dir = repository
			command.Env = append(environmentWithoutGit(), "BASE_SHA="+base, "GITHUB_OUTPUT="+output)
			if log, err := command.CombinedOutput(); err != nil {
				t.Fatalf("%v：%s", err, log)
			}
			written, err := os.ReadFile(output)
			if err != nil {
				t.Fatal(err)
			}
			var expected strings.Builder
			for _, name := range []string{"shared", "ios", "android", "backend", "kotlin"} {
				fmt.Fprintf(&expected, "%s=%t\n", name, slices.Contains(strings.Fields(test.expected), name))
			}
			if string(written) != expected.String() {
				t.Errorf("得到 %q，應為 %q", written, expected.String())
			}
		})
	}
}

// Android job 必須執行的 Gradle 任務；其他任務一定會帶到的不列，例如建置 release 時的 checkReleaseModules
var androidChecks = []string{
	"checkBuildVersions",
	":app:testDebugUnitTest", ":app:compileDebugAndroidTestKotlin", ":app:lintDebug",
	":app:assembleDebug", ":app:assembleRelease", ":app:checkPlayBundle",
	":optimized-test:compileOptimizedKotlin", ":app:validateDebugScreenshotTest",
}

// 沒有任何步驟一定會執行的任務；有條件、失敗時仍繼續或以 || 接住失敗的步驟不算
func missingAndroidChecks(steps []workflowStep) []string {
	var executed []string
	for _, step := range steps {
		command := strings.Fields(step.Run)
		unconditional := step.If == "" && step.ContinueOnError == nil && !strings.Contains(step.Run, "||")
		if len(command) > 0 && command[0] == "./gradlew" && unconditional {
			executed = append(executed, command[1:]...)
		}
	}
	return slices.DeleteFunc(slices.Clone(androidChecks), func(task string) bool {
		return slices.Contains(executed, task)
	})
}

// 指令少了一項任務時其他任務仍會成功，改壞的地方要到發版時才發現
//
// spectra-scenario: ci-guardrails / A change to the shared modules only
func TestAndroidJobRunsEveryCheck(t *testing.T) {
	flow := readWorkflow(t, "ci.yml")
	if _, exists := flow.On["pull_request"]; !exists {
		t.Error("拉取請求不會執行 ci.yml")
	}
	job := flow.Jobs["android"]
	if job.ContinueOnError != nil {
		t.Error("android 失敗時仍會繼續")
	}
	if missing := missingAndroidChecks(job.Steps); len(missing) > 0 {
		t.Errorf("android 沒有執行 %v", missing)
	}
}

// 上一個測試的判斷要抓得到沒有執行的任務，沒有步驟時也要列出全部
func TestMissingAndroidChecksReportsEveryGap(t *testing.T) {
	command := "./gradlew " + strings.Join(androidChecks, " ")
	if missing := missingAndroidChecks([]workflowStep{{Run: command}}); len(missing) != 0 {
		t.Errorf("完整的指令仍缺 %v", missing)
	}
	without := strings.Replace(command, " :app:lintDebug", "", 1)
	if missing := missingAndroidChecks([]workflowStep{{Run: without}}); !slices.Equal(missing, []string{":app:lintDebug"}) {
		t.Errorf("少了 lint 的指令缺 %v", missing)
	}
	for _, steps := range [][]workflowStep{
		nil,
		{{Run: "echo " + command}},
		{{Run: command, If: "failure()"}},
		{{Run: command, ContinueOnError: true}},
		{{Run: command + " || true"}},
	} {
		if missing := missingAndroidChecks(steps); !slices.Equal(missing, androidChecks) {
			t.Errorf("%v 判定缺少 %v，應該全部缺少", steps, missing)
		}
	}
}
