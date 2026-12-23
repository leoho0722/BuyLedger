import com.android.build.api.dsl.KotlinMultiplatformAndroidLibraryTarget
import com.leoho.buyledger.buildlogic.ModuleLayers
import com.leoho.buyledger.buildlogic.ModulePlatform
import org.jetbrains.kotlin.gradle.dsl.JvmTarget
import org.jetbrains.kotlin.gradle.swiftexport.ExperimentalSwiftExportDsl

plugins {
    id("org.jetbrains.kotlin.multiplatform")
}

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
        iosArm64()
        iosSimulatorArm64()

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
