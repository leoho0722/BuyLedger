import com.leoho.buyledger.buildlogic.CheckModuleLayers
import com.leoho.buyledger.buildlogic.CheckParityFixtures
import org.gradle.api.artifacts.ProjectDependency

plugins {
    base
    alias(libs.plugins.shared.module) apply false
    alias(libs.plugins.parity.fixtures) apply false
}

val checkModuleLayers = tasks.register<CheckModuleLayers>("checkModuleLayers") {
    group = LifecycleBasePlugin.VERIFICATION_GROUP
    description = "檢查共用模組的依賴方向"
    // 延後到所有模組設定完才讀取，模組在 afterEvaluate 加入的依賴也會檢查
    moduleDependencies = provider { subprojects.associate { it.path to it.declaredModules() } }
}

/** 這個模組宣告依賴的模組，包含測試用的依賴；排除 Gradle 外掛加入的「依賴自己」 */
fun Project.declaredModules(): Set<String> {
    check(state.executed) { "$path 還沒有設定完成，不要使用 --configure-on-demand" }
    return configurations
        .flatMap { it.dependencies.withType<ProjectDependency>() }
        .map { it.path }
        .filter { it != path }
        .toSet()
}

val checkParityFixtures = tasks.register<CheckParityFixtures>("checkParityFixtures") {
    group = LifecycleBasePlugin.VERIFICATION_GROUP
    description = "檢查每個對照檔都剛好列在一個模組"
    fixtures.from(fileTree("fixtures/parity") { include("*.json") })
}

tasks.check {
    dependsOn(checkModuleLayers)
    dependsOn(checkParityFixtures)
    dependsOn(gradle.includedBuild("build-logic").task(":check"))
}
