package com.leoho.buyledger.buildlogic

import org.gradle.api.DefaultTask
import org.gradle.api.GradleException
import org.gradle.api.file.ConfigurableFileCollection
import org.gradle.api.file.DirectoryProperty
import org.gradle.api.provider.SetProperty
import org.gradle.api.tasks.CacheableTask
import org.gradle.api.tasks.Input
import org.gradle.api.tasks.InputDirectory
import org.gradle.api.tasks.InputFiles
import org.gradle.api.tasks.OutputDirectory
import org.gradle.api.tasks.PathSensitive
import org.gradle.api.tasks.PathSensitivity
import org.gradle.api.tasks.TaskAction
import org.gradle.work.DisableCachingByDefault
import java.io.File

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

    /** `<主題>Parity` 是類別的主題，產生的測試先建立實例 */
    @get:Input
    abstract val classSubjects: SetProperty<String>

    /** 產生的原始碼目錄 */
    @get:OutputDirectory
    abstract val outputDirectory: DirectoryProperty

    /**
     * 清空輸出目錄後寫出原始碼
     *
     * 每個對照檔寫一個內嵌常數；由這個模組驗證的另外寫比對測試，並列進 `ParityFixtures.kt`
     *
     * @throws GradleException 找不到對照檔時
     * @throws IllegalArgumentException 對照檔有一行超過 [ParityFixtureSource.MAX_CHUNK_BYTES] 位元組時
     */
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

    /**
     * 讀出這個檔案集合裡的對照檔
     *
     * @return 依檔名排序的對照檔，主題是不含副檔名的檔名
     * @throws GradleException 有檔案不存在時
     */
    private fun ConfigurableFileCollection.sources(): List<ParityFixtureSource> =
        files.sortedBy(File::getName).map { file ->
            if (!file.exists()) throw GradleException("找不到對照檔 ${file.name}")
            val subject = file.nameWithoutExtension
            ParityFixtureSource(subject, json = file.readText(), isSubjectClass = subject in classSubjects.get())
        }
}

/**
 * 檢查每個對照檔都依 [ParityFixtures] 剛好由一個模組驗證，或列在不由模組驗證的清單，以及登記的案例數；
 * 不檢查模組有沒有套用外掛
 */
@DisableCachingByDefault(because = "只讀取對照檔做比對，快取沒有幫助")
abstract class CheckParityFixtures : DefaultTask() {

    /** `shared/fixtures/`；裡面每個 `.json` 都是對照檔，不論在哪一層 */
    @get:InputDirectory
    @get:PathSensitive(PathSensitivity.RELATIVE)
    abstract val fixturesDirectory: DirectoryProperty

    /**
     * 比對 [fixturesDirectory] 裡的對照檔與 [ParityFixtures] 的對應表
     *
     * @throws GradleException 有對照檔沒有驗證者或由多個模組驗證、對應表列了不存在的檔案、
     *     不由模組驗證的清單和模組重複、不同目錄有同名的對照檔，或案例數和登記的不同時，訊息列出全部問題
     */
    @TaskAction
    fun check() {
        val root = fixturesDirectory.get().asFile
        val violations = ParityFixtures.project.violations(fixturePaths(root)) +
            ParityFixtures.project.caseCountViolations { path -> root.resolve(path).takeIf(File::isFile)?.readText() }
        if (violations.isNotEmpty()) {
            throw GradleException(
                violations.joinToString("\n", prefix = "對照檔和 build-logic 的 ParityFixtures 不符：\n") { "- $it" },
            )
        }
    }
}
