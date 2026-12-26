package com.leoho.buyledger.buildlogic

import org.gradle.api.DefaultTask
import org.gradle.api.GradleException
import org.gradle.api.file.ConfigurableFileCollection
import org.gradle.api.file.DirectoryProperty
import org.gradle.api.provider.MapProperty
import org.gradle.api.tasks.Input
import org.gradle.api.tasks.InputFiles
import org.gradle.api.tasks.Internal
import org.gradle.api.tasks.PathSensitive
import org.gradle.api.tasks.PathSensitivity
import org.gradle.api.tasks.TaskAction
import org.gradle.work.DisableCachingByDefault

/** 檢查共用模組宣告的依賴、函式庫的歸屬、誰可以清空、建立與直接寫入帳本、畫面層引用的型別，以及計算是否讀取系統時間 */
@DisableCachingByDefault(because = "只比對記憶體中的清單")
abstract class CheckModuleLayers : DefaultTask() {

    /** 各模組路徑與它宣告依賴的模組路徑 */
    @get:Input
    abstract val moduleDependencies: MapProperty<String, Set<String>>

    /** 各模組路徑與它宣告依賴的第三方函式庫 (`group:name`) */
    @get:Input
    abstract val libraryDependencies: MapProperty<String, Set<String>>

    /** 各模組的原始碼與建置設定 */
    @get:InputFiles
    @get:PathSensitive(PathSensitivity.RELATIVE)
    abstract val sources: ConfigurableFileCollection

    /** [sources] 的路徑以它為起點，模組從第一層目錄判斷 */
    @get:Internal
    abstract val rootDirectory: DirectoryProperty

    /**
     * 彙整分層表、函式庫歸屬表、清空帳本、建立帳本的物件、直接寫入資料庫、畫面層引用的型別與讀取系統時間七項檢查的違規
     *
     * @throws GradleException 任一項檢查有違規時，訊息列出全部違規
     */
    @TaskAction
    fun check() {
        val root = rootDirectory.get().asFile
        val contents = sources.files.associate { it.relativeTo(root).invariantSeparatorsPath to it.readText() }
        val violations = ModuleLayers.violations(moduleDependencies.get()) +
            LibraryOwners.violations(libraryDependencies.get()) +
            LifecycleApiUsers.violations(contents) +
            AssemblyApiUsers.violations(contents) +
            LedgerWriteCallers.violations(contents) +
            PresentationDataAccess.violations(contents) +
            SystemTimeReaders.violations(contents)
        if (violations.isNotEmpty()) {
            throw GradleException(
                violations.joinToString("\n", prefix = "共用模組不符合分層規則 (見 shared/README.md)：\n") { "- $it" },
            )
        }
    }
}
