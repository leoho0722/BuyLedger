#!/bin/bash
#
# 測試 upload-testflight.sh 對分支、設定、產物與 build 號的檢查，以及寫入測試內容的流程
#
# 在暫存目錄建立假的 repo，以假的 xcodebuild 代替建置與上傳，以假的 xcrun 與 curl 代替 App Store Connect，不讀取本機設定，也不會連線
# 用法：apps/ios/scripts/upload-testflight-tests.sh，全部通過時結束碼為 0

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK_DIR="$(mktemp -d)"
readonly SCRIPT_DIR WORK_DIR
trap 'rm -rf "$WORK_DIR"' EXIT

readonly REPO="$WORK_DIR/repo"
readonly REMOTE="$WORK_DIR/remote.git"
readonly PROJECT_FILE="apps/ios/BuyLedger.xcodeproj/project.xcproj"
readonly SHARED_FILE="shared/Shared.kt"
readonly RESOURCES="$REPO/apps/ios/BuyLedger/Resources"
readonly CONFIG="$RESOURCES/Config.xcconfig"
readonly HOST="production.example.com"
# 任何輸出都不可以出現的假 Key
readonly FAKE_KEY="sk-ant-fake-value-for-tests"
# 假的 altool 產生的 JWT，同樣不可以出現在輸出
readonly FAKE_JWT="eyJhbGciOiJ0ZXN0In0.eyJpc3MiOiJ0ZXN0In0.c2lnbmF0dXJl"
export FAKE_JWT
readonly NOTES_FILE="$WORK_DIR/notes.txt"
readonly KEY_FILE="$WORK_DIR/AuthKey_TEST.p8"
readonly NOTES_TEXT='第一行 "引號"
第二行'

failures=0
output=""
status=0

# 在假的 repo 執行 git，不使用本機的使用者設定與簽章
repo_git() {
    git -C "$REPO" -c user.name=test -c user.email=test@example.invalid -c commit.gpgsign=false \
        -c tag.gpgsign=false "$@"
}

# 建立只有打包腳本、專案檔與設定檔的 repo，遠端是另一個目錄
create_repo() {
    mkdir -p "$REPO/apps/ios/scripts" "$REPO/apps/ios/BuyLedger.xcodeproj" "$REPO/shared" \
        "$RESOURCES" "$WORK_DIR/bin"
    cp "$SCRIPT_DIR/upload-testflight.sh" "$REPO/apps/ios/scripts/"
    printf '%s\n' "Config.xcconfig" "GoogleService-Info.plist" "build/" >"$REPO/.gitignore"
    touch "$RESOURCES/GoogleService-Info.plist"
    printf '%s\n' '"CURRENT_PROJECT_VERSION": "430"' '"SDKROOT": "iphoneos"' >"$REPO/$PROJECT_FILE"
    echo "original" >"$REPO/$SHARED_FILE"
    git init --quiet --initial-branch features/kmp-3.0.0 "$REPO"
    repo_git add .
    repo_git commit --quiet --message "test"
    repo_git tag initial
    git clone --quiet --bare "$REPO" "$REMOTE"
    repo_git remote add origin "$REMOTE"
}

# 切到指定的分支，內容和最初的提交相同，沒有未提交的變更
use_branch() {
    repo_git checkout --quiet --force -B "$1" initial
}

# 提交目前的變更，不推送到遠端
commit_changes() {
    repo_git commit --quiet --all --message "change"
}

# 建立假的 xcodebuild：設定、App 與 log 的內容都由案例的檔案決定，並記錄執行過的動作
create_xcodebuild() {
    cat >"$WORK_DIR/bin/xcodebuild" <<'STUB'
#!/bin/bash
set -euo pipefail
archive_path=""
action=""
configuration=""
while (($#)); do
    case "$1" in
        -authenticationKey*) exit 65 ;;
        -showBuildSettings) action="settings" ;;
        archive) action="archive" ;;
        -exportArchive) action="export" ;;
        -archivePath)
            archive_path="$2"
            shift
            ;;
        -configuration)
            configuration="$2"
            shift
            ;;
    esac
    shift
