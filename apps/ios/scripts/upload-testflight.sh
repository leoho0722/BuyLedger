#!/bin/bash
#
# 將 BuyLedger 以 Release 打包並上傳 TestFlight
#
# 版號與 build 號取自 BuyLedger target 的 Release build settings；本腳本不會遞增，執行前先提交版號
# mobilebuildmcp 沒有 archive 與 export 工具，因此本腳本直接呼叫 xcodebuild
# 變數後面緊接全形字元時要寫成 `${name}`：bash 3.2 會把多位元組字元併入變數名而展開成空字串

set -euo pipefail

usage() {
    cat <<'EOF'
用法：apps/ios/scripts/upload-testflight.sh --test-notes=<檔案> [--renew=<tag>] [--yes]
      apps/ios/scripts/upload-testflight.sh --notes-only --test-notes=<檔案> [--yes]
      apps/ios/scripts/upload-testflight.sh --export-only [--renew=<tag>]
      apps/ios/scripts/upload-testflight.sh --check-config
  --test-notes=<檔案> TestFlight 的測試內容 (正體中文的純文字檔)，上傳時一定要指定
  --notes-only   不打包，只把測試內容寫到已經上傳的 build；版號與 build 號取自目前的專案檔
  --export-only  只打包並匯出 .ipa 到本機，不上傳
  --renew=<tag>  重新上傳快過期的回退用 build；不限分支，但 HEAD 與 <tag> 只能差 build 號
  --yes          上傳或寫入測試內容前不再詢問確認
  --check-config 只檢查本機設定能不能打包，不限分支，也不打包
  -h, --help     顯示此說明

只能在 features/kmp-3.0.0 或 release/ios-3.0 打包，其他分支會被拒絕

驗證方式：
  - 打包與上傳：Xcode Settings › Accounts 已登入、可發佈 team 23JEQ2524P 的帳號
  - 寫入測試內容：App Store Connect API 的團隊金鑰，以環境變數 ASC_KEY_PATH (.p8 路徑)、
    ASC_KEY_ID、ASC_ISSUER_ID 指定
EOF
}

fail() {
    echo "❌ $*" >&2
    exit 1
}

# 執行 xcodebuild 並把輸出寫入 log，失敗時印出結尾方便判讀
run_logged() {
    local log="$1"
    shift
    if ! xcodebuild "$@" >"$log" 2>&1; then
        tail -n 40 "$log" >&2
        fail "xcodebuild 失敗，完整 log：${log}"
    fi
}

# 列出會進入 App 產物的路徑中尚未提交的變更，讀不到 git 狀態時中止
uncommitted_build_inputs() {
    git -C "$REPO_ROOT" status --porcelain -- "${BUILD_INPUTS[@]}" \
        || fail "無法讀取 git 狀態"
}

# 印出允許打包的分支，以頓號隔開
release_branch_names() {
    local names
    names="$(printf '、%s' "${RELEASE_BRANCHES[@]}")"
    printf '%s' "${names#、}"
}

# 確認指定的分支在允許打包的清單內，要完全相同
is_release_branch() {
    local allowed
    for allowed in "${RELEASE_BRANCHES[@]}"; do
        [[ "$1" == "$allowed" ]] && return 0
    done
    return 1
}

# 確認目前分支是發版分支，而且和遠端相同：只有經 PR 合併的提交跑過 CI
require_release_branch() {
    local branch head remote
    branch="$(git -C "$REPO_ROOT" branch --show-current)" || fail "無法讀取目前分支"
    is_release_branch "$branch" \
        || fail "只能在這些分支打包：$(release_branch_names)，目前在 ${branch:-未指向分支的提交}"

    git -C "$REPO_ROOT" fetch --quiet origin "$branch" || fail "無法取得遠端的 ${branch}"
    head="$(git -C "$REPO_ROOT" rev-parse HEAD)"
    remote="$(git -C "$REPO_ROOT" rev-parse FETCH_HEAD)"
    [[ "$head" == "$remote" ]] \
        || fail "本機的 ${branch} 和遠端不同，先更新或經 PR 合併後再打包"
}

