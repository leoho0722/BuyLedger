package com.leoho.buyledger.buildlogic

import java.io.File

/**
 * Swift Export 產生的 Swift 介面
 *
 * @property modules 各 Swift 模組的公開宣告，依模組名稱排序
 */
internal class SwiftInterface(private val modules: Map<String, SwiftDeclarations>) {

    /** 介面摘要；每個 Swift 模組一段，套件的模組只列出型別名稱。iOS 的 `SharedBridgeInterfaceTests` 也讀這個格式 */
    val summary: String
        get() = buildString {
            appendLine("# Swift 看得到的介面，由 ./gradlew :bridge:updateSwiftInterface 產生，不要手動修改")
            modules.forEach { (module, declarations) ->
                appendLine()
                appendLine("## $module")
                appendLine()
                val lines = if (module in librariesUsedByPublicApi) {
                    declarations.typeNames()
                } else {
                    declarations.lines
                }
                lines.forEach(::appendLine)
            }
        }

    /**
     * 找出不符合 Swift 介面規則的宣告
     *
     * 公開介面可以提到的套件不檢查；公式模組與名稱不是以 [MODULE_PREFIX] 開頭的模組，出現就算違規
     *
     * @return 每個違規一則說明；沒有違規時是空清單
     */
    fun violations(): List<String> {
        val enums = modules.values.flatMap { it.enumNames() }.toSet()
        return modules.flatMap { (module, declarations) ->
            when {
                module in librariesUsedByPublicApi -> emptyList()

                module == FORMULA_MODULE -> listOf("$module：公式不對 Swift 公開，改由 :bridge 提供入口")

                !module.startsWith(MODULE_PREFIX) ->
                    listOf("$module：公開介面提到了這個套件的型別，或共用模組沒有以 $MODULE_PREFIX 開頭命名")

                else -> declarations.lines.flatMap { declaration ->
                    reasons(declaration, enums).map { reason -> "$module：$reason：${declaration.trim()}" }
                }
            }
        }
    }

    /**
     * 找出一個宣告違反的規則
     *
     * @param declaration 合併成一行的宣告
     * @param enums 所有模組的列舉名稱
     * @return 每條違反的規則一則說明；沒有違反時是空清單
     */
    private fun reasons(declaration: String, enums: Set<String>): List<String> {
        val forbidden = forbiddenTypes.filter { (pattern, _) -> pattern.containsMatchIn(declaration) }.map { it.second }
        val hasEnumElement = containerElements
            .findAll(declaration)
            .flatMap { typeName.findAll(it.value) }
            .any { it.value.removePrefix("ExportedKotlinPackages.") in enums }
        return if (hasEnumElement) forbidden + ENUM_ELEMENT_REASON else forbidden
    }

    /** 模組名稱與型別的規則，以及讀取產生的 Swift package */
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

        /** 清單、`Map`、`Set` 或 `Flow` 的元素；巢狀時符合最內層 */
        private val containerElements = Regex("""\[[^\[\]]+]|\b(?:Set|KotlinTyped\w*Flow)<[^<>]+>""")

        /** 一個型別的完整名稱 */
        private val typeName = Regex("""[\w.]+""")

        /** 列舉作為元素時的說明；轉型在執行時才失敗，編譯不會發現 */
        private const val ENUM_ELEMENT_REASON = "清單、集合或 Flow 的元素不可以是列舉，Swift 讀取時 App 會終止；改放包住它的資料類別"

        /**
         * 讀取產生的 Swift package
         *
         * 支援模組與沒有 Swift 檔的模組不列入
         *
         * @param sourcesDirectory 每個 Swift 模組各一個子目錄的 `Sources`
         * @return 各模組的公開宣告，依模組名稱排序
         * @throws IllegalStateException 沒有名為 [MODULE_PREFIX] 的模組，或 [SwiftDeclarations.extract] 失敗時
         */
        fun read(sourcesDirectory: File): SwiftInterface {
            val modules = sourcesDirectory
                .listFiles(File::isDirectory)
                .orEmpty()
                .filterNot { it.name in runtimeModules }
                .associate { directory -> directory.name to swiftFiles(directory) }
                .filterValues { it.isNotEmpty() }
                .mapValues { (_, files) ->
                    SwiftDeclarations(files.flatMap { SwiftDeclarations.extract(it.readText()).lines })
                }
            check(MODULE_PREFIX in modules) { "$sourcesDirectory 沒有 $MODULE_PREFIX 模組" }
            return SwiftInterface(modules.toSortedMap())
        }

        /**
         * 列出 [directory] 裡的 Swift 檔；只有 C 標頭的接合模組沒有 Swift 檔
         *
         * @param directory 一個 Swift 模組的原始碼目錄
         * @return 任何一層的 `.swift` 檔，依路徑排序；沒有時是空清單
         */
        private fun swiftFiles(directory: File): List<File> = directory
            .walk()
            .filter { it.extension == "swift" }
            .sortedBy(File::getPath)
            .toList()
    }
}