done
[[ "$action" != "settings" ]] || action="$configuration"
echo "$action" >>"$CASE_DIR/actions"
case "$action" in
    Release) cat "$CASE_DIR/settings" ;;
    Debug) cat "$CASE_DIR/debug-settings" ;;
    archive)
        mkdir -p "$archive_path/Products/Applications"
        cp -R "$CASE_DIR/BuyLedger.app" "$archive_path/Products/Applications/"
        [[ ! -e "$CASE_DIR/unreadable" ]] \
            || chmod 000 "$archive_path/Products/Applications/BuyLedger.app/BuyLedger"
        cat "$CASE_DIR/archive.log"
        ;;
esac
STUB
    chmod +x "$WORK_DIR/bin/xcodebuild"
}

# 建立假的 App Store Connect：xcrun 產生 JWT，curl 依案例的檔案回應並記錄請求，sleep 不等待
#
# 回應檔的最後一行是 HTTP 狀態碼；檔名加上 .<次數> 的只用於那一次請求
create_app_store_connect() {
    cat >"$WORK_DIR/bin/xcrun" <<'STUB'
#!/bin/bash
[[ "$1 $2" == "altool --generate-jwt" ]] || exit 64
printf 'Running altool...\n\n%s\n' "$FAKE_JWT" >&2
[[ ! -e "$CASE_DIR/jwt-failure" ]] || exit 1
STUB
    cat >"$WORK_DIR/bin/curl" <<'STUB'
#!/bin/bash
set -euo pipefail
[[ "$*" != *"$FAKE_JWT"* ]] || exit 65
[[ "$(cat)" == "header = \"Authorization: Bearer $FAKE_JWT\"" ]] || exit 66
method=""
url=""
while (($#)); do
    case "$1" in
        --request)
            method="$2"
            shift
            ;;
        --data-binary)
            printf '%s' "$2" >"$CASE_DIR/body"
            shift
            ;;
        https://api.appstoreconnect.apple.com/v1/*) url="${1#*/v1/}" ;;
    esac
    shift
done
echo "$method ${url%%\?*}" >>"$CASE_DIR/requests"
case "$method $url" in
    "GET apps?"*) name="apps" ;;
    "GET builds?"*)
        echo "$url" >"$CASE_DIR/builds-query"
        name="builds.$(grep -c '^GET builds$' "$CASE_DIR/requests")"
        [[ -e "$CASE_DIR/$name" ]] || name="builds"
        ;;
    "GET builds/"*)
        name="localizations.$(grep -c '^GET builds/' "$CASE_DIR/requests")"
        [[ -e "$CASE_DIR/$name" ]] || name="localizations"
        ;;
    *)
        name="saved.$(grep -cE '^(POST|PATCH) ' "$CASE_DIR/requests")"
        [[ -e "$CASE_DIR/$name" ]] || name="saved"
        ;;
esac
[[ -s "$CASE_DIR/$name" ]] || exit 7
printf '%s' "$(cat "$CASE_DIR/$name")"
STUB
    printf '%s\n' '#!/bin/bash' 'echo "$1" >>"$CASE_DIR/sleeps"' >"$WORK_DIR/bin/sleep"
    chmod +x "$WORK_DIR/bin/xcrun" "$WORK_DIR/bin/curl" "$WORK_DIR/bin/sleep"
    printf '%s\n' "$NOTES_TEXT" >"$NOTES_FILE"
    touch "$KEY_FILE"
}

