package com.leoho.buyledger.buildlogic

import java.io.File
import org.gradle.api.DefaultTask
import org.gradle.api.GradleException
import org.gradle.api.file.ConfigurableFileCollection
import org.gradle.api.tasks.InputFiles
import org.gradle.api.tasks.PathSensitive
import org.gradle.api.tasks.PathSensitivity
import org.gradle.api.tasks.TaskAction
import org.gradle.work.DisableCachingByDefault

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

    @TaskAction
    fun check() {
        val violations = SchemaSnapshots.violations(
            migrations = migrations.files.map(File::getName).toSet(),
            snapshots = snapshots.files.map(File::getName).toSet(),
        )
        if (violations.isNotEmpty()) {
            throw GradleException(
                violations.joinToString("\n", prefix = "資料庫的結構快照不完整 (見 shared/README.md)：\n") { "- $it" },
            )
        }
    }
}
