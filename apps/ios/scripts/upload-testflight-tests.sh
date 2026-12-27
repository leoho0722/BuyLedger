#!/bin/bash
#
# 測試 upload-testflight.sh 對設定與產物的檢查
#
# 在暫存目錄建立假的 repo，以假的 xcodebuild 代替建置與上傳，不讀取本機設定，也不會連線
# 用法：apps/ios/scripts/upload-testflight-tests.sh，全部通過時結束碼為 0

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK_DIR="$(mktemp -d)"
readonly SCRIPT_DIR WORK_DIR
trap 'rm -rf "$WORK_DIR"' EXIT

readonly REPO="$WORK_DIR/repo"
readonly RESOURCES="$REPO/apps/ios/BuyLedger/Resources"
readonly CONFIG="$RESOURCES/Config.xcconfig"
readonly HOST="production.example.com"
# 任何輸出都不可以出現的假 Key
readonly FAKE_KEY="sk-ant-fake-value-for-tests"

failures=0
output=""
status=0

# 建立只有打包腳本與設定檔的 repo，遠端是它自己
create_repo() {
    mkdir -p "$REPO/apps/ios/scripts" "$RESOURCES" "$WORK_DIR/bin"
    cp "$SCRIPT_DIR/upload-testflight.sh" "$REPO/apps/ios/scripts/"
    printf '%s\n' "Config.xcconfig" "GoogleService-Info.plist" "build/" >"$REPO/.gitignore"
    touch "$RESOURCES/GoogleService-Info.plist"
    git init --quiet --initial-branch features/kmp-3.0.0 "$REPO"
    git -C "$REPO" add .
    git -C "$REPO" -c user.name=test -c user.email=test@example.invalid -c commit.gpgsign=false \
        commit --quiet --message "test"
    git -C "$REPO" remote add origin "$REPO"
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

# 準備一個全部檢查都會通過的案例，之後由各案例改壞其中一項
prepare_case() {
    CASE_DIR="$WORK_DIR/case"
    export CASE_DIR
    rm -rf "$CASE_DIR" "${WORK_DIR:?}/home"
    mkdir -p "$CASE_DIR/BuyLedger.app/Frameworks"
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
}

# 執行打包腳本，把輸出與結束碼存進 output 與 status
run_script() {
    status=0
    output="$(
        HOME="$WORK_DIR/home" PATH="$WORK_DIR/bin:$PATH" \
            ASC_KEY_PATH="" ASC_KEY_ID="" ASC_ISSUER_ID="" \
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
    actions="$(tr '\n' ' ' <"$CASE_DIR/actions" 2>/dev/null || true)"
    [[ "$status" == "$expected_status" ]] || report_failure "$name" "結束碼是 ${status}"
    [[ "${actions% }" == "$expected_actions" ]] || report_failure "$name" "執行了「${actions% }」"
    [[ "$output" == *"$expected_text"* ]] || report_failure "$name" "輸出沒有「${expected_text}」"
    [[ "$output" != *"$FAKE_KEY"* ]] || report_failure "$name" "輸出含有假 Key"
    [[ "$output" != *"$HOST"* ]] || report_failure "$name" "輸出含有主機名稱"
    [[ "$failures" != "$before" ]] || printf '✔ %s\n' "$name"
}

create_repo
create_xcodebuild

# 全部通過

prepare_case
run_script --export-only
expect "設定與產物都正確時匯出" 0 "Release Debug archive export" "已匯出"

prepare_case
run_script --check-config
expect "只檢查設定時不打包" 0 "Release Debug" "本機設定可以打包"

prepare_case
git -C "$REPO" checkout --quiet -b other
run_script --check-config
expect "只檢查設定時不限分支" 0 "Release Debug" "本機設定可以打包"
git -C "$REPO" checkout --quiet features/kmp-3.0.0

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

if ((failures > 0)); then
    echo "❌ $failures 項不符預期"
    exit 1
fi
echo "✅ 全部通過"
