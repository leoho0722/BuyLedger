package com.leoho.buyledger.buildlogic

/** 對照檔 (`shared/fixtures/parity/`) 的主題由哪個模組驗證 */
internal object ParityFixtures {

    /** 各模組負責的主題；每個對照檔都要列在其中一個模組 */
    private val subjectsByModule = mapOf(
        ":core-model" to listOf("decimal-arithmetic"),
        ":domain" to listOf(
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
    )

    /** [module] 負責的主題；沒有列在對應表的模組會讓建置失敗 */
    fun subjects(module: String): List<String> =
        requireNotNull(subjectsByModule[module]) { "$module 沒有負責的對照檔，不需要套用 buyledger.parity-fixtures" }

    /** 主題的檔名，例如 `order-summary` 是 `order-summary.json` */
    fun fileName(subject: String): String = "$subject.json"

    /**
     * 比對實際的對照檔與對應表
     *
     * @param fileNames 目錄裡的 JSON 檔名
     * @param assignment 各模組負責的主題
     * @return 每個問題一則說明；完全對應時是空清單
     */
    fun violations(
        fileNames: Set<String>,
        assignment: Map<String, List<String>> = subjectsByModule,
    ): List<String> {
        val modulesByFile = assignment
            .flatMap { (module, subjects) -> subjects.map { fileName(it) to module } }
            .groupBy({ it.first }, { it.second })

        val unassigned = (fileNames - modulesByFile.keys).map { "$it 沒有對應的模組" }
        val missing = (modulesByFile.keys - fileNames).map { "$it 列在對應表，但沒有這個檔案" }
        val repeated = modulesByFile
            .filterValues { it.size > 1 }
            .map { (file, modules) -> "$file 對應到多個模組：${modules.joinToString("、")}" }
        return (unassigned + missing + repeated).sorted()
    }
}