# 準備一個全部檢查都會通過的案例，之後由各案例改壞其中一項
prepare_case() {
    CASE_DIR="$WORK_DIR/case"
    export CASE_DIR
    rm -rf "$CASE_DIR" "${WORK_DIR:?}/home"
    mkdir -p "$CASE_DIR/BuyLedger.app/Frameworks"
    : >"$CASE_DIR/actions"
    printf '%s\n' \
        "// ANTHROPIC_API_KEY = $FAKE_KEY" \
        "BACKEND_HOST[config=Release] = $HOST" >"$CONFIG"
    printf '%s\n' \
        "Build settings for action build and target BuyLedger:" \
        "    BACKEND_HOST = $HOST" \
        "    CURRENT_PROJECT_VERSION = 428" \
        "    MARKETING_VERSION = 3.0.0" >"$CASE_DIR/settings"
    echo "    BACKEND_HOST = test.example.com" >"$CASE_DIR/debug-settings"
    plutil -create binary1 "$CASE_DIR/BuyLedger.app/Info.plist"
    plutil -insert BACKEND_HOST -string "$HOST" "$CASE_DIR/BuyLedger.app/Info.plist"
    printf 'binary\0content' >"$CASE_DIR/BuyLedger.app/BuyLedger"
    echo "    export BACKEND_HOST=$HOST" >"$CASE_DIR/archive.log"
    : >"$CASE_DIR/requests"
    : >"$CASE_DIR/sleeps"
    printf '%s\n' '{"data":[{"id":"APP","attributes":{"bundleId":"com.leoho.BuyLedger"}}]}' 200 \
        >"$CASE_DIR/apps"
    printf '%s\n' '{"data":[{"id":"BUILD","attributes":{"processingState":"PROCESSING"}}]}' 200 \
        >"$CASE_DIR/builds"
    printf '%s\n' '{"data":[{"id":"ENGLISH","attributes":{"locale":"en-US"}}]}' 200 \
        >"$CASE_DIR/localizations"
    printf '%s\n' '{"data":{"id":"NOTES","attributes":{"whatsNew":"saved"}}}' 201 >"$CASE_DIR/saved"
}

# 執行打包腳本，把輸出與結束碼存進 output 與 status
run_script() {
    status=0
    output="$(
        HOME="$WORK_DIR/home" PATH="$WORK_DIR/bin:$PATH" \
            ASC_KEY_PATH="${TEST_KEY_PATH-$KEY_FILE}" ASC_KEY_ID="TEST" ASC_ISSUER_ID="issuer" \
            "$REPO/apps/ios/scripts/upload-testflight.sh" "$@" 2>&1
    )" || status=$?
}

# 記錄一項不符預期的結果
report_failure() {
    failures=$((failures + 1))
    printf '✘ %s：%s\n' "$1" "$2"
    printf '%s\n' "$output" | sed 's/^/    /'
}

# 確認腳本執行過的 xcodebuild 動作、結束碼與輸出，輸出不可以有假 Key 與主機名稱
expect() {
    local name="$1" expected_status="$2" expected_actions="$3" expected_text="$4" actions
    local before="$failures"
    actions="$(tr '\n' ' ' <"$CASE_DIR/actions")"
    [[ "$status" == "$expected_status" ]] || report_failure "$name" "結束碼是 ${status}"
    [[ "${actions% }" == "$expected_actions" ]] || report_failure "$name" "執行了「${actions% }」"
    [[ "$output" == *"$expected_text"* ]] || report_failure "$name" "輸出沒有「${expected_text}」"
    [[ "$output" != *"$FAKE_KEY"* ]] || report_failure "$name" "輸出含有假 Key"
    [[ "$output" != *"$FAKE_JWT"* ]] || report_failure "$name" "輸出含有 JWT"
    [[ "$output" != *"$HOST"* ]] || report_failure "$name" "輸出含有主機名稱"
    [[ "$failures" != "$before" ]] || printf '✔ %s\n' "$name"
}

# 確認送給 App Store Connect 的請求，以頓號隔開
expect_requests() {
    local requests
    requests="$(paste -s -d '|' "$CASE_DIR/requests")"
    [[ "${requests//|/、}" == "$2" ]] || report_failure "$1" "送出的請求是「${requests//|/、}」"
}