# 印出指定提交的專案檔，build 號以固定文字取代
project_without_build_number() {
    git -C "$REPO_ROOT" cat-file blob "$1:$PROJECT_FILE" \
        | sed -E 's/("CURRENT_PROJECT_VERSION": ")[0-9]+"/\1-"/'
}

# 確認 HEAD 與指定的 build tag 只差 build 號
require_renewal_of() {
    local tag="$1" files original renewed
    [[ "$tag" =~ ^ios-v[0-9.]+-b[0-9]+$ ]] || fail "--renew 要指定 ios-v<版號>-b<build 號> 格式的 tag"
    git -C "$REPO_ROOT" rev-parse -q --verify "refs/tags/$tag^{commit}" >/dev/null \
        || fail "找不到 tag：${tag}"

    files="$(git -C "$REPO_ROOT" diff --name-only "refs/tags/$tag" HEAD)" || fail "無法比對 ${tag}"
    [[ "$files" == "$PROJECT_FILE" ]] \
        || fail "續期只能改 ${PROJECT_FILE} 的 build 號，與 ${tag} 不同的檔案：${files:-無}"

    original="$(project_without_build_number "refs/tags/$tag")" || fail "讀不到 ${tag} 的專案檔"
    renewed="$(project_without_build_number HEAD)" || fail "讀不到 HEAD 的專案檔"
    [[ "$original" == "$renewed" ]] || fail "續期只能改 build 號，${PROJECT_FILE} 和 ${tag} 另有不同"
}

# 確認 build 號大於遠端與本機所有的 build tag；續期用掉的 build 號只留在 tag，專案檔看不到
require_unused_build_number() {
    local build="$1" highest
    git -C "$REPO_ROOT" fetch --quiet --tags origin || fail "無法取得遠端的 tag"
    highest="$(git -C "$REPO_ROOT" tag --list 'ios-v*-b*' \
        | sed -nE 's/^ios-v[0-9.]+-b([0-9]+)$/\1/p' | sort -n | tail -n 1)" \
        || fail "無法列出 build tag"
    [[ -z "$highest" || "$build" -gt "$highest" ]] \
        || fail "build 號 ${build} 沒有大於已用過的 ${highest}，請改為 $((highest + 1))"
}

# 印出設定檔中每個設定的名稱；不是設定的行可能含有 Key，只印固定文字
setting_names_in() {
    sed -nE \
        -e '/^[[:space:]]*(\/\/.*)?$/d' \
        -e 's/^[[:space:]]*([A-Za-z_][A-Za-z0-9_]*)[[:space:]]*(\[[^]]*\][[:space:]]*)*=.*/\1/p' \
        -e 't' \
        -e 's/.*/不是設定的內容/p' \
        "$1"
}

# 確認本機設定沒有供應商的 Key，而且有正式環境的主機名稱；失敗訊息只寫設定名稱，不寫值
#
# 設定檔只接受 BACKEND_HOST：全部設定都會連同值寫進打包的 log，換了名稱的 Key 也不可以留著
require_packable_configuration() {
    local config="$1" settings="$2" host="$3" debug_host="$4" names name
    names="$(setting_names_in "$config")" || fail "無法讀取 Config.xcconfig"
    names="$(sort -u <<<"$names" | sed -e '/^BACKEND_HOST$/d' -e '/^$/d')"
    [[ -z "$names" ]] \
        || fail "Config.xcconfig 只能有 BACKEND_HOST，請移除：${names//$'\n'/、}；是 Key 時先存進密碼管理工具"
    for name in "${PROVIDER_KEY_NAMES[@]}"; do
        ! grep -qE "^ *${name} =" <<<"$settings" \
            || fail "Release 的建置設定還有 ${name}，App 不再使用，請移除"
    done
    [[ "$host" =~ ^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$ && "$host" != *.invalid ]] \
        || fail "Release 的 BACKEND_HOST 沒有填正式環境的主機名稱，或格式不對"
    [[ "$host" != "$debug_host" ]] \
        || fail "Release 的 BACKEND_HOST 和 Debug 相同，正式的 App 不可以連到測試環境"
}

