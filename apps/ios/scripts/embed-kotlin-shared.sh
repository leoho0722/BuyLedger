#!/bin/sh
# 編譯 Swift 之前，產生並嵌入共用 Kotlin 程式碼的 Swift 模組
#
# 由 App target 的「Run Script: Embed Kotlin Swift Export」執行，需要 Xcode 的環境變數
set -eu

SHARED_DIR="$SRCROOT/../../shared"
JDK_VERSION=$(sed -n 's/^toolchainVersion=//p' "$SHARED_DIR/gradle/gradle-daemon-jvm.properties")

# 印出 Xcode 看得懂的錯誤後結束
fail() {
    echo "error: $1，處理方式見 shared/README.md" >&2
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

# 只給 Debug 使用的入口 (例如互通驗證) 不可進入發佈的 App
DEBUG_BRIDGE=false
if [ "$CONFIGURATION" = "Debug" ]; then
    DEBUG_BRIDGE=true
fi

# 效能測試以 Debug 執行，但要量測最佳化的 Kotlin；Gradle 外掛只在 CONFIGURATION 不是 Debug 或 Release 時才看這個變數
if [ -n "${KOTLIN_FRAMEWORK_BUILD_TYPE:-}" ]; then
    export CONFIGURATION="$KOTLIN_FRAMEWORK_BUILD_TYPE"
fi

cd "$SHARED_DIR"
./gradlew :bridge:embedSwiftExportForXcode -Pbuyledger.debugBridge="$DEBUG_BRIDGE"

# Kotlin 改了任務名稱或輸出位置時，修正會默默失去作用，所以檢查 App 實際使用的標頭檔
grep -q NS_RETURNS_RETAINED "$BUILT_PRODUCTS_DIR/KotlinRuntime/KotlinBase.h" \
    || fail "KotlinBase.h 沒有 KT-90382 的修正，Kotlin 物件交給 Swift 後不會釋放"
