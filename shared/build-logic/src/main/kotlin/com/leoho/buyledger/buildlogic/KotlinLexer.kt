package com.leoho.buyledger.buildlogic

import com.leoho.buyledger.buildlogic.KotlinToken.Kind

/**
 * Kotlin 原始碼的一個詞
 *
 * @property kind 詞的種類
 * @property text 原始碼中的文字
 * @property line 所在的行，從 1 開始
 * @property column 在這一行的位置，從 0 開始
 * @property isFirstInLine 前面只有空白時是 `true`
 */
internal data class KotlinToken(
    val kind: Kind,
    val text: String,
    val line: Int,
    val column: Int,
    val isFirstInLine: Boolean,
) {

    /** 詞的種類 */
    enum class Kind {

        /** 說明宣告的 KDoc */
        KDOC,

        /** 關鍵字或名稱，包含反引號括住的名稱 */
        WORD,

        /** 字串或字元，連同引號 */
        LITERAL,

        /** 符號；除了 `->` 以外，每個字元各是一個詞 */
        SYMBOL,
    }
}

/**
 * 把 Kotlin 原始碼切成詞，略過空白與 KDoc 以外的註解
 *
 * @property source 原始碼；要能通過編譯
 */
internal class KotlinLexer(private val source: String) {

    /** 下一個要讀的位置 */
    private var position = 0

    /**
     * 從頭讀到檔案結尾，每個實例只能呼叫一次
     *
     * @return 依出現順序排列的詞
     * @throws IllegalStateException 註解、字串或反引號沒有結尾時
     */
    fun tokens(): List<KotlinToken> = buildList {
        var line = 1
        var lineStart = 0
        while (position < source.length) {
            val start = position
            advance()?.let { kind ->
                add(
                    KotlinToken(
                        kind = kind,
                        text = source.substring(start, position),
                        line = line,
                        column = start - lineStart,
                        isFirstInLine = source.substring(lineStart, start).isBlank(),
                    ),
                )
            }
            for (index in start until position) {
                if (source[index] != '\n') continue
                line++
                lineStart = index + 1
            }
        }
    }

    /**
     * 前進到下一個詞、註解或空白字元的結尾
     *
     * @return 讀到的詞的種類；略過的內容是 `null`
     * @throws IllegalStateException 註解、字串或反引號沒有結尾時
     */
    private fun advance(): Kind? {
        val character = source[position]
        return when {
            character.isWhitespace() -> null.also { position++ }

            isAt("//") -> null.also { while (position < source.length && !isAt("\n")) position++ }

            isAt("/*") -> {
                val isKDoc = isAt("/**") && !isAt("/**/")
                skipComment()
                Kind.KDOC.takeIf { isKDoc }
            }

            character == '"' -> Kind.LITERAL.also { skipString() }

            character == '\'' -> Kind.LITERAL.also { skipCharacter() }

            character == '`' -> Kind.WORD.also { skipQuotedName() }

            isNamePart(character) -> Kind.WORD.also {
                while (position < source.length && isNamePart(source[position])) position++
            }

            else -> Kind.SYMBOL.also { position += if (isAt("->")) 2 else 1 }
        }
    }

    /**
     * 略過區塊註解；Kotlin 的區塊註解可以巢狀
     *
     * @throws IllegalStateException 沒有結尾時
     */
    private fun skipComment() {
        val start = position
        var depth = 0
        do {
            ensureNotAtEnd(start)
            when {
                isAt("/*") -> {
                    depth++
                    position += 2
                }

                isAt("*/") -> {
                    depth--
                    position += 2
                }

                else -> position++
            }
        } while (depth > 0)
    }

    /**
     * 略過反引號括住的名稱
     *
     * @throws IllegalStateException 沒有結尾時
     */
    private fun skipQuotedName() {
        val start = position++
        while (!isAt("`")) {
            ensureNotAtEnd(start)
            position++
        }
        position++
    }

    /**
     * 略過字串與其中 `${}` 的程式碼
     *
     * @throws IllegalStateException 沒有結尾時
     */
    private fun skipString() {
        val start = position
        val isRaw = isAt(RAW_QUOTE)
        val quote = if (isRaw) RAW_QUOTE else "\""
        position += quote.length
        while (!isAt(quote)) {
            ensureNotAtEnd(start)
            when {
                isAt("\${") -> skipTemplate()
                !isRaw && isAt("\\") -> position += 2
                else -> position++
            }
        }
        position += quote.length
        // 原始字串的內容可以用引號結尾，例如 """他說 "好""""
        while (isRaw && isAt("\"")) position++
    }

    /**
     * 略過字串中的 `${}`，裡面可以有字串、註解與大括號
     *
     * @throws IllegalStateException 沒有結尾時
     */
    private fun skipTemplate() {
        val start = position++
        var depth = 0
        do {
            ensureNotAtEnd(start)
            val tokenStart = position
            if (advance() != Kind.SYMBOL) continue
            if (source[tokenStart] == '{') depth++
            if (source[tokenStart] == '}') depth--
        } while (depth > 0)
    }

    /**
     * 略過字元
     *
     * @throws IllegalStateException 沒有結尾時
     */
    private fun skipCharacter() {
        val start = position++
        while (!isAt("'")) {
            ensureNotAtEnd(start)
            position += if (isAt("\\")) 2 else 1
        }
        position++
    }

    /**
     * 確認還沒讀到檔案結尾；沒有成對的引號或註解不會自己結束
     *
     * @param start 引號或註解開始的位置
     * @throws IllegalStateException 已經讀到檔案結尾時
     */
    private fun ensureNotAtEnd(start: Int) {
        if (position < source.length) return
        error("第 ${source.take(start).count { it == '\n' } + 1} 行開始的註解、字串或名稱沒有結尾")
    }

    /**
     * 目前的位置是不是接著 [text]
     *
     * @param text 要比對的文字
     * @return 完全相同時是 `true`
     */
    private fun isAt(text: String): Boolean = source.startsWith(text, position)

    /**
     * 字元能不能出現在沒有反引號的名稱裡
     *
     * @param character 要判斷的字元
     * @return 文字、數字與底線是 `true`
     */
    private fun isNamePart(character: Char): Boolean = character.isLetterOrDigit() || character == '_'

    /** 詞的邊界用到的常數 */
    private companion object {

        /** 原始字串的引號 */
        const val RAW_QUOTE = "\"\"\""
    }
}