# 確認 App 的 Info.plist 沒有供應商的 Key，主機名稱和設定相同
require_clean_info_plist() {
    local plist="$1/Info.plist" host="$2" name
    plutil -lint -s "$plist" || fail "讀不到 App 的 Info.plist"
    for name in "${PROVIDER_KEY_NAMES[@]}"; do
        ! plutil -type "$name" "$plist" >/dev/null 2>&1 \
            || fail "App 的 Info.plist 還有 ${name}；${DISCARD_HINT}"
    done
    [[ "$(plutil -extract BACKEND_HOST raw -o - "$plist" 2>/dev/null)" == "$host" ]] \
        || fail "App 的 Info.plist 的 BACKEND_HOST 和建置設定不同"
}

# 確認 App 的每個檔案都沒有 Anthropic 憑證開頭的文字
require_no_anthropic_credential() {
    local app="$1" prefix="$1/" files status=0
    files="$(LC_ALL=C grep -rlaF -e "$ANTHROPIC_CREDENTIAL_PREFIX" "$app")" || status=$?
    ((status <= 1)) || fail "無法檢查 App 內的檔案"
    [[ -z "$files" ]] || fail "App 內有 Anthropic 憑證：${files//"$prefix"/}；${DISCARD_HINT}"
}

# 印出 BuyLedger target 在指定組態的建置設定
build_settings() {
    xcodebuild -project "$PROJECT" -target "$SCHEME" -configuration "$1" -showBuildSettings
}

# 從建置設定取出後端的主機名稱，沒有設定時是空的
backend_host_in() {
    awk -F' = ' '/^ *BACKEND_HOST = / { print $2; exit }' <<<"$1"
}

# 確認打包的 log 沒有供應商的 Key；xcodebuild 會把全部建置設定連同值寫進 log
require_clean_archive_log() {
    local log="$1" text status
    for text in "${PROVIDER_KEY_NAMES[@]}" "$ANTHROPIC_CREDENTIAL_PREFIX"; do
        status=0
        grep -qF -e "$text" "$log" || status=$?
        ((status != 0)) || fail "打包的 log 還有 ${text}；${DISCARD_HINT}"
        ((status == 1)) || fail "無法檢查打包的 log"
    done
}

# 確認測試內容與 API key 的設定齊全，不連線
require_test_notes_inputs() {
    local file="$1"
    [[ -n "$file" ]] || fail "上傳時要以 --test-notes=<檔案> 指定測試內容"
    [[ -f "$file" && -r "$file" ]] || fail "讀不到測試內容的檔案：${file}"
    # 不用系統的 iconv：輸出導向 /dev/null 時，較長的中文內容會被誤判
    jq -Rse 'contains("\ufffd") | not' "$file" >/dev/null 2>&1 \
        || fail "測試內容不是 UTF-8 的文字檔：${file}"
    grep -q '[^[:space:]]' "$file" || fail "測試內容是空的：${file}"
    [[ -n "${ASC_KEY_PATH:-}" && -n "${ASC_KEY_ID:-}" && -n "${ASC_ISSUER_ID:-}" ]] \
        || fail "寫入測試內容需要 ASC_KEY_PATH、ASC_KEY_ID、ASC_ISSUER_ID，三個都要設定"
    [[ -f "$ASC_KEY_PATH" ]] || fail "找不到 API key 檔案：${ASC_KEY_PATH}"
}

# 印出短效的 JWT；altool 把它和其他訊息一起寫到 stderr，失敗時只回報結束碼，不印出內容
asc_token() {
    local text
    text="$(xcrun altool --generate-jwt --api-key "$ASC_KEY_ID" --api-issuer "$ASC_ISSUER_ID" \
        --p8-file-path "$ASC_KEY_PATH" 2>&1)" || return 1
    grep -oE 'eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+' <<<"$text"
}