# 確認寫入測試內容的請求內容
expect_body() {
    jq -e --arg notes "$NOTES_TEXT" "$2" "$CASE_DIR/body" >/dev/null \
        || report_failure "$1" "寫入的內容不符：$(cat "$CASE_DIR/body")"
}

create_repo
create_xcodebuild
create_app_store_connect

# 全部通過

prepare_case
run_script --export-only
expect "設定與產物都正確時匯出" 0 "Release Debug archive export" "已匯出"

prepare_case
run_script --check-config
expect "只檢查設定時不打包" 0 "Release Debug" "本機設定可以打包"

prepare_case
use_branch other
run_script --check-config
expect "只檢查設定時不限分支" 0 "Release Debug" "本機設定可以打包"
use_branch features/kmp-3.0.0

# 1. 打包前的設定

# spectra-scenario: api-key-handling / The local configuration still contains an old key
for name in EXCHANGE_RATE_API_KEY ANTHROPIC_API_KEY; do
    for definition in "$name = $FAKE_KEY" "  $name=$FAKE_KEY" "${name}[config=Debug] = $FAKE_KEY" "$name ="; do
        prepare_case
        echo "$definition" >>"$CONFIG"
        run_script --export-only
        expect "設定檔有「${definition/$FAKE_KEY/<值>}」時不打包" 1 "Release Debug" "$name"
    done

    prepare_case
    echo "    $name = $FAKE_KEY" >>"$CASE_DIR/settings"
    run_script --export-only
    expect "建置設定有 $name 時不打包" 1 "Release Debug" "$name"
done

for definition in "ANTHROPIC_API_KEY_OLD = $FAKE_KEY" "CLAUDE_KEY[config=Debug] = $FAKE_KEY"; do
    prepare_case
    echo "$definition" >>"$CONFIG"
    run_script --export-only
    expect "設定檔有「${definition/$FAKE_KEY/<值>}」時不打包" 1 "Release Debug" "請移除：${definition%%[^A-Z_]*}；"
done

for line in '#include "Keys.xcconfig"' '#include? "Keys.xcconfig"' "$FAKE_KEY"; do
    prepare_case
    echo "$line" >>"$CONFIG"
    run_script --export-only
    expect "設定檔有「${line/$FAKE_KEY/<值>}」時不打包" 1 "Release Debug" "請移除：不是設定的內容；"
done

# spectra-scenario: backend-client-access / Packaging without a production host
for setting in "" "    BACKEND_HOST = " \
    "    BACKEND_HOST = production-backend.invalid" "    BACKEND_HOST = https:"; do
    prepare_case
    sed -i '' '/BACKEND_HOST/d' "$CASE_DIR/settings"
    echo "$setting" >>"$CASE_DIR/settings"
    run_script --export-only
    expect "主機名稱是「${setting#*= }」時不打包" 1 "Release Debug" "BACKEND_HOST"
done

prepare_case
cp "$CASE_DIR/settings" "$CASE_DIR/debug-settings"
run_script --export-only
expect "Release 與 Debug 的主機名稱相同時不打包" 1 "Release Debug" "BACKEND_HOST 和 Debug 相同"

prepare_case
: >"$CASE_DIR/debug-settings"
run_script --check-config
expect "Debug 沒有主機名稱時仍可打包" 0 "Release Debug" "本機設定可以打包"

# 2. 打包後的 Info.plist

# spectra-scenario: api-key-handling / Inspecting a release archive
for name in EXCHANGE_RATE_API_KEY ANTHROPIC_API_KEY; do
    prepare_case
    plutil -insert "$name" -string "" "$CASE_DIR/BuyLedger.app/Info.plist"
    run_script --export-only
    expect "Info.plist 有 $name 時不匯出" 1 "Release Debug archive" "$name"
done

