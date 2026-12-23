package com.leoho.buyledger.shared.parity

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject

/**
 * 內嵌在測試裡的一份對照檔，由 `generateParityFixtures` 產生的程式碼建立
 *
 * @property subject 主題，例如 `order-summary`
 * @param byteCount 原檔的位元組數，確認接回的內容沒有缺漏
 * @param chunks 依序切開的內容
 */
internal class ParityFixture(
    val subject: String,
    private val byteCount: Int,
    private val chunks: List<String>,
) {

    /** 對照檔的案例 */
    val cases: List<ParityCase> by lazy {
        val text = chunks.joinToString("")
        check(text.encodeToByteArray().size == byteCount) { "$subject 的內容和原檔的長度不同" }

        val document = Json.decodeFromString<Document>(text)
        check(document.formatVersion == FORMAT_VERSION) { "$subject 的格式版本是 ${document.formatVersion}" }
        check(document.subject == subject) { "$subject 的內容是 ${document.subject}" }
        document.cases
    }

    /** 對照檔的最外層 */
    @Serializable
    private class Document(val formatVersion: Int, val subject: String, val cases: List<ParityCase>)

    private companion object {

        /** 這份程式讀得懂的格式版本，規則見 `fixtures/parity/README.md` */
        const val FORMAT_VERSION = 1
    }
}

/**
 * 對照檔的一個案例
 *
 * @property name 案例名稱
 * @property input 公式的輸入
 * @property expected Swift 算出的結果
 */
@Serializable
internal class ParityCase(val name: String, val input: JsonObject, val expected: JsonObject)
