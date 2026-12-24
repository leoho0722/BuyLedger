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
        val violations = KDocCoverage.violations(contents)
        if (violations.isNotEmpty()) {
            throw GradleException(
                violations.joinToString("\n", prefix = "KDoc 沒有寫完整 (規則見 shared/CLAUDE.md)：\n") { "- $it" },
            )
        }
    }
}