prepare_case
plutil -replace BACKEND_HOST -string "test.example.com" "$CASE_DIR/BuyLedger.app/Info.plist"
run_script --export-only
expect "Info.plist 的主機名稱和設定不同時不匯出" 1 "Release Debug archive" "BACKEND_HOST"

prepare_case
plutil -remove BACKEND_HOST "$CASE_DIR/BuyLedger.app/Info.plist"
run_script --export-only
expect "Info.plist 沒有主機名稱時不匯出" 1 "Release Debug archive" "BACKEND_HOST"

prepare_case
rm "$CASE_DIR/BuyLedger.app/Info.plist"
run_script --export-only
expect "讀不到 Info.plist 時不匯出" 1 "Release Debug archive" "讀不到 App 的 Info.plist"

# 3. 打包後的檔案內容

# spectra-scenario: api-key-handling / Inspecting a release archive
for file in BuyLedger Frameworks/Library "settings with space.json"; do
    prepare_case
    printf 'binary\0%s\0content' "$FAKE_KEY" >"$CASE_DIR/BuyLedger.app/$file"
    run_script --export-only
    expect "App 內的 $file 有 Anthropic 憑證時不匯出" 1 "Release Debug archive" "憑證：${file}；"
done

prepare_case
touch "$CASE_DIR/unreadable"
run_script --export-only
expect "App 內的檔案無法檢查時不匯出" 1 "Release Debug archive" "無法檢查 App 內的檔案"

# 4. 打包的 log

# spectra-scenario: api-key-handling / Inspecting a release archive
for name in EXCHANGE_RATE_API_KEY ANTHROPIC_API_KEY; do
    prepare_case
    echo "    export $name=$FAKE_KEY" >>"$CASE_DIR/archive.log"
    run_script --export-only
    expect "打包的 log 有 $name 時不匯出" 1 "Release Debug archive" "$name"
done

prepare_case
echo "    export CLAUDE_KEY=$FAKE_KEY" >>"$CASE_DIR/archive.log"
run_script --export-only
expect "打包的 log 有 Anthropic 憑證時不匯出" 1 "Release Debug archive" "打包的 log 還有 sk-ant-"

# 5. 分支與未提交的變更

prepare_case
use_branch release/ios-3.0
repo_git push --quiet origin release/ios-3.0
run_script --export-only
expect "在 release/ios-3.0 可以打包" 0 "Release Debug archive export" "已匯出"

# spectra-scenario: kmp-migration-governance / Uploading from a phase branch
# spectra-scenario: kmp-migration-governance / Uploading from main after the merge
for branch in kmp/phase-2-shadow main release/ios-3.0.1; do
    prepare_case
    use_branch "$branch"
    repo_git push --quiet origin "$branch"
    run_script --export-only
    expect "在 $branch 不打包" 1 "" "只能在這些分支打包：features/kmp-3.0.0、release/ios-3.0，目前在 $branch"
done

prepare_case
repo_git checkout --quiet --force --detach initial
run_script --export-only
expect "沒有在分支上時不打包" 1 "" "目前在 未指向分支的提交"

# spectra-scenario: kmp-migration-governance / Uncommitted shared code
prepare_case
use_branch features/kmp-3.0.0
echo "changed" >"$REPO/$SHARED_FILE"
run_script --export-only
expect "shared/ 有未提交的變更時不打包" 1 "" "$SHARED_FILE"

# spectra-scenario: kmp-migration-governance / Local commits that have not been merged through a pull request
for branch in features/kmp-3.0.0 release/ios-3.0; do
    prepare_case
    use_branch "$branch"
    echo "changed" >"$REPO/$SHARED_FILE"
    commit_changes
    run_script --export-only
    expect "本機的 $branch 有遠端沒有的提交時不打包" 1 "" "本機的 $branch 和遠端不同"
done

# 6. 續期與 build 號

