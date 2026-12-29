package com.leoho.buyledger.buildlogic

import java.io.File
import kotlin.io.path.createTempDirectory
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

/** Swift 介面規則與摘要的單元測試 */
class SwiftInterfaceTest {

    /** 代替產生的 `Sources` 的暫存目錄 */
    private val sourcesDirectory: File = createTempDirectory("swift-interface").toFile()

    /** 刪除暫存目錄 [sourcesDirectory] */
    @AfterTest
    fun deleteSources() {
        sourcesDirectory.deleteRecursively()
    }

    /** 驗證摘要依模組名稱分段，支援模組不列入 */
    @Test
    fun summary_多個模組_依名稱分段() {
        // Given
        writeModule("BuyLedgerSharedData", "public func load() -> Swift.String {\n}")
        writeModule("BuyLedgerShared", "public func start() -> Swift.Bool {\n}")
        writeModule("KotlinRuntimeSupport", "public func support() {\n}")

        // When
        val summary = SwiftInterface.read(sourcesDirectory).summary

        // Then
        assertEquals(
            listOf(
                "## BuyLedgerShared",
                "public func start() -> Swift.Bool",
                "## BuyLedgerSharedData",
                "public func load() -> Swift.String",
            ),
            summary.lines().drop(1).filter(String::isNotEmpty),
        )
    }

    /** 驗證套件的模組只列出型別名稱，不列成員與產生器自己的型別 */
    @Test
    fun summary_套件的模組_只列出型別名稱() {
        // Given
        val source = """
            public final class _ExportedKotlinPackages_kotlin_time_Clock_System: KotlinRuntime.KotlinBase {
            }
            extension ExportedKotlinPackages.kotlin.time {
                public protocol Clock: KotlinRuntime.KotlinBase {
                    func now() -> ExportedKotlinPackages.kotlin.time.Instant
                }
                public protocol _Clock {
                }
                public final class Duration: KotlinRuntime.KotlinBase {
                    public final class Companion: KotlinRuntime.KotlinBase {
                        public func parse(value: Swift.String) -> ExportedKotlinPackages.kotlin.time.Duration {
                        }
                    }
                }
            }
            extension ExportedKotlinPackages.kotlin.time.Clock {
                public typealias System = KotlinStdlib._ExportedKotlinPackages_kotlin_time_Clock_System
                public typealias _Clock_SealedType = KotlinStdlib._ExportedKotlinPackages_kotlin_time_Clock_SealedType
                public func now() -> ExportedKotlinPackages.kotlin.time.Instant {
                }
            }
        """.trimIndent()
        writeModule("BuyLedgerShared", "public func start() {\n}")
        writeModule("KotlinStdlib", source)

        // When
        val summary = SwiftInterface.read(sourcesDirectory).summary

        // Then
        assertEquals(
            listOf(
                "kotlin.time.Clock",
                "kotlin.time.Clock.System",
                "kotlin.time.Duration",
                "kotlin.time.Duration.Companion",
            ),
            summary.substringAfter("## KotlinStdlib").lines().filter(String::isNotEmpty),
        )
    }

    // spectra-scenario: kmp-shared-module / A bridge declaration exposes a decimal type
    /** 驗證任何共用模組提到 `BigDecimal` 時指出模組與宣告 */
    @Test
    fun violations_公開宣告使用十進位型別_指出模組與宣告() {
        // Given
        writeModule("BuyLedgerShared", "public func total() -> Packages.bignum.decimal.BigDecimal {\n}")
        writeModule(
            "BuyLedgerSharedCoreModel",
            "public final class Money {\n    public var amount: Packages.bignum.decimal.BigDecimal {\n        get\n    }\n}",
        )

        // When
        val violations = SwiftInterface.read(sourcesDirectory).violations()

        // Then
        val reason = "金額要以字串交給 Swift，不可使用 BigDecimal"
        assertEquals(
            listOf(
                "BuyLedgerShared：$reason：public func total() -> Packages.bignum.decimal.BigDecimal",
                "BuyLedgerSharedCoreModel：$reason：public var amount: Packages.bignum.decimal.BigDecimal { get }",
            ),
            violations,
        )
    }

