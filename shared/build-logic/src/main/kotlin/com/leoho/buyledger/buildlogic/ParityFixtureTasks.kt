package com.leoho.buyledger.buildlogic

import java.io.File
import org.gradle.api.DefaultTask
import org.gradle.api.GradleException
import org.gradle.api.file.ConfigurableFileCollection
import org.gradle.api.file.DirectoryProperty
import org.gradle.api.tasks.CacheableTask
import org.gradle.api.tasks.InputFiles
import org.gradle.api.tasks.OutputDirectory
import org.gradle.api.tasks.PathSensitive
import org.gradle.api.tasks.PathSensitivity
import org.gradle.api.tasks.TaskAction
import org.gradle.work.DisableCachingByDefault

/** 把模組負責的對照檔寫成 `commonTest` 的原始碼 */
@CacheableTask
abstract class GenerateParityFixtures : DefaultTask() {

    /** 模組負責的對照檔 */
    @get:InputFiles
    @get:PathSensitive(PathSensitivity.NAME_ONLY)
    abstract val fixtures: ConfigurableFileCollection

    /** 產生的原始碼目錄 */
    @get:OutputDirectory
    abstract val outputDirectory: DirectoryProperty

    @TaskAction
    fun generate() {
        val directory = outputDirectory.get().asFile
        // 移除的主題不可留下舊的原始碼
        directory.deleteRecursively()
        directory.mkdirs()

        val sources = fixtures.files.sortedBy(File::getName).map { file ->
            if (!file.exists()) throw GradleException("找不到對照檔 ${file.name}")
            ParityFixtureSource(subject = file.nameWithoutExtension, json = file.readText())
        }
        sources.forEach { directory.resolve(it.fileName).writeText(it.render()) }
        directory.resolve("ParityFixtures.kt").writeText(ParityFixtureSource.renderIndex(sources))
    }
}

/** 檢查每個對照檔都剛好列在 [ParityFixtures] 的一個模組；不檢查那個模組有沒有套用外掛 */
@DisableCachingByDefault(because = "只比對檔名")
abstract class CheckParityFixtures : DefaultTask() {

    /** `fixtures/parity/` 裡的對照檔 */
    @get:InputFiles
    @get:PathSensitive(PathSensitivity.NAME_ONLY)
    abstract val fixtures: ConfigurableFileCollection

    @TaskAction
    fun check() {
        val violations = ParityFixtures.violations(fixtures.files.map(File::getName).toSet())
        if (violations.isNotEmpty()) {
            throw GradleException(
                violations.joinToString("\n", prefix = "對照檔和 build-logic 的 ParityFixtures 不符：\n") { "- $it" },
            )
        }
    }
}