# 切到續期用的分支，專案檔的 build 號改成 441，但不提交
prepare_renewal() {
    prepare_case
    sed -i '' -e 's/= 428$/= 441/' -e 's/= 3\.0\.0$/= 2.7.0/' "$CASE_DIR/settings"
    use_branch renew-2.7.0
    sed -i '' 's/"430"/"441"/' "$REPO/$PROJECT_FILE"
}

repo_git tag ios-v2.7.0-b430 initial
repo_git push --quiet origin ios-v2.7.0-b430

# spectra-scenario: kmp-migration-governance / Renewing a rollback target
prepare_renewal
commit_changes
run_script --renew=ios-v2.7.0-b430 --test-notes="$NOTES_FILE" --yes
expect "續期只改 build 號時可以上傳" 0 "Release Debug archive export" "ios-v2.7.0-b441"

# spectra-scenario: kmp-migration-governance / Renewing with other changes
prepare_renewal
echo "changed" >"$REPO/$SHARED_FILE"
commit_changes
run_script --renew=ios-v2.7.0-b430 --test-notes="$NOTES_FILE" --yes
expect "續期另外改了一個檔案時不打包" 1 "" "$SHARED_FILE"

prepare_renewal
sed -i '' 's/iphoneos/macosx/' "$REPO/$PROJECT_FILE"
commit_changes
run_script --renew=ios-v2.7.0-b430 --test-notes="$NOTES_FILE" --yes
expect "續期另外改了專案檔的其他設定時不打包" 1 "" "續期只能改 build 號"

# 遠端才有的 tag 也要算進去
# spectra-scenario: kmp-migration-governance / A build number that a renewal already used
prepare_case
use_branch release/ios-3.0
git -C "$REMOTE" -c tag.gpgsign=false tag ios-v2.7.0-b441 initial
sed -i '' 's/= 428$/= 441/' "$CASE_DIR/settings"
run_script --test-notes="$NOTES_FILE" --yes
expect "build 號已經用過時不打包" 1 "Release Debug" "請改為 442"

# 7. 測試內容

readonly UPLOADED="Release Debug archive export"
readonly LOOKUP="GET apps、GET builds"
readonly LOCALIZATIONS="GET builds/BUILD/betaBuildLocalizations"

# 準備一個 build 號沒有用過、可以上傳的案例
prepare_upload() {
    prepare_case
    sed -i '' 's/= 428$/= 442/' "$CASE_DIR/settings"
}

use_branch features/kmp-3.0.0

name="上傳後新增測試內容"
prepare_upload
run_script --test-notes="$NOTES_FILE" --yes
expect "$name" 0 "$UPLOADED" "已寫入 3.0.0 (442) 的測試內容"
expect_requests "$name" "${LOOKUP}、${LOCALIZATIONS}、POST betaBuildLocalizations"
expect_body "$name" '.data | .attributes == {locale: "zh-Hant", whatsNew: $notes}
    and .relationships.build.data.id == "BUILD"'
for filter in "filter%5Bapp%5D=APP&" "filter%5Bversion%5D=442&" \
    "filter%5BpreReleaseVersion.version%5D=3.0.0&" \
    "filter%5BpreReleaseVersion.platform%5D=IOS&"; do
    grep -qF "$filter" "$CASE_DIR/builds-query" || report_failure "$name" "查詢沒有 ${filter}"
done

name="build 已有正體中文的測試內容時取代它"
prepare_upload
printf '%s\n' '{"data":[{"id":"OLD","attributes":{"locale":"zh-Hant"}}]}' 200 >"$CASE_DIR/localizations"
run_script --test-notes="$NOTES_FILE" --yes
expect "$name" 0 "$UPLOADED" "已寫入 3.0.0 (442) 的測試內容"
expect_requests "$name" "${LOOKUP}、${LOCALIZATIONS}、PATCH betaBuildLocalizations/OLD"
expect_body "$name" '.data | .id == "OLD" and .attributes == {whatsNew: $notes}'