    // spectra-scenario: kmp-shared-module / A declaration exposes a Kotlin array or a shared flow
    // spectra-scenario: swift-export-interop / Exposing a generic store
    /** 驗證 `StateFlow`、`SharedFlow` 與失去型別的泛型列為違規；`Flow` 與列舉的遵循宣告不算 */
    @Test
    fun violations_狀態流與泛型_列為違規() {
        // Given
        val source = """
            public func state() -> any KotlinCoroutineSupport.KotlinTypedStateFlow<Swift.String> {
            }
            public func events() -> any KotlinCoroutineSupport.KotlinTypedSharedFlow<Swift.String> {
            }
            public func updates() -> any KotlinCoroutineSupport.KotlinTypedFlow<Swift.String> {
            }
            public func echo(
                value: (any KotlinRuntimeSupport._KotlinBridgeable)?
            ) {
            }
            public enum Result: KotlinRuntimeSupport._KotlinBridgeable {
                case STARTED
            }
        """.trimIndent()
        writeModule("BuyLedgerShared", source)

        // When
        val violations = SwiftInterface.read(sourcesDirectory).violations()

        // Then
        assertEquals(
            listOf(
                "BuyLedgerShared：不可使用 StateFlow 或 SharedFlow：" +
                    "public func state() -> any KotlinCoroutineSupport.KotlinTypedStateFlow<Swift.String>",
                "BuyLedgerShared：不可使用 StateFlow 或 SharedFlow：" +
                    "public func events() -> any KotlinCoroutineSupport.KotlinTypedSharedFlow<Swift.String>",
                "BuyLedgerShared：泛型或 Any 到 Swift 會失去型別：public func echo(value: (any KotlinRuntimeSupport._KotlinBridgeable)?)",
            ),
            violations,
        )
    }

    // spectra-scenario: kmp-shared-module / A declaration exposes a Kotlin array or a shared flow
    /** 驗證 Kotlin 陣列列為違規；Swift 的陣列不算 */
    @Test
    fun violations_Kotlin陣列_列為違規() {
        // Given
        val source = """
            public func photo() -> ExportedKotlinPackages.kotlin.ByteArray {
            }
            public func names() -> [Swift.String] {
            }
        """.trimIndent()
        writeModule("BuyLedgerShared", source)

        // When
        val violations = SwiftInterface.read(sourcesDirectory).violations()

        // Then
        assertEquals(
            listOf(
                "BuyLedgerShared：不可使用 Kotlin 陣列，清單用 List，檔案改傳路徑：" +
                    "public func photo() -> ExportedKotlinPackages.kotlin.ByteArray",
            ),
            violations,
        )
    }

    // spectra-scenario: kmp-shared-module / A declaration exposes a collection of enum values
    /** 驗證以列舉為元素的清單、集合、`Map` 與 `Flow` 列為違規，不論列舉宣告在哪個模組或巢狀在哪個型別 */
    @Test
    fun violations_元素是列舉_列為違規() {
        // Given
        val model = """
            extension ExportedKotlinPackages.sample {
                public enum Status: KotlinRuntimeSupport._KotlinBridgeable {
                    case OPEN
                }
                public final class Order: KotlinRuntime.KotlinBase {
                    public enum Kind: KotlinRuntimeSupport._KotlinBridgeable {
                        case NEW
                    }
                }
            }
            public enum _ExportedKotlinPackages_sample_Result_Code: KotlinRuntimeSupport._KotlinBridgeable {
                case OK
            }
            extension ExportedKotlinPackages.sample.Result {
                public typealias Code = BuyLedgerSharedCoreModel._ExportedKotlinPackages_sample_Result_Code
            }
        """.trimIndent()
        val declarations = listOf(
            "public func list() -> [ExportedKotlinPackages.sample.Status]",
            "public func set() -> Swift.Set<ExportedKotlinPackages.sample.Order.Kind>",
            "public func map() -> [Swift.String: ExportedKotlinPackages.sample.Status]",
            "public func nested(value: [Swift.String: [ExportedKotlinPackages.sample.Result.Code]])",
            "public func flow() -> any KotlinCoroutineSupport.KotlinTypedFlow<ExportedKotlinPackages.sample.Status>",
        )
        writeModule("BuyLedgerSharedCoreModel", model)
        writeModule("BuyLedgerShared", declarations.joinToString("\n") { "$it {\n}" })

        // When
        val violations = SwiftInterface.read(sourcesDirectory).violations()

        // Then
        val reason = "清單、集合或 Flow 的元素不可以是列舉，Swift 讀取時 App 會終止；改放包住它的資料類別"
        assertEquals(declarations.map { "BuyLedgerShared：$reason：$it" }, violations)
    }