# 呼叫 App Store Connect API 並印出回應；用法：asc_request <method> <路徑與查詢> [內容]
#
# 結束碼 1 是重試也不會成功的失敗，2 是可以稍後再試的失敗
# JWT 經 stdin 交給 curl，不放在參數，其他程式才看不到
asc_request() {
    local method="$1" path="$2" body="${3:-}" token response code
    local arguments=(--disable --silent --show-error --globoff --max-time 60 --config - --request "$method"
        --write-out '\n%{http_code}')
    if [[ -n "$body" ]]; then
        arguments+=(--header "Content-Type: application/json" --data-binary "$body")
    fi
    if ! token="$(asc_token)"; then
        echo "無法以 API key 產生 JWT，請確認 .p8 檔案、ASC_KEY_ID 與 ASC_ISSUER_ID" >&2
        return 1
    fi
    response="$(curl "${arguments[@]}" "$ASC_API/$path" \
        <<<"header = \"Authorization: Bearer $token\"")" || return 2
    code="${response##*$'\n'}"
    response="${response%$'\n'*}"
    case "$code" in
        2??) printf '%s' "$response" ;;
        429 | 5??)
            echo "App Store Connect 暫時無法使用 (HTTP ${code})" >&2
            return 2
            ;;
        *)
            echo "App Store Connect 拒絕請求 (HTTP ${code})" >&2
            jq -r '.errors[]? | "  \(.title)：\(.detail)"' <<<"$response" >&2 || true
            return 1
            ;;
    esac
}

# 印出 App 在 App Store Connect 的識別碼，同時確認 API key 可以使用
asc_app_id() {
    local response id
    response="$(asc_request GET "apps?filter%5BbundleId%5D=$BUNDLE_ID&fields%5Bapps%5D=bundleId")" \
        || return 1
    id="$(jq -r --arg bundle "$BUNDLE_ID" \
        '[.data[] | select(.attributes.bundleId == $bundle) | .id][0] // empty' <<<"$response")" \
        || return 1
    [[ -n "$id" ]] && printf '%s' "$id"
}

# 等 build 出現在 App Store Connect 並印出識別碼，不等處理完成；結束碼 3 代表 build 處理失敗
wait_for_build() {
    local app="$1" version="$2" build="$3" attempt response status found
    local query="builds?filter%5Bapp%5D=$app&filter%5Bversion%5D=$build"
    query+="&filter%5BpreReleaseVersion.version%5D=$version&filter%5BpreReleaseVersion.platform%5D=IOS"
    query+="&fields%5Bbuilds%5D=version,processingState"
    for ((attempt = 1; attempt <= BUILD_POLL_ATTEMPTS; attempt++)); do
        status=0
        response="$(asc_request GET "$query")" || status=$?
        ((status != 1)) || return 1
        if ((status == 0)); then
            found="$(jq -r '.data[0] // empty | "\(.id) \(.attributes.processingState)"' \
                <<<"$response")" || return 1
            case "$found" in
                "") ;;
                *" FAILED" | *" INVALID")
                    echo "App Store Connect 處理這個 build 失敗 (${found#* })" >&2
                    return 3
                    ;;
                *)
                    printf '%s' "${found% *}"
                    return 0
                    ;;
            esac
        fi
        ((attempt == BUILD_POLL_ATTEMPTS)) || sleep "$POLL_SECONDS"
    done
    echo "等了 $((BUILD_POLL_ATTEMPTS * POLL_SECONDS / 60)) 分鐘，build 還沒有出現" >&2
    return 1
}

