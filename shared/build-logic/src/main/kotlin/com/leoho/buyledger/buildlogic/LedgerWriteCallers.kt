package com.leoho.buyledger.buildlogic

/**
 * `:data` 內可以直接寫入資料庫的檔案
 *
 * 帳本的寫入都要經過 `LedgerWriter`，才會依序提交、寫回平台資料庫並通知畫面重新讀取。新增的類別直接呼叫 `DatabaseHandle` 時
 * 這三件事都不會發生，其他測試也不會失敗
 */
internal object LedgerWriteCallers {

    /** 要檢查的原始碼：`:data` 的正式原始碼 */
    private val checkedSource = Regex("""data/src/[^/]*Main/.*\.kt""")

    /** `:data` 正式原始碼的套件目錄 */
    private const val PACKAGE_DIRECTORY = "data/src/commonMain/kotlin/com/leoho/buyledger/shared/data"

    /** 帳本的 repository：每個寫入函式都包在 `LedgerWriter.write` 內，由 `WriteFunctionTable` 的測試確認 */
    private val ledgerRepositories = setOf(
        "$PACKAGE_DIRECTORY/CampaignRepository.kt",
        "$PACKAGE_DIRECTORY/LookupRepository.kt",
        "$PACKAGE_DIRECTORY/OrderRepository.kt",
    )

    /** 不寫回平台資料庫的內容：整份匯入、遷移狀態、幣別快取與照片檔案 */
    private val unmirroredStores = setOf(
        "$PACKAGE_DIRECTORY/CurrencyMetadataRepository.kt",
        "$PACKAGE_DIRECTORY/LedgerDatasetRepository.kt",
        "$PACKAGE_DIRECTORY/MigrationStateRepository.kt",
        "$PACKAGE_DIRECTORY/photo/PhotoStore.kt",
    )

    /** 型別是 `DatabaseHandle` 的參數或屬性名稱 */
    private val handleName = Regex("""(\w+)\s*:\s*DatabaseHandle\b""")

    /**
     * 找出沒有登記卻直接寫入資料庫的檔案；測試不受限制
     *
     * @param sources 相對於 `shared/` 的路徑與檔案內容
     * @return 每個違規一則說明；沒有違規時是空清單
     */
    fun violations(sources: Map<String, String>): List<String> =
        sources.toSortedMap().mapNotNull { (path, content) ->
            val isViolation = checkedSource.matches(path) &&
                path !in ledgerRepositories &&
                path !in unmirroredStores &&
                writesDatabase(content)
            if (isViolation) "$path 直接寫入資料庫，帳本的寫入要經過 LedgerWriter；不是帳本內容時登記到 LedgerWriteCallers" else null
        }

    /**
     * 是否呼叫 `DatabaseHandle` 的寫入函式
     *
     * @param content 檔案內容
     * @return 有呼叫時為 `true`
     */
    private fun writesDatabase(content: String): Boolean {
        val names = handleName.findAll(content).map { it.groupValues[1] }.toSet() + "handle"
        val call = Regex("""\b(?:${names.joinToString("|")})\s*\.\s*(?:write|writePhotos|commit)\b""")
        return call.containsMatchIn(content)
    }
}
