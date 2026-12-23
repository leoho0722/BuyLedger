package com.leoho.buyledger.buildlogic

import java.io.File

/**
 * Swift Export 產生的 Swift 介面
 *
 * @property modules 各 Swift 模組的公開宣告，依模組名稱排序
 */
internal class SwiftInterface(private val modules: Map<String, List<String>>) {

    /** 介面摘要；每個 Swift 模組一段，套件的模組只列出型別名稱。iOS 的 `SharedBridgeInterfaceTests` 也讀這個格式 */
    val summary: String
        get() = buildString {
            appendLine("# Swift 看得到的介面，由 ./gradlew :bridge:updateSwiftInterface 產生，不要手動修改")
            modules.forEach { (module, declarations) ->
                appendLine()
                appendLine("## $module")
                appendLine()
                val lines = if (module in librariesUsedByPublicApi) SwiftDeclarations.typeNames(declarations) else declarations
                lines.forEach(::appendLine)
            }
        }

    /** 不符合 Swift 介面規則的宣告，每個一則說明 */
    fun violations(): List<String> = modules.flatMap { (module, declarations) ->
        when {
            module in librariesUsedByPublicApi -> emptyList()
            module == FORMULA_MODULE -> listOf("$module：公式不對 Swift 公開，改由 :bridge 提供入口")
            !module.startsWith(MODULE_PREFIX) ->
                listOf("$module：公開介面提到了這個套件的型別，或共用模組沒有以 $MODULE_PREFIX 開頭命名")
            else -> declarations.flatMap { declaration ->
                forbiddenTypes
                    .filter { (pattern, _) -> pattern.containsMatchIn(declaration) }
                    .map { (_, reason) -> "$module：$reason：${declaration.trim()}" }
            }
        }
    }

    companion object {

        /** 共用模組產生的 Swift 模組名稱開頭 */
        const val MODULE_PREFIX = "BuyLedgerShared"

        /** `:domain` 的 Swift 模組；公開介面提到它的型別時才會產生 */
        private const val FORMULA_MODULE = "BuyLedgerSharedDomain"

        /** Swift Export 自己的支援模組，不隨我們的公開介面改變 */
        private val runtimeModules = setOf(
            "ExportedKotlinPackages",
            "KotlinCoroutineSupport",
            "KotlinRuntimeSupport",
        )

        /** 公開介面可以提到的套件：標準函式庫 (例如 `Clock`) 與 coroutines (例如 `Flow`) */
        private val librariesUsedByPublicApi = setOf("KotlinStdlib", "OrgJetbrainsKotlinxKotlinxCoroutinesCore")

        /** 不可出現在共用模組公開介面的型別，以及違反時的說明 */
        private val forbiddenTypes = listOf(
            Regex("""\bBigDecimal\b""") to "金額要以字串交給 Swift，不可使用 BigDecimal",
            Regex("""\bKotlin(Typed)?(Mutable)?(State|Shared)Flow\b|\.(Mutable)?(State|Shared)Flow\b""") to
                "不可使用 StateFlow 或 SharedFlow",
            Regex("""\bany KotlinRuntimeSupport\._KotlinBridgeable\b""") to "泛型或 Any 到 Swift 會失去型別",
            Regex("""\bkotlin\.\w*Array\b""") to "不可使用 Kotlin 陣列，清單用 List，檔案改傳路徑",
        )

        /**
         * 讀取產生的 Swift package
         *
         * @param sourcesDirectory 每個 Swift 模組各一個子目錄的 `Sources`
         */
        fun read(sourcesDirectory: File): SwiftInterface {
            val modules = sourcesDirectory.listFiles(File::isDirectory).orEmpty()
                .filterNot { it.name in runtimeModules }
                .associate { directory -> directory.name to swiftFiles(directory) }
                .filterValues { it.isNotEmpty() }
                .mapValues { (_, files) -> files.flatMap { SwiftDeclarations.extract(it.readText()) } }
            check(MODULE_PREFIX in modules) { "$sourcesDirectory 沒有 $MODULE_PREFIX 模組" }
            return SwiftInterface(modules.toSortedMap())
        }

        /** [directory] 裡的 Swift 檔；只有 C 標頭的接合模組沒有 Swift 檔 */
        private fun swiftFiles(directory: File): List<File> =
            directory.walk().filter { it.extension == "swift" }.sortedBy(File::getPath).toList()
    }
}
