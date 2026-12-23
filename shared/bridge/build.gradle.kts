import com.leoho.buyledger.buildlogic.CheckSwiftInterface
import com.leoho.buyledger.buildlogic.SwiftInterfaceTask
import com.leoho.buyledger.buildlogic.UpdateSwiftInterface
import org.jetbrains.kotlin.gradle.plugin.mpp.export.SwiftExportVisibility
import org.jetbrains.kotlin.gradle.swiftexport.ExperimentalSwiftExportDsl

plugins {
    alias(libs.plugins.shared.module)
}

kotlin {
    export {
        @OptIn(ExperimentalSwiftExportDsl::class)
        swift {
            moduleName = "BuyLedgerShared"

            // 不對 Swift 公開的套件，兩種產生方式要設定相同
            val hiddenLibraries = listOf(libs.koin.core, libs.bignum)

            // Xcode 建置 App 時使用
            xcodeIntegration {
                hiddenLibraries.forEach { configure(it, SwiftExportVisibility.HIDDEN) }
            }

            // 不經 Xcode 產生 Swift 介面，供 `checkSwiftInterface` 讀取
            swiftPackageIntegration {
                outputDirectory = layout.buildDirectory.dir("SwiftPackage")
                hiddenLibraries.forEach { configure(it, SwiftExportVisibility.HIDDEN) }
            }
        }
    }

    sourceSets {
        commonMain.dependencies {
            implementation(projects.coreModel)
            implementation(libs.koin.core)
        }
        getByName("androidHostTest").dependencies {
            implementation(libs.koin.test)
        }
    }
}

val swiftInterfaceSummary = layout.projectDirectory.file("api/BuyLedgerShared.swift-api.txt")

tasks.withType<SwiftInterfaceTask>().configureEach {
    // 只產生 Swift 原始碼，不連結執行檔；用 Release 才不含 Debug 專用的宣告
    swiftPackage.from(tasks.named("generateReleaseSwiftPackage"))
}

val checkSwiftInterface = tasks.register<CheckSwiftInterface>("checkSwiftInterface") {
    group = LifecycleBasePlugin.VERIFICATION_GROUP
    description = "檢查 Swift 看得到的介面符合規則，而且和提交的摘要相同"
    summaryFile = swiftInterfaceSummary
}

tasks.register<UpdateSwiftInterface>("updateSwiftInterface") {
    group = LifecycleBasePlugin.VERIFICATION_GROUP
    description = "重新產生提交在 repo 的 Swift 介面摘要"
    summaryFile = swiftInterfaceSummary
}

tasks.check {
    dependsOn(checkSwiftInterface)
}
