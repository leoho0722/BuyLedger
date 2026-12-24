package com.leoho.buyledger.buildlogic

import kotlin.test.Test
import kotlin.test.assertContains
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

/** KDoc 是否寫完整的單元測試 */
class KDocCoverageTest {

    /** 驗證各種宣告都寫完整時沒有缺漏，函式本體與匿名物件裡的宣告不必寫 */
    @Test
    fun violations_各種宣告都寫完整_沒有缺漏() {
        // Given
        val source = """
            @file:OptIn(ExperimentalUuidApi::class)

            package sample

            import kotlin.uuid.ExperimentalUuidApi

            /** 別名 */
            typealias Names = List<String>

            /**
             * 盒子
             *
             * @param T 內容的型別
             * @property value 內容
             * @param limit 上限
             */
            @Serializable
            public data class Box<out T : Any> @PublishedApi internal constructor(
                val value: T,
                /** 標籤 */
                val label: String = "a, b",
                limit: Map<String, Int> = emptyMap(),
            ) : Shape({ 1 }), Named {

                /** 名稱 */
                override val name: String
                    get() {
                        val local = label
                        return local
                    }

                /** 數量 */
                var count = 0
                    private set

                init {
                    val local = 1
                }

                /**
                 * 從 [text] 建立
                 *
                 * @param text 文字
                 */
                constructor(text: String) : this(value = text, limit = emptyMap())

                /** 固定的盒子 */
                companion object {

                    /** 上限 */
                    const val LIMIT = 1
                }
            }

            /**
             * 類別
             *
             * @property rawValue 儲存的值
             */
            enum class Kind(val rawValue: String) {

                /** 第一種 */
                @SerialName("first")
                FIRST("first"),

                /** 第二種 */
                SECOND("second") {
                    /** 說明 */
                    override fun describe() = Unit
                },
                ;

                /** 說明 */
                open fun describe() = Unit
            }

            /** 動作 */
            fun interface Action {

                /** 執行 */
                fun run()
            }

            /**
             * 轉換
             *
             * @param T 輸入的型別
             * @param R 輸出的型別
             * @param transform 轉換的方法
             * @return 轉換後的清單
             */
            inline fun <T, reified R> List<T>.convert(noinline transform: (T) -> R): List<R> {
                fun local(value: Int) = value
                return map(transform)
            }

            /**
             * 第一個名稱
             *
             * @return 沒有名稱時是 `null`
             */
            fun Names.firstName() = firstOrNull()

            /** 匿名物件 */
            private val anonymous = object : Action {
                override fun run() = Unit
            }

            /** 長度 */
            val String.size get() = length
        """.trimIndent()

        // When / Then
        assertEquals(emptyList(), KDocCoverage.violations(mapOf("a/A.kt" to source)))
    }

    /** 驗證沒有 KDoc 的宣告都會指出檔案、行號與名稱，包含私有的宣告與測試 */
    @Test
    fun violations_沒有KDoc_指出每個宣告() {
        // Given
        val source = """
            package sample

            class Outer(val value: Int) {
                private val hidden = 1
                private companion object {
                    const val LIMIT = 1
                }
                // 一般註解
                enum class Kind { FIRST, SECOND; fun isFirst(): Boolean = this == FIRST }
                constructor() : this(1)
            }

            @Test
            fun `有空格 的測試`() = runTest { }

            private fun List<Outer>.total(): Int = 0
            private typealias Name = String
        """.trimIndent()

        // When
        val violations = KDocCoverage.violations(mapOf("a/src/commonTest/A.kt" to source))

        // Then
        val expected = listOf(
            "3 Outer", "4 Outer.hidden", "5 Outer.Companion", "6 Outer.Companion.LIMIT", "9 Outer.Kind",
            "9 Outer.Kind.FIRST", "9 Outer.Kind.SECOND", "9 Outer.Kind.isFirst", "10 Outer.constructor",
            "14 `有空格 的測試`", "16 total", "17 Name",
        )
        assertEquals(expected.map { "a/src/commonTest/A.kt:$it 缺少 KDoc" }, violations)
    }

    /** 驗證缺少的標籤，以及說明了不存在的參數或回傳值時都會指出 */
    @Test
    fun violations_標籤和宣告不符_指出缺少與多餘的標籤() {
        // Given
        val source = """
            /**
             * 盒子
             *
             * @param value 內容
             */
            class Box<T>(private val value: T, limit: Int)

            /** 取得 [name] 的內容，格式是 `@param text` */
            fun find(name: String): String? = null

            /**
             * 儲存
             *
             * @param old 已經改名的參數
             * @param name 名稱
             * @return 沒有回傳值
             */
            fun save(name: String): Unit = Unit
        """.trimIndent()

        // When
        val violations = KDocCoverage.violations(mapOf("B.kt" to source))

        // Then
        val expected = listOf(
            "B.kt:6 Box 缺少 @property value",
            "B.kt:6 Box 缺少 @param limit",
            "B.kt:6 Box 缺少 @param T",
            "B.kt:6 Box 多了 @param value",
            "B.kt:9 find 缺少 @param name",
            "B.kt:9 find 缺少 @return",
            "B.kt:18 save 多了 @param old",
            "B.kt:18 save 多了 @return",
        )
        assertEquals(expected, violations)
    }

    /** 驗證看不懂的原始碼會中止檢查並指出檔案，不會當成沒有缺漏 */
    @Test
    fun violations_看不懂的宣告_中止並指出檔案() {
        // When
        val error = assertFailsWith<IllegalStateException> {
            KDocCoverage.violations(mapOf("C.kt" to "/** 說明 */\nrecord Point(val x: Int)"))
        }

        // Then
        assertContains(error.message.orEmpty(), "C.kt")
        assertContains(error.message.orEmpty(), "第 2 行")
    }
}
