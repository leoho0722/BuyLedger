import com.leoho.buyledger.buildlogic.CheckKDoc
import com.leoho.buyledger.buildlogic.CheckModuleLayers
import com.leoho.buyledger.buildlogic.CheckParityFixtures
import org.gradle.api.artifacts.Dependency
import org.gradle.api.artifacts.ExternalModuleDependency
import org.gradle.api.artifacts.ProjectDependency

plugins {
    base
    alias(libs.plugins.shared.module) apply false
    alias(libs.plugins.parity.fixtures) apply false
}

val checkModuleLayers = tasks.register<CheckModuleLayers>("checkModuleLayers") {
    group = LifecycleBasePlugin.VERIFICATION_GROUP
    description = "檢查共用模組的依賴方向、第三方函式庫的歸屬、誰可以清空、建立與直接寫入帳本、畫面層引用的型別，以及計算是否讀取系統時間"
    // 延後到所有模組設定完才讀取，模組在 afterEvaluate 加入的依賴也會檢查
    moduleDependencies = provider { subprojects.associate { it.path to it.declaredModules() } }
    libraryDependencies = provider { subprojects.associate { it.path to it.declaredLibraries() } }
    rootDirectory = layout.projectDirectory
    sources.from(
        subprojects.map { it.fileTree("src") { include("**/*.kt") } },
        fileTree(layout.projectDirectory) {
            include("*.gradle.kts", "*/*.gradle.kts", "build-logic/src/main/**/*.gradle.kts")
        },
    )
}

/** 這個模組宣告的依賴，包含測試用的依賴 */
fun Project.declaredDependencies(): List<Dependency> {
    check(state.executed) { "$path 還沒有設定完成，不要使用 --configure-on-demand" }
    return configurations.flatMap { it.dependencies }
}

/** 這個模組宣告依賴的模組；排除 Gradle 外掛加入的「依賴自己」 */
fun Project.declaredModules(): Set<String> = declaredDependencies()
    .filterIsInstance<ProjectDependency>()
    .map { it.path }
    .filter { it != path }
    .toSet()

/** 這個模組宣告依賴的第三方函式庫，格式是 `group:name` */
fun Project.declaredLibraries(): Set<String> = declaredDependencies()
    .filterIsInstance<ExternalModuleDependency>()
    .map { "${it.group}:${it.name}" }
    .toSet()

val checkParityFixtures = tasks.register<CheckParityFixtures>("checkParityFixtures") {
    group = LifecycleBasePlugin.VERIFICATION_GROUP
    description = "檢查每個對照檔都由一個模組驗證，或列在只由 Swift 比對的清單，以及登記的案例數"
    fixturesDirectory = layout.projectDirectory.dir("fixtures")
}

val checkKDoc = tasks.register<CheckKDoc>("checkKDoc") {
    group = LifecycleBasePlugin.VERIFICATION_GROUP
    description = "檢查每個宣告都有 KDoc，以及參數、屬性與回傳值的說明"
    rootDirectory = layout.projectDirectory
    // `parity-support` 不是獨立的模組，所以從目錄找，不用 `subprojects`
    sources.from(fileTree(layout.projectDirectory) { include("*/src/**/*.kt") })
}

tasks.check {
    dependsOn(checkModuleLayers)
    dependsOn(checkParityFixtures)
    dependsOn(checkKDoc)
    dependsOn(gradle.includedBuild("build-logic").task(":check"))
}