    // spectra-scenario: kmp-shared-module / A declaration exposes a collection of enum values
    /** 驗證單一的列舉、包住列舉的資料類別清單，以及名稱相近的型別都不算違規 */
    @Test
    fun violations_元素不是列舉_沒有違規() {
        // Given
        val source = """
            extension ExportedKotlinPackages.sample {
                public enum Status: KotlinRuntimeSupport._KotlinBridgeable {
                    case OPEN
                }
                public final class StatusOption: KotlinRuntime.KotlinBase {
                    public var status: ExportedKotlinPackages.sample.Status {
                        get {
                        }
                    }
                }
            }
            public func select(names: [Swift.String], status: ExportedKotlinPackages.sample.Status) {
            }
            public func options() -> [ExportedKotlinPackages.sample.StatusOption] {
            }
        """.trimIndent()
        writeModule("BuyLedgerShared", source)

        // When
        val violations = SwiftInterface.read(sourcesDirectory).violations()

        // Then
        assertEquals(emptyList(), violations)
    }

    // spectra-scenario: kmp-shared-module / A bridge declaration exposes a third-party type
    /** 驗證第三方套件因為公開介面提到它而產生模組時列為違規，標準函式庫與 coroutines 例外 */
    @Test
    fun violations_產生了第三方套件的模組_列為違規() {
        // Given
        writeModule("BuyLedgerShared", "public func start() {\n}")
        writeModule("KotlinStdlib", "public func echo() -> any KotlinRuntimeSupport._KotlinBridgeable {\n}")
        writeModule("OrgJetbrainsKotlinxKotlinxCoroutinesCore", "public protocol Flow {\n}")
        writeModule("OrgKoinCore", "public final class Koin {\n}")

        // When
        val violations = SwiftInterface.read(sourcesDirectory).violations()

        // Then
        assertEquals(
            listOf("OrgKoinCore：公開介面提到了這個套件的型別，或共用模組沒有以 BuyLedgerShared 開頭命名"),
            violations,
        )
    }

    // spectra-scenario: kmp-shared-module / The Swift interface after adding the domain module
    /** 驗證公式模組出現在 Swift 介面時列為違規，即使名稱符合共用模組的開頭 */
    @Test
    fun violations_產生了公式模組_列為違規() {
        // Given
        writeModule("BuyLedgerShared", "public func start() {\n}")
        writeModule("BuyLedgerSharedDomain", "public final class OrderSummary {\n}")

        // When
        val violations = SwiftInterface.read(sourcesDirectory).violations()

        // Then
        assertEquals(listOf("BuyLedgerSharedDomain：公式不對 Swift 公開，改由 :bridge 提供入口"), violations)
    }

    /** 驗證目錄裡沒有 `BuyLedgerShared` 時直接失敗，不會把空的介面當成通過 */
    @Test
    fun read_沒有主要模組_失敗() {
        assertFailsWith<IllegalStateException> { SwiftInterface.read(sourcesDirectory) }
    }

    /**
     * 建立一個 Swift 模組的原始碼
     *
     * @param name 模組名稱，同時用作子目錄名稱與檔名
     * @param source Swift 原始碼
     */
    private fun writeModule(name: String, source: String) {
        sourcesDirectory
            .resolve(name)
            .apply { mkdirs() }
            .resolve("$name.swift")
            .writeText(source)
    }
}
