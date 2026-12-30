package com.leoho.buyledger.buildlogic

import org.gradle.api.DefaultTask
import org.gradle.api.GradleException
import org.gradle.api.file.ConfigurableFileCollection
import org.gradle.api.tasks.InputFiles
import org.gradle.api.tasks.PathSensitive
import org.gradle.api.tasks.PathSensitivity
import org.gradle.api.tasks.TaskAction
import org.gradle.work.DisableCachingByDefault
import java.io.File

/** 檢查資料庫的每個版本都提交了結構快照 */
@DisableCachingByDefault(because = "只比對檔名")
abstract class CheckSchemaSnapshots : DefaultTask() {

    /** 遷移檔 (`.sqm`) */
    @get:InputFiles
    @get:PathSensitive(PathSensitivity.NAME_ONLY)
    abstract val migrations: ConfigurableFileCollection

    /** 結構快照 (`.db`) */
    @get:InputFiles
    @get:PathSensitive(PathSensitivity.NAME_ONLY)
    abstract val snapshots: ConfigurableFileCollection

    /**
     * 以檔名比對遷移檔與結構快照
     *
     * @throws GradleException 遷移檔編號不連續、有版本缺少快照，或有快照沒有對應的版本時
     */
    @TaskAction
    fun check() {
        val violations = violations(
            migrations = migrations.files.map(File::getName).toSet(),
            snapshots = snapshots.files.map(File::getName).toSet(),
        )
        if (violations.isNotEmpty()) {
            throw GradleException(
                violations.joinToString("\n", prefix = "資料庫的結構快照不完整 (見 shared/README.md)：\n") { "- $it" },
            )
        }
    }

    /** 資料庫每個版本提交的結構快照 */
    companion object {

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
        internal fun violations(migrations: Set<String>, snapshots: Set<String>): List<String> {
            val expectedMigrations = (1..migrations.size).map { "$it.sqm" }
            val gaps = (expectedMigrations - migrations).map { "遷移檔要從 1.sqm 開始連續編號，少了 $it" }

            val versions = 1..migrations.size + 1
            val missing = versions.filter { "$it.db" !in snapshots }.map { "第 $it 版沒有快照 $it.db" }
            val extra = (snapshots - versions.map { "$it.db" }.toSet()).sorted().map { "$it 沒有對應的版本" }
            return missing + extra + gaps
        }
    }
}
