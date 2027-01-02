import com.android.build.api.dsl.KotlinMultiplatformAndroidLibraryTarget
import com.leoho.buyledger.buildlogic.AssemblyApiUsers
import com.leoho.buyledger.buildlogic.ModuleLayers
import com.leoho.buyledger.buildlogic.ModulePlatform
import org.jetbrains.kotlin.gradle.dsl.JvmTarget
import org.jetbrains.kotlin.gradle.swiftexport.ExperimentalSwiftExportDsl

plugins {
    id("org.jetbrains.kotlin.multiplatform")
}

// Android App 以組合建置依賴模組時的座標，例如 `com.leoho.buyledger.shared:bridge`
group = "com.leoho.buyledger.shared"

val catalog = extensions.getByType<VersionCatalogsExtension>().named("libs")

fun catalogVersion(alias: String): String = catalog.findVersion(alias).get().requiredVersion

/** 模組名稱的各個單字，例如 `core-model` 是 `core` 與 `model` */
val nameWords = project.name.split("-")

/** 模組的套件，例如 `com.leoho.buyledger.shared.coremodel` */
val modulePackage = "com.leoho.buyledger.shared.${nameWords.joinToString("")}"

internal val platforms = ModuleLayers.platforms(project.path)

kotlin {
    explicitApi()

    if (ModulePlatform.IOS in platforms) {
        listOf(iosArm64(), iosSimulatorArm64()).forEach { target ->
            // `:data` 的 iOS 驅動使用系統的 SQLite 但不會自己連結，直接或間接依賴它的測試執行檔都需要
            target.binaries.configureEach { linkerOpts("-lsqlite3") }
        }

        // 只決定 Swift 模組的名稱；要產生 Swift 介面的是 `:bridge`
        export {
            @OptIn(ExperimentalSwiftExportDsl::class)
            swift {
                moduleName = "BuyLedgerShared" + nameWords.joinToString("") { it.replaceFirstChar(Char::uppercase) }
            }
        }
    }

    sourceSets {
        commonTest.dependencies {
            implementation(kotlin("test"))
        }
        // 測試自己建立帳本的物件，整批 opt in 後測試檔不必逐一標示；看不到 `:data` 的模組 opt in 會有警告
        if (ModuleLayers.canUse(project.path, ":data")) {
            matching { it.name.endsWith("Test") }.configureEach {
                languageSettings.optIn(AssemblyApiUsers.QUALIFIED_ANNOTATION)
            }
        }
    }
}

if (ModulePlatform.ANDROID in platforms) {
    pluginManager.apply("com.android.kotlin.multiplatform.library")

    kotlin.targets.withType<KotlinMultiplatformAndroidLibraryTarget>().configureEach {
        namespace = modulePackage
        compileSdk = catalogVersion("androidCompileSdk").toInt()
        minSdk = catalogVersion("androidMinSdk").toInt()

        compilerOptions {
            jvmTarget = JvmTarget.fromTarget(catalogVersion("jvmTarget"))
        }

        withHostTest {}
    }
}
