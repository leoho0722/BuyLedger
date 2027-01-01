package com.leoho.buyledger.buildlogic

/**
 * 把一個對照檔寫成 Kotlin 測試原始碼
 *
 * iOS 模擬器上的測試讀不到 repo 的檔案，所以內容要放進程式碼
 *
 * @property subject 主題，例如 `order-summary`
 * @property json 對照檔的全文
 * @property isSubjectClass `<主題>Parity` 是否為要建立實例的類別；`false` 代表是 `object`
 */
internal class ParityFixtureSource(
    private val subject: String,
    private val json: String,
    private val isSubjectClass: Boolean = false,
) {

    /** 主題的大駝峰名稱，例如 `OrderSummary`、`AISummaryFailureCases` */
    private val typeName = subject.split("-").joinToString("", transform = ::capitalized)

    /** 內嵌對照檔的常數名稱，例如 `orderSummaryFixture`、`aiSummaryFailureCasesFixture` */
    val fixtureName: String = subject.substringBefore("-").let { it + typeName.drop(it.length) + "Fixture" }

    /** 內嵌對照檔的檔名 */
    val fixtureFileName: String = "${typeName}Fixture.kt"

    /** 比對測試的檔名 */
    val testFileName: String = "${typeName}ParityTest.kt"

    /**
     * 比對對照檔的測試
     *
     * 測試使用模組自己寫的 `<主題>Parity`，主題沒有實作時編譯就會失敗
     *
     * @return 檔案 [testFileName] 的全文
     */
    fun renderTest(): String = buildString {
        appendLine(HEADER)
        appendLine()
        appendLine("import kotlin.test.Test")
        appendLine()
        appendLine("class ${typeName}ParityTest {")
        appendLine()
        appendLine("    @Test")
        appendLine("    fun compute_所有案例_和對照檔相同() {")
        val construction = if (isSubjectClass) "()" else ""
        appendLine("        ${typeName}Parity$construction.verify($fixtureName)")
        appendLine("    }")
        appendLine("}")
    }

    /**
     * 產生內嵌對照檔的原始碼
     *
     * @return 檔案 [fixtureFileName] 的全文，宣告 [fixtureName]
     * @throws IllegalArgumentException 對照檔有一行超過 [MAX_CHUNK_BYTES] 位元組時
     */
    fun renderFixture(): String = buildString {
        appendLine(HEADER)
        appendLine()
        appendLine("internal val $fixtureName = ParityFixture(")
        appendLine("    subject = \"$subject\",")
        appendLine("    byteCount = ${json.byteCount()},")
        appendLine("    chunks = listOf(")
        chunks().forEach { appendLine("        \"${escaped(it)}\",") }
        appendLine("    ),")
        appendLine(")")
    }

    /**
     * 依行切成多段，依序接起來就是原文
     *
     * JVM 的 class 檔限制一個字串常數最多 65,535 位元組，較大的對照檔放不進一個常數
     *
     * @return 依原文順序的各段，每段不超過 [MAX_CHUNK_BYTES] 位元組，同一行不會拆到兩段
     * @throws IllegalArgumentException 有一行超過 [MAX_CHUNK_BYTES] 位元組時
     */
    fun chunks(): List<String> {
        val chunks = mutableListOf<String>()
        val current = StringBuilder()
        var currentSize = 0
        for (line in json.split(lineEnd)) {
            val size = line.byteCount()
            require(size <= MAX_CHUNK_BYTES) {
                "$subject.json 有一行超過 $MAX_CHUNK_BYTES 位元組，放不進字串常數"
            }
            if (currentSize + size > MAX_CHUNK_BYTES) {
                chunks += current.toString()
                current.clear()
                currentSize = 0
            }
            current.append(line)
            currentSize += size
        }
        return chunks + current.toString()
    }

    /** 切段上限、檔頭，以及不限單一對照檔的轉換 */
    companion object {

        /** 每段的上限，和 65,535 之間留有餘裕 */
        const val MAX_CHUNK_BYTES = 30_000

        /** 每個產生的原始碼的開頭：不要手改的說明與套件宣告 */
        private const val HEADER =
            "// 由 generateParityFixtures 產生，不要手改\npackage com.leoho.buyledger.shared.parity"

        /** 主題可能用到的兩個字母縮寫，在名稱裡全部大寫 */
        private val twoLetterAcronyms = setOf("ai", "fx", "io")

        /** 換行之後的位置；換行字元留在前一段 */
        private val lineEnd = Regex("(?<=\n)")

        /**
         * 產生列出模組驗證的所有對照檔的原始碼
         *
         * @param sources 由模組驗證的對照檔，清單依這個順序列出
         * @return 宣告 `parityFixtures` 清單的原始碼
         */
        fun renderIndex(sources: List<ParityFixtureSource>): String = buildString {
            appendLine(HEADER)
            appendLine()
            appendLine("internal val parityFixtures: List<ParityFixture> = listOf(")
            sources.forEach { appendLine("    ${it.fixtureName},") }
            appendLine(")")
        }

        /**
         * 跳脫反斜線、雙引號、`$`、tab 與換行字元
         *
         * @param text 原文
         * @return 寫進 Kotlin 字串常數的形式，不含前後的雙引號
         */
        fun escaped(text: String): String = text
            .replace("\\", "\\\\")
            .replace("\"", "\\\"")
            .replace("$", "\\$")
            .replace("\t", "\\t")
            .replace("\r", "\\r")
            .replace("\n", "\\n")

        /**
         * 把主題的一個單字轉成大駝峰名稱的一段
         *
         * @param word 全小寫的單字
         * @return 首字大寫；兩個字母的縮寫全部大寫
         */
        private fun capitalized(word: String): String =
            if (word in twoLetterAcronyms) word.uppercase() else word.replaceFirstChar(Char::uppercase)

        /**
         * 計算字串以 UTF-8 編碼的大小
         *
         * @return 位元組數
         */
        private fun String.byteCount() = toByteArray().size
    }
}
