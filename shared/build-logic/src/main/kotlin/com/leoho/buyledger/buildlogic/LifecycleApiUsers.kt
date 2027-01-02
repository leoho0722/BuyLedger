package com.leoho.buyledger.buildlogic

/**
 * 可以使用 `@LedgerLifecycleApi` 的模組
 *
 * 它標示會建立或清空帳本的操作。只靠標註時，任何依賴 `:data` 的模組加一行 `@OptIn` 就能繞過清空前的檢查
 */
internal object LifecycleApiUsers {

    /** 受限制的標註名稱，不含 `@` */
    private const val ANNOTATION = "LedgerLifecycleApi"

    /** 宣告這個標註的模組；可以標示自己的函式，但不可以在內部使用而不標示出來 */
    private const val OWNER = ":data"

    /**
     * 可以任意使用這個標註的模組路徑
     *
     * `:debug-support` 替 UI 測試建立資料庫並寫入種子，只給 Debug 建置使用，正式的 App 不含它
     */
    private val allowedModules = setOf(":migration", ":debug-support")

    /** [OWNER] 裡可以在內部使用的檔案：啟動準備的入口，由各平台的掃描限制誰可以呼叫它 */
    private val launchEntry = Regex("""data/src/commonMain/.*/LaunchLedger\.kt""")

    /** 不標示出來的使用：直接 opt in，或改名匯入後再 opt in */
    private val hiddenUse = Regex("""OptIn\([^)]*\b$ANNOTATION\b|\b$ANNOTATION\s+as\s""")

    /** 測試原始碼的路徑：模組的 `src/` 底下，名稱以 `Test` 結尾的來源集 */
    private val testSource = Regex("""[^/]+/src/[^/]*Test/.*""")

    /**
     * 找出不可以使用這個標註的檔案；測試不受限制
     *
     * @param sources 相對於 `shared/` 的路徑與檔案內容
     * @return 每個違規一則說明；沒有違規時是空清單
     */
    fun violations(sources: Map<String, String>): List<String> = sources.toSortedMap().mapNotNull { (path, content) ->
        val module = if ("/" in path) ":${path.substringBefore("/")}" else ":"
        val isViolation = when {
            testSource.matches(path) || launchEntry.matches(path) || module in allowedModules -> false

            // 建置設定 opt in 之後整個模組都不必標示，所以只有原始碼可以提到這個標註
            module == OWNER && path.endsWith(".kt") -> hiddenUse.containsMatchIn(content)

            else -> ANNOTATION in content
        }
        if (isViolation) "$module 不可使用 @$ANNOTATION ($path)，只有 ${allowedModules.joinToString("、")} 可以" else null
    }
}
