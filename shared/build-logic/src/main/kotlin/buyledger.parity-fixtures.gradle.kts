import com.leoho.buyledger.buildlogic.GenerateParityFixtures
import com.leoho.buyledger.buildlogic.ModuleLayers
import com.leoho.buyledger.buildlogic.ModulePlatform
import com.leoho.buyledger.buildlogic.ParityFixtures
import org.jetbrains.kotlin.gradle.plugin.KotlinSourceSet

plugins {
    id("buyledger.shared-module")
    id("org.jetbrains.kotlin.plugin.serialization")
}

val catalog = extensions.getByType<VersionCatalogsExtension>().named("libs")

val sharedDirectory: Directory = rootProject.layout.projectDirectory

val generateParityFixtures = tasks.register<GenerateParityFixtures>("generateParityFixtures") {
    description = "把這個模組使用的對照檔寫成測試原始碼"
    val fixtures = ParityFixtures.project.fixtures(project.path)
    verifiedFixtures.from(fixtures.verified.map { sharedDirectory.file("fixtures/${it.path}") })
    readFixtures.from(fixtures.read.map { sharedDirectory.file("fixtures/${it.path}") })
    classSubjects.set(fixtures.verified.filter { it.isSubjectClass }.map { it.subject })
    outputDirectory = layout.buildDirectory.dir("generated/parity/kotlin")
}

/**
 * 加入載入與比對對照檔的程式；每個模組用的都相同，直接編譯進各自的測試
 *
 * @param directory `parity-support/src/` 底下的目錄名稱，預設和來源集同名
 */
fun KotlinSourceSet.addParitySupport(directory: String = name) {
    kotlin.srcDir(sharedDirectory.dir("parity-support/src/$directory/kotlin"))
}

// 產生的測試使用模組自己寫的 `<主題>Parity`；只有 Android 的模組，實作在 androidMain，commonTest 看不到
val generatedTests =
    if (ModuleLayers.platforms(project.path) == setOf(ModulePlatform.ANDROID)) "androidHostTest" else "commonTest"

kotlin {
    sourceSets {
        matching { it.name == generatedTests }.configureEach {
            kotlin.srcDir(generateParityFixtures)
        }
        commonTest {
            addParitySupport()
            dependencies {
                implementation(catalog.findLibrary("kotlinx-serialization-json").get())
                implementation(catalog.findLibrary("kotlinx-coroutines-test").get())
            }
        }
        iosTest { addParitySupport() }
        // 在裝置上執行的測試只有部分模組啟用，而且在這個外掛之後才建立
        matching { it.name == "androidHostTest" || it.name == "androidDeviceTest" }.configureEach {
            addParitySupport("androidTest")
        }
    }
}
