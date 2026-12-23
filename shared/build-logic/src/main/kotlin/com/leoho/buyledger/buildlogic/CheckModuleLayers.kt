package com.leoho.buyledger.buildlogic

import org.gradle.api.DefaultTask
import org.gradle.api.GradleException
import org.gradle.api.provider.MapProperty
import org.gradle.api.tasks.Input
import org.gradle.api.tasks.TaskAction
import org.gradle.work.DisableCachingByDefault

/** 檢查每個共用模組宣告的依賴都符合分層表與第三方函式庫的歸屬表 */
@DisableCachingByDefault(because = "只比對記憶體中的清單")
abstract class CheckModuleLayers : DefaultTask() {

    /** 各模組路徑與它宣告依賴的模組路徑 */
    @get:Input
    abstract val moduleDependencies: MapProperty<String, Set<String>>

    /** 各模組路徑與它宣告依賴的第三方函式庫 (`group:name`) */
    @get:Input
    abstract val libraryDependencies: MapProperty<String, Set<String>>

    @TaskAction
    fun check() {
        val violations = ModuleLayers.violations(moduleDependencies.get()) +
            LibraryOwners.violations(libraryDependencies.get())
        if (violations.isNotEmpty()) {
            throw GradleException(
                violations.joinToString("\n", prefix = "模組依賴不符合分層表 (見 shared/README.md)：\n") { "- $it" },
            )
        }
    }
}