# 把測試內容寫到指定的 build，已經有同一個語言的內容時取代它；結束碼和 asc_request 相同
write_test_notes() {
    local build_id="$1" notes="$2" response localization body saved
    response="$(asc_request GET "builds/$build_id/betaBuildLocalizations?limit=200")" || return $?
    localization="$(jq -r --arg locale "$NOTES_LOCALE" \
        '[.data[] | select(.attributes.locale == $locale) | .id][0] // empty' <<<"$response")" \
        || return 1
    if [[ -n "$localization" ]]; then
        body="$(jq -n --arg notes "$notes" --arg id "$localization" \
            '{data: {type: "betaBuildLocalizations", id: $id, attributes: {whatsNew: $notes}}}')" \
            || return 1
        response="$(asc_request PATCH "betaBuildLocalizations/$localization" "$body")" || return $?
    else
        body="$(jq -n --arg notes "$notes" --arg build "$build_id" --arg locale "$NOTES_LOCALE" \
            '{data: {type: "betaBuildLocalizations",
                attributes: {locale: $locale, whatsNew: $notes},
                relationships: {build: {data: {type: "builds", id: $build}}}}}')" || return 1
        response="$(asc_request POST "betaBuildLocalizations" "$body")" || return $?
    fi
    saved="$(jq -r '.data.attributes.whatsNew // empty' <<<"$response")" || return 1
    if [[ -z "$saved" ]]; then
        echo "App Store Connect 的回應沒有測試內容" >&2
        return 1
    fi
}

# 等 build 出現並寫入測試內容，失敗時說明接下來怎麼做
attach_test_notes() {
    local app="$1" version="$2" build="$3" notes="$4" build_id attempt status=0
    local retry_hint="build 不必重新上傳，修正後以 --notes-only 重做這一步"
    echo "▶ 等 $version ($build) 出現在 App Store Connect，再寫入測試內容"
    build_id="$(wait_for_build "$app" "$version" "$build")" || status=$?
    ((status != 3)) || fail "$version ($build) 不能使用，修正後改 build 號再重新上傳"
    ((status == 0)) || fail "測試內容沒有寫入 $version ($build)；${retry_hint}"

    for ((attempt = 1; attempt <= WRITE_ATTEMPTS; attempt++)); do
        status=0
        write_test_notes "$build_id" "$notes" || status=$?
        ((status == 2 && attempt < WRITE_ATTEMPTS)) || break
        sleep "$POLL_SECONDS"
    done
    ((status == 0)) || fail "測試內容沒有寫入 $version ($build)；${retry_hint}"
    echo "✅ 已寫入 $version ($build) 的測試內容"
}

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IOS_DIR="$(dirname "$SCRIPT_DIR")"
REPO_ROOT="$(git -C "$IOS_DIR" rev-parse --show-toplevel)"
readonly SCRIPT_DIR IOS_DIR REPO_ROOT
readonly PROJECT="$IOS_DIR/BuyLedger.xcodeproj"
readonly SCHEME="BuyLedger"
readonly TEAM_ID="23JEQ2524P"
readonly BUNDLE_ID="com.leoho.BuyLedger"
readonly ASC_API="https://api.appstoreconnect.apple.com/v1"
readonly NOTES_LOCALE="zh-Hant"
readonly BUILD_POLL_ATTEMPTS=60
readonly POLL_SECONDS=30
readonly WRITE_ATTEMPTS=5
readonly PROJECT_FILE="apps/ios/BuyLedger.xcodeproj/project.xcproj"

# 允許打包的分支，增減時一併更新 usage
readonly RELEASE_BRANCHES=(
    "features/kmp-3.0.0"
    "release/ios-3.0"
)

# 會進入 App 產物的路徑，打包前必須與 HEAD 一致；打包後的變更只提示
readonly BUILD_INPUTS=(
    "apps/ios/BuyLedger"
    "apps/ios/BuyLedger.xcodeproj"
    "apps/ios/BuyLedgerAccessibilityIDs"
    "apps/ios/scripts/embed-kotlin-shared.sh"
    "shared"
)

# 以前隨 App 打包的 Key，設定、產物與 log 都不可以再出現
readonly PROVIDER_KEY_NAMES=("EXCHANGE_RATE_API_KEY" "ANTHROPIC_API_KEY")
# Anthropic 的 Key 與短效憑證都以這段文字開頭
readonly ANTHROPIC_CREDENTIAL_PREFIX="sk-ant-"
readonly DISCARD_HINT="這次的 archive 與 log 含有 Key，修正後一併刪除"

