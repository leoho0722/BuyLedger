package com.leoho.buyledger.buildlogic

import groovy.json.JsonException
import groovy.json.JsonSlurper
import java.io.File

/**
 * `shared/fixtures/` 的一個對照檔
 *
 * @property directory 所在的目錄，例如 `parity`
 * @property subject 主題，例如 `order-summary`
 * @property caseCount 應有的案例數；沒有 Swift 對照的主題才填，`null` 時不檢查
 * @property isSubjectClass `<主題>Parity` 是否為要建立實例的類別；`false` 代表是 `object`
 */
internal data class FixtureFile(
    val directory: String,
    val subject: String,
    val caseCount: Int? = null,
    val isSubjectClass: Boolean = false,
) {

    /** 相對於 `shared/fixtures/` 的路徑，例如 `parity/order-summary.json` */
    val path: String
        get() = "$directory/$subject.json"
}

/**
 * 建立 `shared/fixtures/parity/` 的對照檔清單
 *
 * @param subjects 各對照檔的主題
 * @return 依 [subjects] 順序的對照檔
 */
internal fun parity(vararg subjects: String): List<FixtureFile> = subjects.map { FixtureFile("parity", it) }

/**
 * 建立 `shared/fixtures/platform/` 的平台案例表清單
 *
 * @param subjects 各案例表的主題
 * @return 依 [subjects] 順序的案例表
 */
internal fun platformCases(vararg subjects: String): List<FixtureFile> = subjects.map { FixtureFile("platform", it) }

/**
 * 列出目錄裡的對照檔
 *
 * @param root 對照檔的根目錄
 * @return [root] 底下全部 `.json` 相對於 [root] 的路徑，不論在哪一層，以 `/` 分隔
 */
internal fun fixturePaths(root: File): Set<String> = root
    .walk()
    .filter { it.isFile && it.extension == "json" }
    .map { it.relativeTo(root).invariantSeparatorsPath }
    .toSet()

/**
 * 一個模組的測試使用的對照檔
 *
 * @property verified 由這個模組重算並比對的對照檔
 * @property read 只取用內容的對照檔，由其他模組驗證
 */
internal class ModuleFixtures(val verified: List<FixtureFile> = emptyList(), val read: List<FixtureFile> = emptyList())

/**
 * 對照檔由哪個模組驗證、哪些模組另外讀取，以及哪些不由共用模組驗證
 *
 * @property fixturesByModule 各模組使用的對照檔；每個檔案都要剛好由一個模組驗證，[androidAppFixtures] 列的除外
 * @property androidAppFixtures 由 Android App 的單元測試驗證的案例表
 */
