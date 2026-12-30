package com.leoho.buyledger.buildlogic

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

/** 取出 Swift 公開宣告的單元測試，輸入取自 Swift Export 實際產生的格式 */
class SwiftDeclarationsTest {

    /** 驗證函式只留簽名，跨行的參數合併成一行 */
    @Test
    fun extract_函式_只留簽名() {
        // Given
        val source = """
            import KotlinRuntime
            /// 說明文字 { 不成對的大括號
            public func normalize(
                value: Swift.String
            ) -> Swift.String? {
                return { switch call("}") { case nil: .none; case let res?: res } }()
            }
            public typealias Clock = Packages.Clock
        """.trimIndent()

        // When
        val declarations = SwiftDeclarations.extract(source).lines

        // Then
        assertEquals(
            listOf(
                "public func normalize(value: Swift.String) -> Swift.String?",
                "public typealias Clock = Packages.Clock",
            ),
            declarations,
        )
    }

    /** 驗證型別的成員保留巢狀結構，`package` 成員與接合程式碼不列入 */
    @Test
    fun extract_類別_保留公開成員() {
        // Given
        val source = """
            extension Packages.bridge {
                public final class Environment: KotlinRuntime.KotlinBase {
                    public var name: Swift.String {
                        get {
                            return read()
                        }
                        set {
                            write(newValue)
                        }
                    }
                    public var count: Swift.Int32 {
                        get {
                            return 1
                        }
                    }
                    package override init(
                        __externalRCRefUnsafe: Swift.UnsafeMutableRawPointer
                    ) {
                        super.init(__externalRCRefUnsafe: __externalRCRefUnsafe);
                    }
                    public func __externalRCRef() -> Swift.UnsafeMutableRawPointer {
                        return pointer
                    }
                }
            }
        """.trimIndent()

        // When
        val declarations = SwiftDeclarations.extract(source).lines

        // Then
        assertEquals(
            listOf(
                "extension Packages.bridge {",
                "    public final class Environment: KotlinRuntime.KotlinBase {",
                "        public var name: Swift.String { get set }",
                "        public var count: Swift.Int32 { get }",
                "    }",
                "}",
            ),
            declarations,
        )
    }

    /** 驗證 `enum` 的 case 與 `protocol` 的成員沒有寫存取層級也列入 */
    @Test
    fun extract_列舉與協定_列出不帶存取層級的成員() {
        // Given
        val source = """
            public enum Result: Swift.CaseIterable {
                case STARTED
                case FAILED(reason: Swift.String)
            }
            public protocol Writer: KotlinRuntime.KotlinBase {
                var isReady: Swift.Bool {
                    get
                }
                func write(
                    value: Swift.String
                )
            }
        """.trimIndent()

        // When
        val declarations = SwiftDeclarations.extract(source).lines

        // Then
        assertEquals(
            listOf(
                "public enum Result: Swift.CaseIterable {",
                "    case STARTED",
                "    case FAILED(reason: Swift.String)",
                "}",
                "public protocol Writer: KotlinRuntime.KotlinBase {",
                "    var isReady: Swift.Bool { get }",
                "    func write(value: Swift.String)",
                "}",
            ),
            declarations,
        )
    }

    /** 驗證非公開的型別與只有非公開內容的 extension 整段略過 */
    @Test
    fun extract_非公開的宣告_整段略過() {
        // Given
        val source = """
            extension Packages.bridge {
                internal final class Hidden {
                    public func call() {
                    }
                }
            }
            private enum Kind {
                case first
            }
        """.trimIndent()

        // When
        val declarations = SwiftDeclarations.extract(source).lines

        // Then
        assertEquals(emptyList(), declarations)
    }

    /** 驗證棄用訊息裡的網址與不成對的括號不影響後面的宣告 */
    @Test
    fun extract_字串含網址與不成對的括號_後面的宣告都列出() {
        // Given
        val source = """
            @available(*, deprecated, message: "改用 clock，說明見 https://example.com/(a")
            public func oldClock() -> Swift.String {
                return read()
            }
            @available(*, deprecated, message: "改用 \"clock\"：a) {")
            public func leaked() -> Swift.Int32 {
                return 1
            }
        """.trimIndent()

        // When
        val declarations = SwiftDeclarations.extract(source).lines

        // Then
        assertEquals(
            listOf("public func oldClock() -> Swift.String", "public func leaked() -> Swift.Int32"),
            declarations,
        )
    }

    /** 驗證 subscript 也標出可讀或可讀寫 */
    @Test
    fun extract_subscript_標出可讀或可讀寫() {
        // Given
        val source = """
            public protocol List: KotlinRuntime.KotlinBase {
                subscript(index: Swift.Int32) -> Swift.Int32 {
                    get
                }
                subscript(
                    key: Swift.String
                ) -> Swift.Int32 {
                    get
                    set
                }
            }
        """.trimIndent()

        // When
        val declarations = SwiftDeclarations.extract(source).lines

        // Then
        assertEquals(
            listOf(
                "public protocol List: KotlinRuntime.KotlinBase {",
                "    subscript(index: Swift.Int32) -> Swift.Int32 { get }",
                "    subscript(key: Swift.String) -> Swift.Int32 { get set }",
                "}",
            ),
            declarations,
        )
    }

    /** 驗證讀不完整的原始碼直接失敗，不回傳前半段的宣告 */
    @Test
    fun extract_括號或字串沒有結尾_直接失敗() {
        // Given
        val sources = listOf(
            "public func first()\npublic func second(value: Swift.String",
            "public let name = \"沒有結尾",
        )

        // When / Then
        sources.forEach { source ->
            assertFailsWith<IllegalStateException>(source) { SwiftDeclarations.extract(source) }
        }
    }
}