destination="upload"
check_config_only=false
assume_yes=false
renewed_tag=""
notes_only=false
notes_file=""
for arg in "$@"; do
    case "$arg" in
        --export-only) destination="export" ;;
        --renew=?*) renewed_tag="${arg#*=}" ;;
        --test-notes=?*) notes_file="${arg#*=}" ;;
        --notes-only) notes_only=true ;;
        --yes) assume_yes=true ;;
        --check-config) check_config_only=true ;;
        -h | --help)
            usage
            exit 0
            ;;
        *) fail "未知參數：${arg} (用 --help 查看用法)" ;;
    esac
done

# 1. 前置檢查

if [[ "$notes_only" == true ]]; then
    [[ "$destination" == "upload" && "$check_config_only" != true && -z "$renewed_tag" ]] \
        || fail "--notes-only 只能和 --test-notes、--yes 一起使用"
fi
if [[ "$destination" == "upload" && "$check_config_only" != true ]]; then
    require_test_notes_inputs "$notes_file"
    notes="$(cat "$notes_file")" || fail "讀不到測試內容的檔案：${notes_file}"
elif [[ -n "$notes_file" ]]; then
    fail "--test-notes 只在上傳或 --notes-only 時使用"
fi

if [[ "$check_config_only" != true && "$notes_only" != true ]]; then
    dirty="$(uncommitted_build_inputs)"
    if [[ -n "$dirty" ]]; then
        printf '%s\n' "$dirty" >&2
        fail "App 原始碼、專案檔、embed-kotlin-shared.sh 或 shared/ 有未提交的變更，請先 commit 或 stash"
    fi

    if [[ -n "$renewed_tag" ]]; then
        require_renewal_of "$renewed_tag"
    else
        require_release_branch
    fi
fi

required_files=(Config.xcconfig)
[[ "$notes_only" == true ]] || required_files+=(GoogleService-Info.plist)
for file in "${required_files[@]}"; do
    [[ -f "$IOS_DIR/BuyLedger/Resources/$file" ]] \
        || fail "缺少 BuyLedger/Resources/${file}，範本見同目錄的 example 檔"
done

settings="$(build_settings Release)" || fail "讀取 build settings 失敗"
if [[ "$notes_only" != true ]]; then
    debug_settings="$(build_settings Debug)" || fail "讀取 Debug 的 build settings 失敗"
    backend_host="$(backend_host_in "$settings")"
    require_packable_configuration "$IOS_DIR/BuyLedger/Resources/Config.xcconfig" \
        "$settings" "$backend_host" "$(backend_host_in "$debug_settings")"
fi
if [[ "$check_config_only" == true ]]; then
    echo "✅ 本機設定可以打包"
    exit 0
fi

version="$(awk -F' = ' '/^ *MARKETING_VERSION = / { print $2; exit }' <<<"$settings")"
build="$(awk -F' = ' '/^ *CURRENT_PROJECT_VERSION = / { print $2; exit }' <<<"$settings")"
[[ -n "$version" && -n "$build" ]] || fail "讀不到 MARKETING_VERSION 或 CURRENT_PROJECT_VERSION"
if [[ "$destination" == "upload" ]]; then
    [[ "$notes_only" == true ]] || require_unused_build_number "$build"
    # 打包前就確認 API key 可以使用，不等上傳之後才發現
    app_id="$(asc_app_id)" || fail "無法以 API key 在 App Store Connect 找到 ${BUNDLE_ID}"
fi

head_commit="$(git -C "$REPO_ROOT" rev-parse --short HEAD)"

echo "版本：$version ($build)，commit $head_commit"
if [[ "$notes_only" == true ]]; then
    action="寫入 TestFlight 的測試內容"
elif [[ "$destination" == "upload" ]]; then
    action="上傳 TestFlight"
