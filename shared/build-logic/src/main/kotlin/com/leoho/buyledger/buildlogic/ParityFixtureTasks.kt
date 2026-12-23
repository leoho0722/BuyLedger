package com.leoho.buyledger.buildlogic

import java.io.File
import org.gradle.api.DefaultTask
import org.gradle.api.GradleException
import org.gradle.api.file.ConfigurableFileCollection
import org.gradle.api.file.DirectoryProperty
import org.gradle.api.tasks.CacheableTask
import org.gradle.api.tasks.InputDirectory
import org.gradle.api.tasks.InputFiles
import org.gradle.api.tasks.OutputDirectory
import org.gradle.api.tasks.PathSensitive
import org.gradle.api.tasks.PathSensitivity
import org.gradle.api.tasks.TaskAction
import org.gradle.work.DisableCachingByDefault

/** 把模組使用的對照檔寫成 `commonTest` 的原始碼 */
@CacheableTask
abstract class GenerateParityFixtures : DefaultTask() {

    /** 由這個模組驗證的對照檔；除了內容，另外產生比對的測試 */
    @get:InputFiles
    @get:PathSensitive(PathSensitivity.NAME_ONLY)
    abstract val verifiedFixtures: ConfigurableFileCollection

    /** 只取用內容的對照檔 */
    @get:InputFiles
    @get:PathSensitive(PathSensitivity.NAME_ONLY)
    abstract val readFixtures: ConfigurableFileCollection

    /** 產生的原始碼目錄 */
    @get:OutputDirectory
    abstract val outputDirectory: DirectoryProperty

    @TaskAction
    fun generate() {
        val directory = outputDirectory.get().asFile
        // 移除的主題不可留下舊的原始碼
        directory.deleteRecursively()
        directory.mkdirs()

        val verified = verifiedFixtures.sources()
        (verified + readFixtures.sources()).forEach {
            directory.resolve(it.fixtureFileName).writeText(it.renderFixture())
        }
        verified.forEach { directory.resolve(it.testFileName).writeText(it.renderTest()) }
        directory.resolve("ParityFixtures.kt").writeText(ParityFixtureSource.renderIndex(verified))
    }

    private fun ConfigurableFileCollection.sources(): List<ParityFixtureSource> =
        files.sortedBy(File::getName).map { file ->
            if (!file.exists()) throw GradleException("找不到對照檔 ${file.name}")
            ParityFixtureSource(subject = file.nameWithoutExtension, json = file.readText())
        }
}

/** 檢查每個對照檔都剛好由 [ParityFixtures] 的一個模組驗證；不檢查那個模組有沒有套用外掛 */
@DisableCachingByDefault(because = "只比對路徑")
abstract class CheckParityFixtures : DefaultTask() {

    /** `shared/fixtures/`；裡面每個 `.json` 都是對照檔，不論在哪一層 */
    @get:InputDirectory
    @get:PathSensitive(PathSensitivity.RELATIVE)
    abstract val fixturesDirectory: DirectoryProperty

    @TaskAction
    fun check() {
        val root = fixturesDirectory.get().asFile
        val paths = root.walk()
            .filter { it.isFile && it.extension == "json" }
            .map { it.relativeTo(root).invariantSeparatorsPath }
            .toSet()
        val violations = ParityFixtures.violations(paths)
        if (violations.isNotEmpty()) {
            throw GradleException(
                violations.joinToString("\n", prefix = "對照檔和 build-logic 的 ParityFixtures 不符：\n") { "- $it" },
            )
        }
    }
}
