import java.util.Properties

plugins {
    base
    id("com.android.application") version sharedLibs.versions.agp.get() apply false
    id("com.android.test") version sharedLibs.versions.agp.get() apply false
    // 只為了以共用模組的 Kotlin 版本取代 AGP 內建的版本；`:app` 不可套用它，套用時建置直接失敗
    id("org.jetbrains.kotlin.android") version sharedLibs.versions.kotlin.get() apply false
    id("org.jetbrains.kotlin.plugin.compose") version sharedLibs.versions.kotlin.get() apply false
}

/** 比對 Android App 與共用模組的 Gradle 版本，以及執行 Gradle 的 JDK 版本 */
@DisableCachingByDefault(because = "只讀取設定檔，沒有輸出")
abstract class CheckBuildVersions : DefaultTask() {

    /** Android App 的 `gradle-wrapper.properties` */
    @get:InputFile
    @get:PathSensitive(PathSensitivity.NONE)
    abstract val appWrapper: RegularFileProperty

    /** 共用模組的 `gradle-wrapper.properties` */
    @get:InputFile
    @get:PathSensitive(PathSensitivity.NONE)
    abstract val sharedWrapper: RegularFileProperty

    /** Android App 的 `gradle-daemon-jvm.properties` */
    @get:InputFile
    @get:PathSensitive(PathSensitivity.NONE)
    abstract val appDaemonJvm: RegularFileProperty

    /** 共用模組的 `gradle-daemon-jvm.properties` */
    @get:InputFile
    @get:PathSensitive(PathSensitivity.NONE)
    abstract val sharedDaemonJvm: RegularFileProperty

    /**
     * 執行比對
     *
     * @throws GradleException 有版本不同，或讀不到版本時；訊息列出兩邊的值
     */
    @TaskAction
    fun check() {
        val differences = listOfNotNull(
            difference("Gradle 版本", "distributionUrl", appWrapper, sharedWrapper),
            difference("Gradle 的 SHA-256", "distributionSha256Sum", appWrapper, sharedWrapper),
            difference("執行 Gradle 的 JDK", "toolchainVersion", appDaemonJvm, sharedDaemonJvm),
        )
        if (differences.isNotEmpty()) {
            throw GradleException(
                differences.joinToString("\n", prefix = "apps/android 與 shared 的建置版本要相同：\n") { "- $it" },
            )
        }
    }

    /**
     * 比對兩個檔案的同一個設定
     *
     * @param title 說明這個設定的文字
     * @param key 設定的名稱
     * @param appFile Android App 的檔案
     * @param sharedFile 共用模組的檔案
     * @return 列出兩邊的值的說明；相同時為 `null`
     * @throws GradleException 其中一個檔案沒有這個設定時
     */
    private fun difference(
        title: String,
        key: String,
        appFile: RegularFileProperty,
        sharedFile: RegularFileProperty,
    ): String? {
        val (appValue, sharedValue) = listOf(appFile, sharedFile).map { read(key, it.get().asFile) }
        return if (appValue == sharedValue) null else "$title：apps/android 是 $appValue，shared 是 $sharedValue"
    }

    /**
     * 讀取一個設定
     *
     * @param key 設定的名稱
     * @param file 要讀取的檔案
     * @return 設定的值；下載網址只取 `gradle-` 之後的版本與種類，例如 `9.8.1-bin`
     * @throws GradleException 檔案沒有這個設定時
     */
    private fun read(key: String, file: File): String {
        val properties = Properties().apply { file.inputStream().use { load(it) } }
        val value = properties.getProperty(key) ?: throw GradleException("${file.path} 沒有 $key")
        return value.substringAfterLast("/gradle-").removeSuffix(".zip")
    }
}

val checkBuildVersions = tasks.register<CheckBuildVersions>("checkBuildVersions") {
    group = LifecycleBasePlugin.VERIFICATION_GROUP
    description = "檢查 Gradle 與 JDK 的版本和共用模組相同"
    val sharedDirectory = layout.projectDirectory.dir("../../shared")
    appWrapper = layout.projectDirectory.file("gradle/wrapper/gradle-wrapper.properties")
    sharedWrapper = sharedDirectory.file("gradle/wrapper/gradle-wrapper.properties")
    appDaemonJvm = layout.projectDirectory.file("gradle/gradle-daemon-jvm.properties")
    sharedDaemonJvm = sharedDirectory.file("gradle/gradle-daemon-jvm.properties")
}

tasks.check {
    dependsOn(checkBuildVersions)
    // 建置 `:app` 不會執行共用模組的檢查
    dependsOn(gradle.includedBuild("shared").task(":checkModuleLayers"))
}
