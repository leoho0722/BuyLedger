package com.leoho.buyledger.buildlogic

import java.io.File
import kotlin.io.path.createTempDirectory
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

/** Swift 介面規則與摘要的單元測試 */
class SwiftInterfaceTest {

    private val sourcesDirectory: File = createTempDirectory("swift-interface").toFile()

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
            listOf("## BuyLedgerShared", "public func start() -> Swift.Bool", "## BuyLedgerSharedData", "public func load() -> Swift.String"),
            summary.lines().drop(1).filter(String::isNotEmpty),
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

    /** 驗證 `StateFlow` 與失去型別的泛型列為違規；`Flow` 與列舉的遵循宣告不算 */
    @Test
    fun violations_狀態流與泛型_列為違規() {
        // Given
        val source = """
            public func state() -> any KotlinCoroutineSupport.KotlinTypedStateFlow<Swift.String> {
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
                "BuyLedgerShared：不可使用 StateFlow：public func state() -> any KotlinCoroutineSupport.KotlinTypedStateFlow<Swift.String>",
                "BuyLedgerShared：泛型或 Any 到 Swift 會失去型別：public func echo(value: (any KotlinRuntimeSupport._KotlinBridgeable)?)",
            ),
            violations,
        )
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

    /** 驗證目錄裡沒有 `BuyLedgerShared` 時直接失敗，不會把空的介面當成通過 */
    @Test
    fun read_沒有主要模組_失敗() {
        assertFailsWith<IllegalStateException> { SwiftInterface.read(sourcesDirectory) }
    }

    /** 建立一個 Swift 模組的原始碼 */
    private fun writeModule(name: String, source: String) {
        sourcesDirectory.resolve(name).apply { mkdirs() }.resolve("$name.swift").writeText(source)
    }
}
