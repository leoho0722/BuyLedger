import com.leoho.buyledger.buildlogic.CheckSwiftInterface
import com.leoho.buyledger.buildlogic.FixSwiftRuntimeHeader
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
            // 這個套件的宣告在 Swift 不必寫完整路徑；只有 `:bridge` 設定，其他模組的型別才不會和 App 的型別相撞
            rootPackage = "com.leoho.buyledger.shared.bridge"

            // 不對 Swift 公開的套件與模組，兩種產生方式要設定相同
            val hiddenLibraries = listOf(libs.koin.core, libs.bignum)
            val hiddenModules = listOf(projects.domain)

            // Xcode 建置 App 時使用
            xcodeIntegration {
                hiddenLibraries.forEach { configure(it, SwiftExportVisibility.HIDDEN) }
                hiddenModules.forEach { configure(it, SwiftExportVisibility.HIDDEN) }
            }

            // 不經 Xcode 產生 Swift 介面，供 `checkSwiftInterface` 讀取
            swiftPackageIntegration {
                outputDirectory = layout.buildDirectory.dir("SwiftPackage")
                hiddenLibraries.forEach { configure(it, SwiftExportVisibility.HIDDEN) }
                hiddenModules.forEach { configure(it, SwiftExportVisibility.HIDDEN) }
            }
        }
    }

    sourceSets {
        // 只給 Debug 建置的 iOS App 使用的入口，由 `embed-kotlin-shared.sh` 傳入這個屬性
        if (providers.gradleProperty("buyledger.debugBridge").orNull == "true") {
            iosMain {
                kotlin.srcDir("src/iosDebugMain/kotlin")
                dependencies {
                    implementation(projects.debugSupport)
                    implementation(projects.interopProbe)
                }
            }
        }
        commonMain.dependencies {
            implementation(projects.capabilities)
            implementation(projects.coreModel)
            implementation(projects.domain)
            implementation(projects.data)
            implementation(projects.presentation)
            implementation(libs.koin.core)
            implementation(libs.kotlinx.coroutines.core)
        }
        androidMain.dependencies {
            // Android App 經入口直接使用這些模組的型別；只在 androidMain 用 `api`，Swift 介面不受影響
            api(projects.capabilities)
            api(projects.coreModel)
            api(projects.data)
            api(projects.network)
            api(projects.presentation)
        }
        iosMain.dependencies {
            implementation(projects.migration)
        }
        commonTest.dependencies {
            implementation(libs.kotlinx.coroutines.test)
        }
        getByName("androidHostTest").dependencies {
            implementation(libs.koin.test)
            implementation(libs.ktor.client.mock)
        }
    }
}

// Kotlin 2.5.0 交給 Swift 的物件不會釋放，升級到含有修正的版本時建置會失敗並提醒刪除；
// 前者由 Xcode 建置 App 時執行，後者由 `checkSwiftInterface` 執行，所以不必開 Xcode 也會發現
val swiftPackageTask = Regex("\\w+GenerateSPMPackage|generate(Debug|Release)SwiftPackage")
tasks.named(swiftPackageTask::matches).configureEach {
    doLast(FixSwiftRuntimeHeader())
}

val swiftInterfaceSummary = layout.projectDirectory.file("api/BuyLedgerShared.swift-api.txt")

tasks.withType<SwiftInterfaceTask>().configureEach {
    // 只產生 Swift 原始碼，不連結執行檔；沒有傳入 `buyledger.debugBridge`，所以不含 Debug 專用的宣告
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
