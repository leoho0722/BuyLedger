package com.leoho.buyledger.buildlogic

import com.leoho.buyledger.buildlogic.KotlinToken.Kind

/**
 * `:core-model` 與 `:domain` 讀取系統時鐘或時區的位置
 *
 * 這兩個模組的計算以參數接收現在的時間與時區，測試注入固定值才會每次相同；直接讀取時仍能編譯，測試只在特定的時間或時區失敗
 *
 * 依名稱判斷，看不出改名匯入 `Clock` 之後的使用、字串範本內的程式，以及平台自己的時間 API
 */
internal object SystemTimeReaders {

    /** 要檢查的模組 */
    private val checkedModules = listOf("core-model", "domain")

    /** 讀取系統時區的函式名稱 */
    private val timeZoneReaders = setOf("currentTimeZone", "currentSystemDefault")

    /**
     * 找出讀取系統時鐘或時區的位置；註解、字串與測試不算
     *
     * @param sources 相對於 `shared/` 的路徑與檔案內容
     * @return 每個違規一則說明，包含檔案與行號；其中一個模組沒有正式原始碼時也是一則說明
     */
    fun violations(sources: Map<String, String>): List<String> = checkedModules.flatMap { module ->
        val checkedSource = Regex("""$module/src/[^/]*Main/.*\.kt""")
        val checked = sources.filterKeys(checkedSource::matches)
        if (checked.isEmpty()) return@flatMap listOf("沒有找到 :$module 的正式原始碼，無法檢查它有沒有讀取系統時間")
        checked.toSortedMap().flatMap { (path, content) ->
            readerLines(KotlinLexer(content).tokens()).map { line ->
                "$path:$line 不可讀取系統的時鐘或時區，改以參數接收 Instant 與 LedgerCalendar"
            }
        }
    }

    /**
     * 找出讀取系統時鐘或時區的行
     *
     * @param tokens 整個檔案的詞
     * @return 由小到大、不重複的行號
     */
    private fun readerLines(tokens: List<KotlinToken>): List<Int> = tokens.indices
        .filter { index ->
            val token = tokens[index]
            token.kind == Kind.WORD && (token.text in timeZoneReaders || isSystemClock(tokens, index))
        }
        .map { tokens[it].line }
        .distinct()

    /**
     * 判斷一個詞是不是 `Clock.System` 的開頭
     *
     * @param tokens 整個檔案的詞
     * @param index 詞的位置
     * @return 接著的兩個詞是 `.` 與 `System` 時是 `true`
     */
    private fun isSystemClock(tokens: List<KotlinToken>, index: Int): Boolean =
        tokens[index].text == "Clock" &&
            tokens.getOrNull(index + 1)?.text == "." &&
            tokens.getOrNull(index + 2)?.text == "System"
}