internal class ParityFixtures(
    private val fixturesByModule: Map<String, ModuleFixtures>,
    private val androidAppFixtures: List<FixtureFile> = emptyList(),
) {

    /**
     * 查詢模組使用的對照檔
     *
     * @param module 模組路徑，例如 `:domain`
     * @return 由 [module] 驗證與只讀取的對照檔
     * @throws IllegalArgumentException 模組沒有列在對應表時，會讓建置失敗
     */
    fun fixtures(module: String): ModuleFixtures =
        requireNotNull(fixturesByModule[module]) { "$module 沒有使用對照檔，不需要套用 buyledger.parity-fixtures" }

    /**
     * 比對實際的對照檔與對應表
     *
     * @param paths 相對於 `shared/fixtures/` 的路徑
     * @return 每個問題一則說明，不同目錄的同名對照檔也算問題；沒有問題時是空清單
     */
    fun violations(paths: Set<String>): List<String> {
        val outsidePaths = androidAppFixtures.map { it.path }.toSet()
        val verifiersByPath = fixturesByModule
            .flatMap { (module, fixtures) -> fixtures.verified.map { it.path to module } }
            .groupBy({ it.first }, { it.second })
        val usedPaths =
            verifiersByPath.keys + fixturesByModule.values.flatMap { it.read }.map { it.path } + outsidePaths

        val unverified = (paths - verifiersByPath.keys - outsidePaths).map { "$it 沒有驗證的模組" }
        val missing = (usedPaths - paths).map { "$it 列在對應表，但沒有這個檔案" }
        val repeated = verifiersByPath
            .filterValues { it.size > 1 }
            .map { (path, modules) -> "$path 由多個模組驗證：${modules.joinToString("、")}" }
        val outdated = outsidePaths
            .intersect(verifiersByPath.keys)
            .map { "$it 已由模組驗證，要從不由模組驗證的清單移除" }
        // 產生的程式只以主題命名，同名時後寫的會蓋掉先寫的
        val ambiguous = paths
            .groupBy { it.substringAfterLast("/") }
            .filterValues { it.size > 1 }
            .map { (name, files) -> "$name 在多個目錄同名：${files.sorted().joinToString("、")}" }
        return (unverified + missing + repeated + outdated + ambiguous).sorted()
    }

    /**
     * 比對有填案例數的對照檔
     *
     * @param contents 依相對於 `shared/fixtures/` 的路徑讀出檔案內容，沒有這個檔案時回傳 `null`
     * @return 每個問題一則說明，案例數不同時包含主題、預期與實際的筆數；沒有問題時是空清單
     */
    fun caseCountViolations(contents: (String) -> String?): List<String> = fixturesByModule.values
        .flatMap { it.verified }
        .mapNotNull { fixture ->
            val expected = fixture.caseCount ?: return@mapNotNull null
            // 缺少的檔案由 [violations] 列出
            val json = contents(fixture.path) ?: return@mapNotNull null
            if (json.isBlank()) return@mapNotNull "${fixture.path} 沒有內容"
            val content = try {
                JsonSlurper().parseText(json)
            } catch (_: JsonException) {
                return@mapNotNull "${fixture.path} 不是有效的 JSON"
            } catch (_: IllegalArgumentException) {
                // 過大或格式錯誤的數字不會丟出 JsonException
                return@mapNotNull "${fixture.path} 不是有效的 JSON"
            }
            val cases = (content as? Map<*, *>)?.get("cases") as? List<*>
            when {
                cases == null -> "${fixture.path} 讀不出案例清單"
                cases.size != expected -> "${fixture.subject} 的案例數不符：預期 $expected 筆，實際 ${cases.size} 筆"
                else -> null
            }
        }.sorted()

    /** 專案實際使用的對應表 */
    companion object {

        /**
         * 專案各模組使用的對照檔，以及由 Android App 驗證的案例表
         *
         * Android App 驗證的是顯示格式、導覽與 AI 摘要，實作都在 App，共用模組沒有實作；
         * `navigation-cases` 由人工維護，其餘由 iOS 錄製
         */
        val project = ParityFixtures(
            fixturesByModule = mapOf(
                ":core-model" to ModuleFixtures(verified = parity("decimal-arithmetic")),
                ":domain" to ModuleFixtures(
                    // 有案例數的主題沒有 Swift 版本可重錄，以案例數擋住案例無聲消失
                    verified = listOf(
                        FixtureFile("parity", "campaign-summary", caseCount = 9),
                        FixtureFile("parity", "customer-rows", caseCount = 9),
                        FixtureFile("parity", "dashboard-stats", caseCount = 21),
                        FixtureFile("parity", "fee-entry-resolution", caseCount = 9),
                        FixtureFile("parity", "insights-stats", caseCount = 20),
                        FixtureFile("parity", "quote-pricing", caseCount = 16),
                    ) + parity(
                        "campaign-auto-close",
                        "fee-entry-editing",
                        "order-mutation",
                        "order-search-subtotal",
                        "order-summary",
                        "revenue-attribution",
                    ),
                ),
                ":data" to ModuleFixtures(
                    verified = listOf(
                        FixtureFile("dataset", "dataset-checksum", isSubjectClass = true),
                        FixtureFile("parity", "repository-scenarios", caseCount = 49, isSubjectClass = true),
                    ),
                    read = parity("order-mutation"),
                ),
                ":capabilities" to ModuleFixtures(
                    verified = platformCases("ai-summary-provider-catalog", "preferences-cases"),
                ),
                ":network" to ModuleFixtures(
                    verified = platformCases(
                        "backend-ai-service-cases",
                        "backend-client-cases",
                        "currency-catalog-cases",
                        "exchange-rate-cases",
                    ),
                ),
            ),
            androidAppFixtures = platformCases("ai-summary-failure-cases", "formatting-cases", "navigation-cases"),
        )
    }
}
