package com.leoho.buyledger.buildlogic

import org.gradle.api.DefaultTask
import org.gradle.api.GradleException
import org.gradle.api.file.ConfigurableFileCollection
import org.gradle.api.file.DirectoryProperty
import org.gradle.api.tasks.InputFiles
import org.gradle.api.tasks.Internal
import org.gradle.api.tasks.PathSensitive
import org.gradle.api.tasks.PathSensitivity
import org.gradle.api.tasks.TaskAction
import org.gradle.work.DisableCachingByDefault

/** 檢查每個 Kotlin 宣告都有 KDoc，以及參數、屬性與回傳值的標籤 */
@DisableCachingByDefault(because = "只讀取原始碼，沒有輸出")
abstract class CheckKDoc : DefaultTask() {

    /** 要檢查的 Kotlin 原始碼，包含測試 */
    @get:InputFiles
    @get:PathSensitive(PathSensitivity.RELATIVE)
    abstract val sources: ConfigurableFileCollection

    /** [sources] 的路徑以它為起點 */
    @get:Internal
    abstract val rootDirectory: DirectoryProperty

    /**
     * 執行檢查
     *
     * @throws GradleException 有宣告沒有寫完整的 KDoc 時，訊息列出每個缺漏；沒有找到任何原始碼時也會丟出
     */
    @TaskAction
    fun check() {
        val root = rootDirectory.get().asFile
        val contents = sources.files.associate { it.relativeTo(root).invariantSeparatorsPath to it.readText() }
        if (contents.isEmpty()) throw GradleException("沒有找到要檢查的 Kotlin 原始碼，請確認 checkKDoc 的 sources")
        val violations = violations(contents)
        if (violations.isNotEmpty()) {
            throw GradleException(
                violations.joinToString("\n", prefix = "KDoc 沒有寫完整 (規則見 shared/CLAUDE.md)：\n") { "- $it" },
            )
        }
    }

    /** 每個宣告都要有 KDoc，並以標籤說明參數、屬性與回傳值；規則見 `shared/CLAUDE.md` */
    companion object {

        /** 說明回傳值的標籤 */
        private const val RETURN_TAG = "@return"

        /** 要和宣告逐項比對的標籤 */
        private val comparedTags = listOf("@param ", "@property ", RETURN_TAG)

        /** 不必說明回傳值的型別 */
        private val typesWithoutValue = setOf("Unit", "Nothing", "kotlin.Unit", "kotlin.Nothing")

        /**
         * 找出沒有寫完整的 KDoc
         *
         * 以運算式當本體、又沒有寫回傳型別的函式無法判斷有沒有回傳值，不會指出缺少 `@return`
         *
         * @param sources 相對於 `shared/` 的路徑與檔案內容
         * @return 每個缺漏一則說明，包含檔案、行號與名稱；沒有缺漏時是空清單
         * @throws IllegalStateException 遇到看不懂的原始碼時
         */
        internal fun violations(sources: Map<String, String>): List<String> =
            sources.toSortedMap().flatMap { (path, content) ->
                val declarations = runCatching { KotlinDeclarations.extract(content) }
                    .getOrElse { throw IllegalStateException("$path 無法檢查：${it.message}", it) }
                declarations.flatMap { declaration ->
                    problems(declaration).map { "$path:${declaration.line} ${declaration.name} $it" }
                }
            }

        /**
         * 找出一個宣告的缺漏
         *
         * @param declaration 要檢查的宣告
         * @return 缺少、多餘或只有標籤沒有文字的內容；沒有 KDoc 時只有一則，不另外列出標籤
         */
        private fun problems(declaration: KotlinDeclaration): List<String> {
            val documentation = KDocText.parse(declaration.documentation ?: return listOf("缺少 KDoc"))
            val written = documentation.tags
                .map { it.label }
                .filter { label -> comparedTags.any(label::startsWith) }
                .toSet()

            val (documented, undocumented) = declaration.parameters.partition { it.hasDocumentation }
            val required = buildList {
                addAll(undocumented.map(::tagFor))
                addAll(declaration.typeParameters.map { "@param $it" })
                if (declaration.returnType != null && declaration.returnType !in typesWithoutValue) add(RETURN_TAG)
            }
            val optional = buildSet {
                addAll(documented.map(::tagFor))
                if (declaration.isReturnTypeInferred) add(RETURN_TAG)
            }
            return buildList {
                if (documentation.summary.isBlank()) add("缺少說明")
                addAll((required - written).map { "缺少 $it" })
                addAll((written - required.toSet() - optional).map { "多了 $it" })
                addAll(documentation.tags.filter { it.description.isBlank() }.map { "${it.label} 沒有說明" })
            }
        }

        /**
         * 說明一個參數要用的標籤
         *
         * @param parameter 函式或主要建構式的參數
         * @return 屬性是 `@property`，其他是 `@param`
         */
        private fun tagFor(parameter: KotlinDeclaration.Parameter): String =
            if (parameter.isProperty) "@property ${parameter.name}" else "@param ${parameter.name}"
    }
}
