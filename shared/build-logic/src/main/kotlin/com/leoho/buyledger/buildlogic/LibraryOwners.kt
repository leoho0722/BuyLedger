package com.leoho.buyledger.buildlogic

/**
 * 只有一個模組可以依賴的第三方函式庫
 *
 * 換掉這些函式庫時，影響才會限制在負責的模組。只檢查模組自己宣告的依賴，
 * 隨負責的模組傳遞過來的函式庫不在檢查範圍
 */
internal object LibraryOwners {

    /** 函式庫的 group 與負責的模組 */
    private val ownerByGroup = mapOf(
        "io.insert-koin" to ":bridge",
        "app.cash.sqldelight" to ":data",
        "androidx.sqlite" to ":data",
        // SQLDelight 的 iOS 驅動使用的 SQLite 包裝
        "co.touchlab" to ":data",
        "com.google.crypto.tink" to ":network",
    )

    /**
     * 找出歸屬表不允許的依賴
     *
     * @param dependencies 各模組路徑與它宣告依賴的函式庫，格式是 `group:name`
     * @return 每個違規一則說明；沒有違規時是空清單
     */
    fun violations(dependencies: Map<String, Set<String>>): List<String> =
        dependencies.toSortedMap().flatMap { (module, libraries) ->
            libraries.sorted().mapNotNull { library ->
                ownerByGroup[library.substringBefore(":")]
                    ?.takeIf { owner -> owner != module }
                    ?.let { owner -> "$module 不可依賴 $library，只有 $owner 可以" }
            }
        }
}
