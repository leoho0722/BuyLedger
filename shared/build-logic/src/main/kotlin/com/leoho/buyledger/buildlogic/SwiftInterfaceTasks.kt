package com.leoho.buyledger.buildlogic

import org.gradle.api.DefaultTask
import org.gradle.api.GradleException
import org.gradle.api.file.ConfigurableFileCollection
import org.gradle.api.file.RegularFileProperty
import org.gradle.api.tasks.InputFile
import org.gradle.api.tasks.InputFiles
import org.gradle.api.tasks.OutputFile
import org.gradle.api.tasks.PathSensitive
import org.gradle.api.tasks.PathSensitivity
import org.gradle.api.tasks.TaskAction
import org.gradle.work.DisableCachingByDefault

/** 讀取 Swift Export 產物的任務共用的部分 */
@DisableCachingByDefault(because = "只讀取文字檔，重跑比存取快取快")
abstract class SwiftInterfaceTask : DefaultTask() {

    /** 產生 Swift package 的任務輸出，裡面有 `Sources` 目錄 */
    @get:InputFiles
    @get:PathSensitive(PathSensitivity.RELATIVE)
    abstract val swiftPackage: ConfigurableFileCollection

    /** 讀出介面；有不符合規則的宣告時建置失敗 */
    internal fun readValidInterface(): SwiftInterface {
        val sources = swiftPackage.files.singleOrNull { it.name == "Sources" }
            ?: throw GradleException("找不到產生的 Swift 原始碼：${swiftPackage.files}")
        val swiftInterface = SwiftInterface.read(sources)
        val violations = swiftInterface.violations()
        if (violations.isNotEmpty()) {
            throw GradleException(
                violations.joinToString("\n", prefix = "Swift 介面不符合規則 (見 shared/CLAUDE.md)：\n") { "- $it" },
            )
        }
        return swiftInterface
    }
}

/** 檢查 Swift 介面符合規則，而且和提交的摘要相同 */
abstract class CheckSwiftInterface : SwiftInterfaceTask() {

    /** 提交在 repo 的摘要 */
    @get:InputFile
    @get:PathSensitive(PathSensitivity.NONE)
    abstract val summaryFile: RegularFileProperty

    @TaskAction
    fun check() {
        val expected = summaryFile.get().asFile.readText().lines()
        val actual = readValidInterface().summary.lines()
        if (actual != expected) {
            throw GradleException(
                "Swift 介面和提交的摘要不同，確認改動後執行 ./gradlew :bridge:updateSwiftInterface 並一併提交：\n" +
                    difference(expected, actual),
            )
        }
    }

    /** 列出只出現在其中一邊的行 */
    private fun difference(expected: List<String>, actual: List<String>): String {
        val removed = (expected - actual.toSet()).map { "- $it" }
        val added = (actual - expected.toSet()).map { "+ $it" }
        return (removed + added).ifEmpty { listOf("宣告的順序改變") }.joinToString("\n")
    }
}

/** 重新產生提交在 repo 的摘要 */
abstract class UpdateSwiftInterface : SwiftInterfaceTask() {

    /** 提交在 repo 的摘要 */
    @get:OutputFile
    abstract val summaryFile: RegularFileProperty

    @TaskAction
    fun update() {
        summaryFile.get().asFile.writeText(readValidInterface().summary)
    }
}
