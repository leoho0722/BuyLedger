package com.leoho.buyledger.buildlogic

import com.leoho.buyledger.buildlogic.KotlinToken.Kind

/**
 * 可以 opt in `@LedgerAssemblyApi` 的模組
 *
 * 它標示建立帳本連線、寫入器、repository 與 Store 執行環境的入口。只靠標註時，任何模組加一行 `@OptIn` 就能建立另一個
 * 寫入器，繞過帳本唯一的提交佇列。測試由 `buyledger.shared-module` 外掛整批 opt in，不受限制
 */
internal object AssemblyApiUsers {

    /** 受限制的標註名稱，不含 `@` 與套件 */
    private const val ANNOTATION = "LedgerAssemblyApi"

    /** 受限制標註的完整名稱，外掛用它替測試 opt in */
    const val QUALIFIED_ANNOTATION = "com.leoho.buyledger.shared.data.$ANNOTATION"

    /** 可以 opt in 的模組路徑 */
    private val allowedModules = setOf(":bridge")

    /** 正式原始碼的路徑：模組的 `src/` 底下，名稱以 `Main` 結尾的來源集 */
    private val mainSource = Regex("""[^/]+/src/[^/]*Main/.*\.kt""")

    /**
     * 找出組裝根以外 opt in 的位置
     *
     * 正式原始碼只能匯入它，或以 `@LedgerAssemblyApi` 把要求傳給呼叫端，不能取它的類別參照、改名匯入或取型別別名；
     * 建置設定提到它就算違規。註解與正式原始碼的字串不算
     *
     * @param sources 相對於 `shared/` 的路徑與檔案內容
     * @return 每個違規一則說明，包含檔案與行號；沒有任何正式原始碼時是一則說明
     */
    fun violations(sources: Map<String, String>): List<String> {
        if (sources.keys.none(mainSource::matches)) return listOf("沒有找到任何正式原始碼，無法檢查誰 opt in @$ANNOTATION")
        return sources.toSortedMap().flatMap { (path, content) ->
            val module = if ("/" in path) ":${path.substringBefore("/")}" else ":"
            val lines = if (module in allowedModules) emptyList() else linesUsing(path, content)
            lines.map { line ->
                "$module 不可 opt in @$ANNOTATION ($path:$line)，只有 ${allowedModules.joinToString("、")} 可以"
            }
        }
    }

    /**
     * 找出一個檔案 opt in 的行
     *
     * @param path 相對於 `shared/` 的路徑
     * @param content 檔案內容
     * @return 由小到大、不重複的行號；建置設定與正式原始碼以外的檔案一律是空清單
     */
    private fun linesUsing(path: String, content: String): List<Int> {
        val lines = when {
            // 建置設定以字串指定要 opt in 的標註，所以字串也要看
            path.endsWith(".gradle.kts") -> KotlinLexer(content)
                .tokens()
                .filter { it.kind != Kind.KDOC && ANNOTATION in it.text }
                .map { it.line }

            mainSource.matches(path) -> optInLines(KotlinLexer(content).tokens())

            else -> emptyList()
        }
        return lines.distinct()
    }

    /**
     * 找出正式原始碼裡用來 opt in 的行
     *
     * @param tokens 整個檔案的詞
     * @return 行號
     */
    private fun optInLines(tokens: List<KotlinToken>): List<Int> = tokens.indices
        .filter { tokens[it].kind == Kind.WORD && tokens[it].text == ANNOTATION && isOptInUse(tokens, it) }
        .map { tokens[it].line }

    /**
     * 判斷一次提到標註名稱是不是用來 opt in
     *
     * @param tokens 整個檔案的詞
     * @param index 標註名稱的位置
     * @return 後面接著 `::` 或 `as`，或是型別別名的目標時是 `true`
     */
    private fun isOptInUse(tokens: List<KotlinToken>, index: Int): Boolean {
        val next = tokens.getOrNull(index + 1)?.text
        if (next == "as" || (next == ":" && tokens.getOrNull(index + 2)?.text == ":")) return true
        // 跳過名稱前面的套件，型別別名的目標前面是 `=`
        var previous = index - 1
        while (tokens.getOrNull(previous)?.text == ".") previous -= 2
        return tokens.getOrNull(previous)?.text == "="
    }
}
