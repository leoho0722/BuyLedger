package com.leoho.buyledger.guards

/** 原始字串前後的引號 */
private const val RAW_QUOTE = "\"\"\""

/** 字串裡接在 `$` 後面的名稱；數字開頭的不是名稱，例如 `$1` */
private val templateName = Regex("""[\p{L}_][\p{L}\p{N}_]*""")

/**
 * 去掉註解、字串與字元，只留下程式碼；字串樣板的 `${...}` 與 `$name` 也會執行，所以留下
 *
 * @param text 檔案的內容
 * @return 去掉的部分換成空格的內容；長度與換行不變，行號才對得上
 */
internal fun codeOf(text: String): String = KotlinCodeReader(text).read()

/**
 * 找出全部的字串，包含字串樣板的 `${...}` 裡的字串；註解與字元不算
 *
 * @param text 檔案的內容
 * @return 依開頭位置排序的字串
 */
internal fun stringsOf(text: String): List<KotlinString> =
    KotlinCodeReader(text).apply { read() }.strings.sortedBy { it.start }

/**
 * 原始碼裡的一個字串
 *
 * @property start 開頭的引號在檔案裡的位置
 * @property text 字串的文字，不含前後的引號與樣板
 */
internal data class KotlinString(val start: Int, val text: String)

/**
 * 逐字讀取 Kotlin 原始碼，把程式碼以外的部分換成空格，並記下讀到的字串
 *
 * 樣板裡可以再有字串，例如 `"${code ?: "無"}"`，用正規表示式比對時會在內層的引號結束
 *
 * @property text 檔案的內容
 */
private class KotlinCodeReader(private val text: String) {

    /** 讀過的字串；樣板裡的字串先讀完，所以排在外層的字串前面 */
    val strings = mutableListOf<KotlinString>()

    /** 讀過的內容，長度就是目前的位置 */
    private val code = StringBuilder(text.length)

    /** 後面還有沒讀的內容 */
    private val hasNext: Boolean get() = code.length < text.length

    /**
     * 讀取全部的內容
     *
     * @return 和 [text] 等長的程式碼
     */
    fun read(): String {
        readCode(isTemplate = false)
        return code.toString()
    }

    /**
     * 讀取程式碼，略過其中的註解與字串
     *
     * @param isTemplate 是不是字串樣板的 `${...}`；是的時候讀完對應的 `}` 就返回，不是的時候讀到結尾
     */
    private fun readCode(isTemplate: Boolean) {
        var openBraces = 0
        while (hasNext) {
            val next = text[code.length]
            when {
                isNext("//") -> skipLine()

                isNext("/*") -> skipBlockComment()

                isNext(RAW_QUOTE) -> readString(RAW_QUOTE)

                next == '"' || next == '\'' -> readString(next.toString())

                isTemplate && openBraces == 0 && next == '}' -> {
                    skip(1)
                    return
                }

                else -> {
                    if (next == '{') openBraces += 1
                    if (next == '}') openBraces -= 1
                    code.append(next)
                }
            }
        }
    }

    /**
     * 讀取字串或字元，只留下樣板裡的程式碼
     *
     * @param quote 前後的引號
     */
    private fun readString(quote: String) {
        val isRaw = quote == RAW_QUOTE
        val start = code.length
        val content = StringBuilder()
        skip(quote.length)
        while (hasNext && !isNext(quote)) {
            when {
                isNext("$") -> readTemplate()

                !isRaw && isNext("\\") -> skip(2)

                else -> {
                    content.append(text[code.length])
                    skip(1)
                }
            }
        }
        if (quote != "'") strings += KotlinString(start, content.toString())
        skip(quote.length)
        // 原始字串的內容可以用引號結尾，連續的引號裡最後三個才是結尾
        while (isRaw && isNext("\"")) skip(1)
    }

    /** 讀取字串裡的 `$`；後面不是大括號或名稱時，它只是文字 */
    private fun readTemplate() {
        skip(1)
        if (isNext("{")) {
            skip(1)
            readCode(isTemplate = true)
        } else {
            templateName.matchAt(text, code.length)?.let { code.append(it.value) }
        }
    }

    /** 略過單行註解，換行留給後面讀取 */
    private fun skipLine() {
        while (hasNext && !isNext("\n")) skip(1)
    }

    /** 略過區塊註解；裡面可以再有區塊註解，每一層都要結束 */
    private fun skipBlockComment() {
        var depth = 0
        do {
            when {
                isNext("/*") -> {
                    depth += 1
                    skip(2)
                }

                isNext("*/") -> {
                    depth -= 1
                    skip(2)
                }

                else -> skip(1)
            }
        } while (hasNext && depth > 0)
    }

    /**
     * 判斷後面的內容是不是以指定的文字開頭
     *
     * @param prefix 要比對的文字
     * @return 相同時為 `true`
     */
    private fun isNext(prefix: String): Boolean = text.startsWith(prefix, code.length)

    /**
     * 把後面的內容換成空格，保留換行；剩下的內容不夠時停在結尾
     *
     * @param count 字數
     */
    private fun skip(count: Int) {
        val end = minOf(code.length + count, text.length)
        while (code.length < end) code.append(if (text[code.length] == '\n') '\n' else ' ')
    }
}
