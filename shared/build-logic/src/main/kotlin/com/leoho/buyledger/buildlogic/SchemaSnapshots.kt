package com.leoho.buyledger.buildlogic

/** 資料庫每個版本提交的結構快照 */
internal object SchemaSnapshots {

    /**
     * 比對遷移檔與快照
     *
     * `<n>.sqm` 從第 n 版升到第 n+1 版，所以快照要剛好涵蓋第 1 版到遷移檔數量加 1 的版本。
     * SQLDelight 只驗證存在的快照，漏交一版不會報錯
     *
     * @param migrations 遷移檔的檔名
     * @param snapshots 快照的檔名
     * @return 每個問題一則說明；完全對應時是空清單
     */
    fun violations(migrations: Set<String>, snapshots: Set<String>): List<String> {
        val expectedMigrations = (1..migrations.size).map { "$it.sqm" }
        val gaps = (expectedMigrations - migrations).map { "遷移檔要從 1.sqm 開始連續編號，少了 $it" }

        val versions = 1..migrations.size + 1
        val missing = versions.filter { "$it.db" !in snapshots }.map { "第 $it 版沒有快照 $it.db" }
        val extra = (snapshots - versions.map { "$it.db" }.toSet()).sorted().map { "$it 沒有對應的版本" }
        return missing + extra + gaps
    }
}