name="build 還沒有出現或暫時連不上時繼續等"
prepare_upload
printf '%s\n' '{"data":[]}' 200 >"$CASE_DIR/builds.1"
printf '%s\n' '' 503 >"$CASE_DIR/builds.2"
: >"$CASE_DIR/builds.3"
run_script --test-notes="$NOTES_FILE" --yes
expect "$name" 0 "$UPLOADED" "已寫入 3.0.0 (442) 的測試內容"
[[ "$(grep -c . "$CASE_DIR/sleeps")" == 3 ]] || report_failure "$name" "等待的次數不是 3"

name="build 一直沒有出現時停止等待"
prepare_upload
printf '%s\n' '{"data":[]}' 200 >"$CASE_DIR/builds"
run_script --test-notes="$NOTES_FILE" --yes
expect "$name" 1 "$UPLOADED" "以 --notes-only 重做這一步"
[[ "$output" == *"標 tag：ios-v3.0.0-b442"* ]] || report_failure "$name" "沒有印出 tag 名稱"

name="build 處理失敗時不寫入"
prepare_upload
printf '%s\n' '{"data":[{"id":"BUILD","attributes":{"processingState":"INVALID"}}]}' 200 \
    >"$CASE_DIR/builds"
run_script --test-notes="$NOTES_FILE" --yes
expect "$name" 1 "$UPLOADED" "處理這個 build 失敗 (INVALID)"
[[ "$output" == *"改 build 號再重新上傳"* && "$output" != *"--notes-only"* ]] \
    || report_failure "$name" "接下來的做法不正確"
expect_requests "$name" "$LOOKUP"

name="寫入被拒絕時說明原因"
prepare_upload
printf '%s\n' '{"errors":[{"title":"Forbidden","detail":"role"}]}' 403 >"$CASE_DIR/saved"
run_script --test-notes="$NOTES_FILE" --yes
expect "$name" 1 "$UPLOADED" "Forbidden：role"
expect_requests "$name" "${LOOKUP}、${LOCALIZATIONS}、POST betaBuildLocalizations"

name="寫入時暫時連不上就重新查詢再寫入"
prepare_upload
printf '%s\n' '' 503 >"$CASE_DIR/saved.1"
run_script --test-notes="$NOTES_FILE" --yes
expect "$name" 0 "$UPLOADED" "已寫入 3.0.0 (442) 的測試內容"
expect_requests "$name" "${LOOKUP}、${LOCALIZATIONS}、POST betaBuildLocalizations、${LOCALIZATIONS}、POST betaBuildLocalizations"

name="取代內容時暫時連不上就重試"
prepare_upload
printf '%s\n' '{"data":[{"id":"OLD","attributes":{"locale":"zh-Hant"}}]}' 200 >"$CASE_DIR/localizations"
printf '%s\n' '' 503 >"$CASE_DIR/localizations.1"
printf '%s\n' '' 503 >"$CASE_DIR/saved.1"
run_script --test-notes="$NOTES_FILE" --yes
expect "$name" 0 "$UPLOADED" "已寫入 3.0.0 (442) 的測試內容"
expect_requests "$name" "${LOOKUP}、${LOCALIZATIONS}、${LOCALIZATIONS}、PATCH betaBuildLocalizations/OLD、${LOCALIZATIONS}、PATCH betaBuildLocalizations/OLD"

name="寫入一直連不上時停止"
prepare_upload
printf '%s\n' '' 503 >"$CASE_DIR/saved"
run_script --test-notes="$NOTES_FILE" --yes
expect "$name" 1 "$UPLOADED" "以 --notes-only 重做這一步"
[[ "$(grep -c '^POST ' "$CASE_DIR/requests")" == 5 ]] || report_failure "$name" "寫入的次數不是 5"

