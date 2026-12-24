package com.leoho.buyledger.buildlogic

import kotlin.test.Test
import kotlin.test.assertEquals

/** 把 Kotlin 原始碼切成詞的單元測試 */
class KotlinLexerTest {

    /** 驗證字串、字元與註解裡的文字不會被當成程式碼 */
    @Test
    fun tokens_字串與註解包含符號_不切開() {
        // Given
        val source = """
            val a = "fun \" { ${'$'}{list.map { "}" }} (" // class Hidden
            val b = '"' /* 外層 /* 內層 */ val hidden */
            val c = ${"\"\"\""}{ "引號" }${"\"\"\""}" + `名稱 有空格`
        """.trimIndent()

        // When
        val texts = KotlinLexer(source).tokens().map { it.text }

        // Then
        val expected = listOf(
            "val", "a", "=", "\"fun \\\" { \${list.map { \"}\" }} (\"",
            "val", "b", "=", "'\"'",
            "val", "c", "=", "\"\"\"{ \"引號\" }\"\"\"\"", "+", "`名稱 有空格`",
        )
        assertEquals(expected, texts)
    }

    /** 驗證 KDoc 是一個詞，之後的詞仍有正確的行號與縮排 */
    @Test
    fun tokens_跨行的KDoc_後面的位置正確() {
        // Given
        val source = "/**\n * 說明\n */\n    fun a() = { b -> 1 }"

        // When
        val tokens = KotlinLexer(source).tokens()

        // Then
        assertEquals(KotlinToken(KotlinToken.Kind.KDOC, "/**\n * 說明\n */", 1, 0, isFirstInLine = true), tokens[0])
        assertEquals(KotlinToken(KotlinToken.Kind.WORD, "fun", 4, 4, isFirstInLine = true), tokens[1])
        assertEquals(KotlinToken(KotlinToken.Kind.WORD, "a", 4, 8, isFirstInLine = false), tokens[2])
        assertEquals(KotlinToken(KotlinToken.Kind.SYMBOL, "->", 4, 18, isFirstInLine = false), tokens[8])
    }

    /** 驗證空的區塊註解與一般註解不是 KDoc */
    @Test
    fun tokens_一般註解_略過() {
        assertEquals(emptyList(), KotlinLexer("/**/ /* 說明 */ // 說明").tokens())
    }
}
