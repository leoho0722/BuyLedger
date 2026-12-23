import com.leoho.buyledger.buildlogic.GenerateParityFixtures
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
    val fixtures = ParityFixtures.fixtures(project.path)
    verifiedFixtures.from(fixtures.verified.map { sharedDirectory.file("fixtures/${it.path}") })
    readFixtures.from(fixtures.read.map { sharedDirectory.file("fixtures/${it.path}") })
    outputDirectory = layout.buildDirectory.dir("generated/parity/commonTest/kotlin")
}

/** 加入載入與比對對照檔的程式；每個模組用的都相同，直接編譯進各自的測試 */
fun KotlinSourceSet.addParitySupport() {
    kotlin.srcDir(sharedDirectory.dir("parity-support/src/$name/kotlin"))
}

kotlin {
    sourceSets {
        commonTest {
            addParitySupport()
            kotlin.srcDir(generateParityFixtures)
            dependencies {
                implementation(catalog.findLibrary("kotlinx-serialization-json").get())
                implementation(catalog.findLibrary("kotlinx-coroutines-test").get())
            }
        }
        iosTest { addParitySupport() }
        named("androidHostTest") { addParitySupport() }
    }
}