else
    action="匯出 .ipa 到本機"
fi
echo "動作：${action}"
if [[ "$destination" == "upload" ]]; then
    echo "測試內容："
    sed 's/^/    /' <<<"$notes"
fi

if [[ "$destination" == "upload" && "$assume_yes" != true ]]; then
    if ! read -r -p "確定要${action}？[y/N] " answer; then
        fail "無法讀取確認輸入，非互動執行請加 --yes"
    fi
    [[ "$answer" == "y" || "$answer" == "Y" ]] || fail "已取消"
fi

if [[ "$notes_only" == true ]]; then
    attach_test_notes "$app_id" "$version" "$build" "$notes"
    exit 0
fi

# 2. 封存 (Archive)

readonly STAMP="$(date +%Y%m%d-%H%M%S)"
# 放在 Xcode 預設的 Archives 目錄，Organizer 可直接看到並用於符號化
readonly ARCHIVE_PATH="$HOME/Library/Developer/Xcode/Archives/$(date +%Y-%m-%d)/BuyLedger-$version-$build-$STAMP.xcarchive"
readonly WORK_DIR="$IOS_DIR/build/testflight/$version-$build-$STAMP"
mkdir -p "$WORK_DIR"

echo "▶ 封存中，log：${WORK_DIR}/archive.log"
run_logged "$WORK_DIR/archive.log" archive \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -configuration Release \
    -destination "generic/platform=iOS" \
    -archivePath "$ARCHIVE_PATH" \
    -allowProvisioningUpdates
echo "✅ 封存完成：${ARCHIVE_PATH}"

# 3. 匯出前檢查

readonly ARCHIVED_APP="$ARCHIVE_PATH/Products/Applications/BuyLedger.app"
require_clean_info_plist "$ARCHIVED_APP" "$backend_host"
require_no_anthropic_credential "$ARCHIVED_APP"
require_clean_archive_log "$WORK_DIR/archive.log"
echo "✅ App 與打包的 log 都沒有供應商的 Key"

# 4. 匯出或上傳

# 關閉 manageAppVersionAndBuildNumber，避免上傳時 build 號被改成與提交內容不同
cat >"$WORK_DIR/ExportOptions.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key>
    <string>app-store-connect</string>
    <key>destination</key>
    <string>$destination</string>
    <key>teamID</key>
    <string>$TEAM_ID</string>
    <key>signingStyle</key>
    <string>automatic</string>
    <key>manageAppVersionAndBuildNumber</key>
    <false/>
    <key>uploadSymbols</key>
    <true/>
</dict>
</plist>
EOF

echo "▶ $([[ "$destination" == "upload" ]] && echo "上傳" || echo "匯出")中，log：${WORK_DIR}/export.log"
run_logged "$WORK_DIR/export.log" -exportArchive \
    -archivePath "$ARCHIVE_PATH" \
    -exportOptionsPlist "$WORK_DIR/ExportOptions.plist" \
    -exportPath "$WORK_DIR/export" \
    -allowProvisioningUpdates

if [[ "$destination" == "upload" ]]; then
    echo "✅ 已上傳 $version ($build)，App Store Connect 處理完成後會出現在 TestFlight"
    echo "▶ 接著在 $head_commit 標 tag：ios-v$version-b$build"
else
    echo "✅ 已匯出：${WORK_DIR}/export"
fi

# 5. 打包後檢查

# 打包後這些路徑不應變動；.xcstrings 被改寫代表 catalog 抽取狀態與程式碼不一致
dirty="$(uncommitted_build_inputs)"
if [[ -n "$dirty" ]]; then
    echo "⚠️  打包後 App 原始碼或 shared/ 出現變更；若是 .xcstrings，依 .claude/rules/ios-accessibility-localization.md 修正抽取狀態，不整檔還原：" >&2
    printf '%s\n' "$dirty" >&2
fi

# 6. 測試內容

if [[ "$destination" == "upload" ]]; then
    attach_test_notes "$app_id" "$version" "$build" "$notes"
fi
