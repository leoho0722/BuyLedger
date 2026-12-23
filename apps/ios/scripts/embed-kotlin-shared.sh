#!/bin/sh
# 編譯 Swift 之前，產生並嵌入共用 Kotlin 程式碼的 Swift 模組
#
# 由 App target 的「Run Script: Embed Kotlin Swift Export」執行，需要 Xcode 的環境變數
set -eu

SHARED_DIR="$SRCROOT/../../shared"
JDK_VERSION=$(sed -n 's/^toolchainVersion=//p' "$SHARED_DIR/gradle/gradle-daemon-jvm.properties")

# 印出 Xcode 看得懂的錯誤後結束
fail() {
    echo "error: ${1}，安裝方式見 shared/README.md" >&2
    exit 1
}

# 目錄是不是指定版本的 JDK
is_pinned_jdk() {
    grep -q "^JAVA_VERSION=\"$JDK_VERSION[.\"]" "$1/release" 2>/dev/null
}

# 從 Xcode 啟動時讀不到 shell 設定檔裡的 JAVA_HOME，從終端機啟動時它可能指向其他版本
if ! is_pinned_jdk "${JAVA_HOME:-}"; then
    JAVA_HOME=$(/usr/libexec/java_home -v "$JDK_VERSION" 2>/dev/null) || fail "找不到 JDK $JDK_VERSION"
    # java_home 找不到指定版本時會回傳其他版本，而且結束碼是 0
    is_pinned_jdk "$JAVA_HOME" || fail "找不到 JDK $JDK_VERSION"
    export JAVA_HOME
fi

cd "$SHARED_DIR"
./gradlew :bridge:embedSwiftExportForXcode
