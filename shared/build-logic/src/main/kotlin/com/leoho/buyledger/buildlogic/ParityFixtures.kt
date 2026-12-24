package com.leoho.buyledger.buildlogic

import java.io.File

/**
 * `shared/fixtures/` 的一個對照檔
 *
 * @property directory 所在的目錄，例如 `parity`
 * @property subject 主題，例如 `order-summary`
 */
internal data class FixtureFile(val directory: String, val subject: String) {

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
 * 列出目錄裡的對照檔
 *
 * @param root 對照檔的根目錄
 * @return [root] 底下全部 `.json` 相對於 [root] 的路徑，不論在哪一層，以 `/` 分隔
 */
internal fun fixturePaths(root: File): Set<String> = root.walk()
    .filter { it.isFile && it.extension == "json" }
    .map { it.relativeTo(root).invariantSeparatorsPath }
    .toSet()

/**
 * 一個模組的測試使用的對照檔
 *
 * @property verified 由這個模組重算並比對的對照檔
 * @property read 只取用內容的對照檔，由其他模組驗證
 */
internal class ModuleFixtures(
    val verified: List<FixtureFile> = emptyList(),
    val read: List<FixtureFile> = emptyList(),
)

/** 對照檔由哪個模組驗證，以及哪些模組另外讀取 */
internal object ParityFixtures {

    /** 各模組使用的對照檔；每個檔案都要剛好由一個模組驗證 */
    private val fixturesByModule = mapOf(
        ":core-model" to ModuleFixtures(verified = parity("decimal-arithmetic")),
        ":domain" to ModuleFixtures(
            verified = parity(
                "campaign-auto-close",
                "campaign-summary",
                "customer-rows",
                "dashboard-stats",
                "fee-entry-editing",
                "fee-entry-resolution",
                "insights-stats",
                "order-mutation",
                "order-summary",
                "quote-pricing",
                "revenue-attribution",
            ),
        ),
        ":data" to ModuleFixtures(
            verified = listOf(FixtureFile("dataset", "dataset-checksum")) + parity("repository-scenarios"),
            read = parity("order-mutation"),
        ),
    )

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
     * @param assignment 各模組使用的對照檔
     * @return 每個問題一則說明，不同目錄的同名對照檔也算問題；沒有問題時是空清單
     */
    fun violations(
        paths: Set<String>,
        assignment: Map<String, ModuleFixtures> = fixturesByModule,
    ): List<String> {
        val verifiersByPath = assignment
            .flatMap { (module, fixtures) -> fixtures.verified.map { it.path to module } }
            .groupBy({ it.first }, { it.second })
        val usedPaths = verifiersByPath.keys + assignment.values.flatMap { it.read }.map { it.path }

        val unverified = (paths - verifiersByPath.keys).map { "$it 沒有驗證的模組" }
        val missing = (usedPaths - paths).map { "$it 列在對應表，但沒有這個檔案" }
        val repeated = verifiersByPath
            .filterValues { it.size > 1 }
            .map { (path, modules) -> "$path 由多個模組驗證：${modules.joinToString("、")}" }
        // 產生的程式只以主題命名，同名時後寫的會蓋掉先寫的
        val ambiguous = paths
            .groupBy { it.substringAfterLast("/") }
            .filterValues { it.size > 1 }
            .map { (name, files) -> "$name 在多個目錄同名：${files.sorted().joinToString("、")}" }
        return (unverified + missing + repeated + ambiguous).sorted()
    }
}