name="回應沒有測試內容時算失敗"
prepare_upload
printf '%s\n' '{"data":{"id":"NOTES","attributes":{}}}' 201 >"$CASE_DIR/saved"
run_script --test-notes="$NOTES_FILE" --yes
expect "$name" 1 "$UPLOADED" "回應沒有測試內容"

name="等待時被拒絕就不再等"
prepare_upload
printf '%s\n' '{"errors":[{"title":"Forbidden","detail":"role"}]}' 403 >"$CASE_DIR/builds"
run_script --test-notes="$NOTES_FILE" --yes
expect "$name" 1 "$UPLOADED" "Forbidden：role"
expect_requests "$name" "$LOOKUP"

for answer in n ""; do
    name="上傳前回答「${answer}」時不打包"
    prepare_upload
    run_script --test-notes="$NOTES_FILE" <<<"$answer"
    expect "$name" 1 "Release Debug" "已取消"
    expect_requests "$name" "GET apps"
done

prepare_upload
run_script --test-notes="$NOTES_FILE" </dev/null
expect "沒有辦法詢問時不打包" 1 "Release Debug" "非互動執行請加 --yes"

name="只寫入測試內容時不打包，也不限分支與 build 號"
prepare_case
use_branch other
rm "$RESOURCES/GoogleService-Info.plist"
run_script --notes-only --test-notes="$NOTES_FILE" --yes
expect "$name" 0 "Release" "已寫入 3.0.0 (428) 的測試內容"
touch "$RESOURCES/GoogleService-Info.plist"
use_branch features/kmp-3.0.0

for option in --yes --notes-only; do
    prepare_upload
    run_script "$option"
    expect "只有 ${option}、沒有指定測試內容時不執行" 1 "" "--test-notes"
done

for option in --export-only --check-config "--notes-only --export-only"; do
    prepare_upload
    # shellcheck disable=SC2086
    run_script $option --test-notes="$NOTES_FILE"
    expect "$option 不接受測試內容" 1 "" "使用"
done

prepare_upload
printf ' \n\n' >"$WORK_DIR/empty.txt"
run_script --test-notes="$WORK_DIR/empty.txt" --yes
expect "測試內容是空的時不打包" 1 "" "測試內容是空的"

# 多位元組字元落在緩衝區邊界時也要判斷正確，所以試三種起始位置
for prefix in "" a ab; do
    prepare_case
    printf '%s' "$prefix" >"$WORK_DIR/long.txt"
    printf '測%.0s' {1..700} >>"$WORK_DIR/long.txt"
    run_script --notes-only --test-notes="$WORK_DIR/long.txt" --yes
    expect "開頭有 ${#prefix} 個英文字母的長內容可以寫入" 0 "Release" "已寫入"
done

prepare_upload
printf '測試\xff\n' >"$WORK_DIR/invalid.txt"
run_script --test-notes="$WORK_DIR/invalid.txt" --yes
expect "測試內容不是 UTF-8 時不打包" 1 "" "不是 UTF-8"

prepare_upload
run_script --test-notes="$WORK_DIR/missing.txt" --yes
expect "沒有測試內容的檔案時不打包" 1 "" "讀不到測試內容的檔案"

prepare_upload
TEST_KEY_PATH="" run_script --test-notes="$NOTES_FILE" --yes
expect "沒有設定 API key 時不打包" 1 "" "三個都要設定"

prepare_upload
touch "$CASE_DIR/jwt-failure"
run_script --test-notes="$NOTES_FILE" --yes
expect "API key 產生不了 JWT 時不打包" 1 "Release Debug" "無法以 API key 產生 JWT"

prepare_upload
printf '%s\n' '{"errors":[{"title":"Unauthorized","detail":"key"}]}' 401 >"$CASE_DIR/apps"
run_script --test-notes="$NOTES_FILE" --yes
expect "API key 被拒絕時不打包" 1 "Release Debug" "Unauthorized：key"

if ((failures > 0)); then
    echo "❌ $failures 項不符預期"
    exit 1
fi
echo "✅ 全部通過"
