package com.leoho.buyledger.buildlogic

/**
 * `:presentation` 可以引用的 `:data` 型別
 *
 * 只能引用介面、列舉、sealed、data class 這些契約與值型別，由 `:data` 的宣告判斷。一般類別與 `make…` 工廠會讓 Store
 * 直接碰到儲存：測試不能換成假的物件，Debug 建置也注入不了寫入失敗
 */
internal object PresentationDataAccess {

    /** 要檢查的原始碼：`:presentation` 的正式原始碼 */
    private val checkedSource = Regex("""presentation/src/[^/]*Main/.*\.kt""")

    /** 判斷型別種類的原始碼：`:data` 的正式原始碼 */
    private val dataSource = Regex("""data/src/[^/]*Main/.*\.kt""")

    /** `:data` 套件的各段 */
    private val dataPackage = "com.leoho.buyledger.shared.data".split(".")

    /** 有其中一個修飾詞的 class 與 object 是值型別或封閉的結果型別 */
    private val valueModifiers = setOf("annotation", "data", "enum", "sealed", "value")

    /** 只保存值、但沒有宣告成 data class 的型別 */
    private val plainValues = setOf("LedgerQueryResult")

    /** 只給平台的啟動準備使用的介面；畫面使用時會在帳本開啟之後建立或移開它 */
    private val launchOnly = setOf("LaunchLedger")

    /** 工廠函式名稱的開頭 */
    private const val FACTORY_PREFIX = "make"

    /**
     * 找出引用儲存物件的位置；測試不受限制
     *
     * 匯入與寫出完整套件的使用都算，萬用字元匯入一律不可使用。找不到宣告的型別 (例如產生的程式) 也不可使用
     *
     * @param sources 相對於 `shared/` 的路徑與檔案內容
     * @return 每個違規一則說明，包含檔案與行號；沒有 `:presentation` 的正式原始碼時是一則說明
     * @throws IllegalStateException `:data` 有看不懂的原始碼時
     */
    fun violations(sources: Map<String, String>): List<String> {
        val checked = sources.filterKeys(checkedSource::matches)
        if (checked.isEmpty()) return listOf("沒有找到 :presentation 的正式原始碼，無法檢查它引用的 :data 型別")
        val contracts = contracts(sources.filterKeys(dataSource::matches))
        return checked.toSortedMap().flatMap { (path, content) ->
            references(content)
                .filterNot { it.name in contracts }
                .map { "$path:${it.line} ${problem(it.name)}" }
        }
    }

    /**
     * 說明一個不可以引用的名稱
     *
     * @param name 型別或工廠函式的名稱；萬用字元是 `*`
     * @return 不含位置的說明
     */
    private fun problem(name: String): String = if (name == "*") {
        "不可用萬用字元匯入 :data，逐一匯入用到的型別"
    } else {
        "不可使用 $name，改用 LedgerQuerySource 訂閱，或以 CampaignEdits 這類介面修改"
    }

    /**
     * 找出 `:data` 可以引用的型別
     *
     * @param sources `:data` 的正式原始碼
     * @return 公開的最外層契約與值型別名稱
     * @throws IllegalStateException 遇到看不懂的原始碼時
     */
    private fun contracts(sources: Map<String, String>): Set<String> {
        val declared = sources.flatMap { (path, content) ->
            runCatching { KotlinDeclarations.extract(content) }
                .getOrElse { throw IllegalStateException("$path 無法檢查：${it.message}", it) }
                .filter(::isContract)
                .map { it.name }
        }
        return plainValues + declared - launchOnly
    }

    /**
     * 判斷一個宣告是不是公開的最外層契約或值型別
     *
     * @param declaration `:data` 的宣告
     * @return 介面，或帶有值型別修飾詞的 class 與 object 時是 `true`
     */
    private fun isContract(declaration: KotlinDeclaration): Boolean {
        if ("." in declaration.name || "public" !in declaration.modifiers) return false
        return when (declaration.keyword) {
            "interface" -> true
            "class", "object" -> declaration.modifiers.any { it in valueModifiers }
            else -> false
        }
    }

    /**
     * 找出原始碼指向 `:data` 套件的型別、工廠函式與萬用字元；註解與字串不算
     *
     * @param content 原始碼
     * @return 依出現順序排列的引用
     */
    private fun references(content: String): List<Reference> {
        val tokens = KotlinLexer(content).tokens()
        return tokens.indices.mapNotNull { referenceAt(tokens, it) }
    }

    /**
     * 讀取從 [start] 開始的 `:data` 完整名稱
     *
     * @param tokens 整個檔案的詞
     * @param start 可能是套件第一段的位置
     * @return 套件之後的型別、工廠函式或萬用字元；這裡不是 `:data` 套件，或指向其他函式時是 `null`
     */
    private fun referenceAt(tokens: List<KotlinToken>, start: Int): Reference? {
        val isDataPackage = dataPackage.withIndex().all { (offset, segment) ->
            val index = start + offset * 2
            tokens.getOrNull(index)?.text == segment && (offset == 0 || tokens[index - 1].text == ".")
        }
        if (!isDataPackage) return null
        // 套件最後一段的下一個詞
        var index = start + dataPackage.size * 2 - 1
        while (tokens.getOrNull(index)?.text == ".") {
            val segment = tokens.getOrNull(index + 1) ?: return null
            val name = segment.text
            val isLowercase = name.first().isLowerCase()
            // 小寫而且後面還有名稱的是子套件
            if (isLowercase && tokens.getOrNull(index + 2)?.text == ".") {
                index += 2
                continue
            }
            return Reference(name, segment.line).takeUnless { isLowercase && !name.startsWith(FACTORY_PREFIX) }
        }
        return null
    }

    /**
     * 一次對 `:data` 的引用
     *
     * @property name 型別或工廠函式的名稱；萬用字元是 `*`
     * @property line 名稱所在的行
     */
    private class Reference(val name: String, val line: Int)
}
