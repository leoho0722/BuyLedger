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

# 最佳化的 Debug 建置和發佈共用輸出目錄，Kotlin 外掛會把上一次留下的目的檔一起合併，所以發佈時先清掉
if [ "$DEBUG_BRIDGE" = false ]; then
    rm -rf bridge/build/SPMBuild/*/Release
fi

./gradlew :bridge:embedSwiftExportForXcode -Pbuyledger.debugBridge="$DEBUG_BRIDGE"

# Kotlin 改了任務名稱或輸出位置時，修正會默默失去作用，所以檢查 App 實際使用的標頭檔
grep -q NS_RETURNS_RETAINED "$BUILT_PRODUCTS_DIR/KotlinRuntime/KotlinBase.h" \
    || fail "KotlinBase.h 沒有 KT-90382 的修正，Kotlin 物件交給 Swift 後不會釋放"

# 只給 Debug 使用的入口不可留在產物裡；不看 CONFIGURATION，它可能已經被 KOTLIN_FRAMEWORK_BUILD_TYPE 改寫
if [ "$DEBUG_BRIDGE" = false ]; then
    # 這兩個位置每次建置都會覆寫，不會留下上一次的內容
    set -- "$BUILT_PRODUCTS_DIR/BuyLedgerShared.swiftmodule" "$BUILT_PRODUCTS_DIR/libBuyLedgerShared.a"
    for product in "$@"; do
        # 一定存在的入口也找不到，代表輸出位置或格式改變，接下來的檢查會默默失去作用
        grep -rq makeSharedEnvironment "$product" || fail "$product 找不到 makeSharedEnvironment，無法檢查只給 Debug 使用的入口"
    done
    for debug_entry in \
        BuyLedgerSharedInteropProbe \
        BuyLedgerSharedDebugSupport \
        seedLedger \
        makeLedgerContentWriter \
        makeLedgerPhotoReader \
        injectLedgerQueryFault \
        injectLedgerWriteFault \
        probeLedgerWrite \
        triggerStoreReducerFault; do
        if grep -rq "$debug_entry" "$@"; then
            fail "發佈的 App 含有只給 Debug 使用的 $debug_entry"
        fi
    done
fi
