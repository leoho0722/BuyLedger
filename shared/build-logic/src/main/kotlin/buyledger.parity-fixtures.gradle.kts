import com.leoho.buyledger.buildlogic.GenerateParityFixtures
import com.leoho.buyledger.buildlogic.ParityFixtures
import org.jetbrains.kotlin.gradle.plugin.KotlinSourceSet

plugins {
    id("buyledger.shared-module")
    id("org.jetbrains.kotlin.plugin.serialization")
}

val serializationJson = extensions.getByType<VersionCatalogsExtension>().named("libs")
    .findLibrary("kotlinx-serialization-json").get()

val sharedDirectory: Directory = rootProject.layout.projectDirectory

val generateParityFixtures = tasks.register<GenerateParityFixtures>("generateParityFixtures") {
    description = "把這個模組負責的對照檔寫成測試原始碼"
    val fileNames = ParityFixtures.subjects(project.path).map(ParityFixtures::fileName)
    fixtures.from(fileNames.map { sharedDirectory.file("fixtures/parity/$it") })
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
                implementation(serializationJson)
            }
        }
        iosTest { addParitySupport() }
        named("androidHostTest") { addParitySupport() }
    }
}
