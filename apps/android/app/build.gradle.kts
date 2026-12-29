import com.android.build.api.artifact.SingleArtifact
import com.android.build.api.variant.BuildConfigField
import com.android.build.api.variant.ResValue
import com.android.bundle.Config.BundleConfig
import com.android.bundle.Config.SplitDimension
import com.android.compose.screenshot.tasks.PreviewScreenshotValidationTask
import com.google.firebase.perf.plugin.FirebasePerfExtension
import org.gradle.api.artifacts.component.ComponentIdentifier
import org.gradle.api.artifacts.component.ModuleComponentIdentifier
import org.gradle.api.artifacts.component.ProjectComponentIdentifier
import org.gradle.api.artifacts.result.ResolvedComponentResult
import org.gradle.api.artifacts.result.ResolvedDependencyResult
import org.w3c.dom.Element
import java.util.UUID
import java.util.zip.ZipFile
import javax.inject.Inject
import javax.xml.parsers.DocumentBuilderFactory

plugins {
    id("com.android.application")
    id("com.android.compose.screenshot") version appLibs.versions.composeScreenshot.get()
    // 把 OkHttp 的請求改寫成會量測時間的版本；沒有它就收集不到網路請求的速度
    id("com.google.firebase.firebase-perf") version appLibs.versions.firebasePerfPlugin.get()
    id("org.jetbrains.kotlin.plugin.compose")
    // 返回堆疊的 key 以它序列化
    id("org.jetbrains.kotlin.plugin.serialization") version sharedLibs.versions.kotlin.get()
}

android {
    namespace = "com.leoho.buyledger"
    compileSdk = sharedLibs.versions.androidCompileSdk
        .get()
        .toInt()
    compileSdkMinor = appLibs.versions.androidCompileSdkMinor
        .get()
        .toInt()

    defaultConfig {
        applicationId = "com.leoho.buyledger"
        minSdk = sharedLibs.versions.androidMinSdk
            .get()
            .toInt()
        targetSdk = sharedLibs.versions.androidCompileSdk
            .get()
            .toInt()
        versionCode = 1
        versionName = "3.0.0"
        // 讓測試換掉行程層級的物件，再啟動正式的 MainActivity
        testInstrumentationRunner = "com.leoho.buyledger.testing.BuyLedgerTestRunner"
    }

    androidResources {
        // 系統的個別 App 語言設定依這份清單列出語言；預設語言寫在 `res/resources.properties`
        generateLocaleConfig = true
        // 只留下 App 支援的語言，新增 `values-*` 時也要加在這裡。函式庫另外帶有日文等語言，沒有移除時，
        // 裝置的語言是日文與英文的使用者會看到預設的正體中文，而不是英文。
        // 正體中文放在沒有標示語言的 `values/`，系統要由函式庫的 zh-rTW 才知道 App 支援它，所以也要留下
        localeFilters += listOf("zh-rTW", "en")
    }

    bundle {
        // 語言分開下載時，使用者在 App 內選的語言可能不在裝置上
        language { enableSplit = false }
    }

    buildFeatures {
        // 後端主機與 Firebase 識別碼，內容在 `androidComponents` 設定
        buildConfig = true
        compose = true
        // 收集紀錄的 SDK 從字串資源讀取的識別碼，內容在 `androidComponents` 設定
        resValues = true
    }

    experimentalProperties["android.experimental.enableScreenshotTest"] = true

    signingConfigs {
        // 上傳到 Google Play 的金鑰，檔案放在 repo 以外。四項屬性都有時才建立，其他電腦與 CI 建置的是未簽章的產物
        val uploadKey = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
            .mapNotNull { providers.gradleProperty("buyledger.upload.$it").orNull }
        if (uploadKey.size == 4) {
            create("upload") {
                storeFile = file(uploadKey[0])
                storePassword = uploadKey[1]
                keyAlias = uploadKey[2]
                keyPassword = uploadKey[3]
            }
        }
    }

    buildTypes {
        debug {
            // 只有 release 收集紀錄
            configure<FirebasePerfExtension> { setInstrumentationEnabled(false) }
        }
        release {
            signingConfig = signingConfigs.findByName("upload")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
        // 只給 `:optimized-test` 使用：和 release 一樣縮減，但可以安裝在模擬器上
        create("optimized") {
            initWith(getByName("release"))
            // 測試會清除資料，套件名稱不同才不會動到裝置上正式版的帳本
            applicationIdSuffix = ".optimized"
            signingConfig = signingConfigs.getByName("debug")
            matchingFallbacks += "release"
        }
    }

    // Kotlin 的 jvmTarget 沒有另外設定時沿用 targetCompatibility
    compileOptions {
        sourceCompatibility(sharedLibs.versions.jvmTarget.get())
        targetCompatibility(sharedLibs.versions.jvmTarget.get())
    }

    sourceSets {
        // 名稱排序的測試讀取共用的對照檔，不另存一份
        getByName("androidTest") {
            assets.directories += "../../../shared/fixtures/parity"
        }
        // 除錯用的 App Check 驗證方式，不進 release
        listOf("debug", "optimized").forEach {
            getByName(it) { kotlin.directories += "src/appCheckDebug/kotlin" }
        }
    }

    lint {
        error += listOf("MissingTranslation", "UnusedResources")
    }
}

dependencies {
    implementation("com.leoho.buyledger.shared:bridge")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:${sharedLibs.versions.coroutines.get()}")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-play-services:${sharedLibs.versions.coroutines.get()}")
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-core:${sharedLibs.versions.serialization.get()}")

    implementation(appLibs.leokit)
    implementation(platform(appLibs.compose.bom))
    implementation(appLibs.compose.foundation)
    // 只用在 LeoKit 沒有的元件
    implementation(appLibs.compose.material3)
    implementation(appLibs.compose.ui)
    implementation(appLibs.compose.ui.tooling.preview)
    implementation(appLibs.androidx.activity.compose)
    implementation(appLibs.androidx.appcompat)
    implementation(appLibs.androidx.biometric)
    implementation(appLibs.androidx.datastore.preferences)
    implementation(appLibs.androidx.lifecycle.process)
    implementation(appLibs.androidx.lifecycle.runtime.compose)
    implementation(appLibs.androidx.lifecycle.viewmodel.compose)
    implementation(appLibs.androidx.lifecycle.viewmodel.navigation3)
    implementation(appLibs.androidx.navigation3.runtime)
    implementation(appLibs.androidx.navigation3.ui)
    // 保存使用者自填的金鑰
    implementation(appLibs.google.blockstore)
    implementation(platform(appLibs.firebase.bom))
    // 向後端證明請求來自這個 App
    implementation(appLibs.firebase.appcheck.playintegrity)
    // 使用者同意後收集使用情形、當機與執行速度的紀錄
    implementation(appLibs.firebase.analytics)
    implementation(appLibs.firebase.crashlytics)
    implementation(appLibs.firebase.perf)
    implementation(appLibs.google.play.integrity)
    implementation(sharedLibs.ktor.client.okhttp)
    // 呼叫供應商產生 AI 摘要
    implementation(appLibs.lkaikit)

    debugImplementation(appLibs.firebase.appcheck.debug)
    "optimizedImplementation"(appLibs.firebase.appcheck.debug)

    debugImplementation(appLibs.compose.ui.tooling)
    // 在 Debug 的 manifest 宣告沒有內容的 `ComponentActivity`，測試用它放自己的畫面
    debugImplementation(appLibs.compose.ui.test.manifest)

    screenshotTestImplementation(platform(appLibs.compose.bom))
    screenshotTestImplementation(appLibs.compose.screenshot.api)
    screenshotTestImplementation(appLibs.compose.ui.tooling)

    testImplementation("org.jetbrains.kotlin:kotlin-test-junit:${sharedLibs.versions.kotlin.get()}")
    testImplementation(sharedLibs.kotlinx.coroutines.test)
    testImplementation(sharedLibs.kotlinx.serialization.json)
    testImplementation(sharedLibs.ktor.client.mock)

    androidTestImplementation("org.jetbrains.kotlin:kotlin-test-junit:${sharedLibs.versions.kotlin.get()}")
    // 種子資料與讀寫失敗的替身，不進 App
    androidTestImplementation("com.leoho.buyledger.shared:debug-support")
    androidTestImplementation(platform(appLibs.compose.bom))
    androidTestImplementation(appLibs.compose.ui.test.junit4)
    androidTestImplementation(appLibs.androidx.test.core)
    androidTestImplementation(appLibs.androidx.test.espresso.core)
    androidTestImplementation(sharedLibs.androidx.test.runner)
}

// 測試讀取這些檔案，編譯結果沒有改變時也要重新執行
tasks.withType<Test>().configureEach {
    // 顯示格式、導覽、偏好設定與 AI 摘要失敗分類共用的案例表
    inputs
        .file("../../../shared/fixtures/platform/formatting-cases.json")
        .withPropertyName("formattingCases")
        .withPathSensitivity(PathSensitivity.NONE)
    inputs
        .file("../../../shared/fixtures/platform/ai-summary-failure-cases.json")
        .withPropertyName("aiSummaryFailureCases")
        .withPathSensitivity(PathSensitivity.NONE)
    inputs
        .file("../../../shared/fixtures/platform/navigation-cases.json")
        .withPropertyName("navigationCases")
        .withPathSensitivity(PathSensitivity.NONE)
    inputs
        .file("../../../shared/fixtures/platform/preferences-cases.json")
        .withPropertyName("preferencesCases")
        .withPathSensitivity(PathSensitivity.NONE)
    // 和 Android 的字串資源比對的 iOS 文字
    inputs
        .file("../../ios/BuyLedger/Resources/Localizable.xcstrings")
        .withPropertyName("iosStringCatalog")
        .withPathSensitivity(PathSensitivity.NONE)
    // 以名稱使用 App 字串資源的測試
    inputs
        .files(fileTree("../optimized-test/src"))
        .withPropertyName("optimizedTestSources")
        .withPathSensitivity(PathSensitivity.RELATIVE)
    // 掃描的原始碼、字串資源、截圖測試與建置設定；其他測試的來源集與截圖的參考圖沒有測試讀取
    val scannedSources = fileTree("src") { exclude("androidTest*/", "test*/", "screenshotTestDebug/") }
    inputs
        .files(scannedSources, "build.gradle.kts", "../build.gradle.kts")
        .withPropertyName("scannedSources")
        .withPathSensitivity(PathSensitivity.RELATIVE)
}

// macOS 與 Linux 畫出的文字邊緣有幾個像素的差異；這個比例容得下它們，改動一個數字仍然會失敗
tasks.withType<PreviewScreenshotValidationTask>().configureEach {
    testEngineInput.threshold = 0.00002f
}

/** 檢查 release 沒有包含只給 Debug 建置與測試使用的共用模組與函式庫，而且 Ktor 只有一個版本；直接與間接的依賴都算 */
@DisableCachingByDefault(because = "只讀取依賴的清單，沒有輸出")
abstract class CheckReleaseModules : DefaultTask() {

    /** release 執行時的依賴 */
    @get:Input
    abstract val rootComponent: Property<ResolvedComponentResult>

    /** 不可以出現的模組，路徑從整個組合建置開始算 */
    @get:Input
    abstract val debugOnlyModules: SetProperty<String>

    /** 不可以出現的函式庫，寫成 `<group>:<名稱>` */
    @get:Input
    abstract val debugOnlyLibraries: SetProperty<String>

    /** 一定會出現的模組；找不到代表路徑的寫法已經改變，檢查不再有效 */
    @get:Input
    abstract val expectedModule: Property<String>

    /** 一定會出現的函式庫，用途和 [expectedModule] 相同 */
    @get:Input
    abstract val expectedLibrary: Property<String>

    /** 其中全部的函式庫要使用相同版本的 group；由不同的依賴帶進來，版本不同時編譯得過，執行時才失敗 */
    @get:Input
    abstract val singleVersionGroup: Property<String>

    /**
     * 執行檢查
     *
     * @throws GradleException 包含不可以出現的模組或函式庫、找不到一定會出現的，或 [singleVersionGroup] 不是一個版本時
     */
    @TaskAction
    fun check() {
        val identifiers = collectIdentifiers()
        val components = identifiers
            .mapNotNull { id ->
                when (id) {
                    is ProjectComponentIdentifier -> id.buildTreePath
                    is ModuleComponentIdentifier -> "${id.group}:${id.module}"
                    else -> null
                }
            }.toSet()
        listOf(expectedModule.get(), expectedLibrary.get()).filterNot { it in components }.forEach {
            throw GradleException("release 的依賴裡找不到 $it，請更新 CheckReleaseModules 使用的寫法")
        }
        val included = components.intersect(debugOnlyModules.get() + debugOnlyLibraries.get())
        if (included.isNotEmpty()) {
            throw GradleException(
                "release 不可以包含 ${included.joinToString("、")}，改用 debugImplementation 或 androidTestImplementation",
            )
        }
        val librariesByVersion = identifiers
            .filterIsInstance<ModuleComponentIdentifier>()
            .filter { it.group == singleVersionGroup.get() }
            .groupBy({ it.version }, { it.module })
        if (librariesByVersion.size != 1) {
            throw GradleException(
                "${singleVersionGroup.get()} 的函式庫要是同一個版本，目前是 $librariesByVersion，" +
                    "讓 shared/ 的版本目錄和帶進它的函式庫一致",
            )
        }
    }

    /**
     * 走過全部的依賴
     *
     * @return 其中每一個專案模組與函式庫的識別
     */
    private fun collectIdentifiers(): List<ComponentIdentifier> {
        val visited = mutableSetOf(rootComponent.get())
        val pending = ArrayDeque(visited)
        while (pending.isNotEmpty()) {
            pending
                .removeFirst()
                .dependencies
                .filterIsInstance<ResolvedDependencyResult>()
                .map { it.selected }
                .filter { visited.add(it) }
                .forEach { pending.addLast(it) }
        }
        return visited.map { it.id }
    }
}

/** 檢查上架用的 release 有後端主機與 Firebase 識別碼，而且不是測試環境的主機；訊息只寫屬性名稱，不寫內容 */
@DisableCachingByDefault(because = "只讀取設定，沒有輸出")
abstract class CheckBackendSettings : DefaultTask() {

    /** 每個 Gradle 屬性的內容，沒有設定時是空字串 */
    @get:Input
    abstract val settings: MapProperty<String, String>

    /** [settings] 裡內容是主機名稱的屬性 */
    @get:Input
    abstract val hostProperty: Property<String>

    /** 測試環境的主機名稱使用的屬性 */
    @get:Input
    abstract val testHostProperty: Property<String>

    /** [testHostProperty] 的內容，沒有設定時是空字串 */
    @get:Input
    abstract val testHost: Property<String>

    /**
     * 執行檢查
     *
     * @throws GradleException 缺少任何一項設定、不是完整的主機名稱，或和測試環境的主機相同時
     */
    @TaskAction
    fun check() {
        val missing = settings.get().filterValues { it.isEmpty() }.keys
        if (missing.isNotEmpty()) {
            throw GradleException("上架用的 release 缺少 Gradle 屬性 ${missing.sorted().joinToString("、")}")
        }
        val host = settings.get().getValue(hostProperty.get())
        // 以點分開的每一段，頭尾都是英數字
        val label = "[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?"
        if (!host.matches(Regex("$label(\\.$label)+"))) {
            throw GradleException(
                "${hostProperty.get()} 只能是完整的主機名稱，例如 `api.example.com`，不含 `https://`、連接埠與路徑",
            )
        }
        if (testHost.get().isEmpty()) {
            logger.warn("沒有設定 ${testHostProperty.get()}，沒有確認 ${hostProperty.get()} 不是測試環境的主機")
        }
        if (host.equals(testHost.get(), ignoreCase = true)) {
            throw GradleException("${hostProperty.get()} 和 ${testHostProperty.get()} 相同，上架的 App 會連到測試環境")
        }
    }
}

/** 檢查上架用的 AAB 沒有 AI 供應商的金鑰，也沒有把語言分開下載；訊息只寫檔案名稱，不寫內容 */
@DisableCachingByDefault(because = "只讀取 AAB，沒有輸出")
abstract class CheckPlayBundle : DefaultTask() {

    /** 要檢查的 AAB */
    @get:InputFile
    @get:PathSensitive(PathSensitivity.NONE)
    abstract val bundle: RegularFileProperty

    /** 這次建置是否也檢查了後端設定 */
    @get:Input
    abstract val hasCheckedBackendSettings: Property<Boolean>

    /**
     * 執行檢查；沒有檢查後端設定時另外警告
     *
     * @throws GradleException 任何一個檔案含有 Anthropic 金鑰的開頭，或沒有關閉語言分割時
     */
    @TaskAction
    fun check() {
        ZipFile(bundle.get().asFile).use { archive ->
            val files = findCredentialFiles(archive)
            if (files.isNotEmpty()) {
                throw GradleException("AAB 含有 Anthropic 的金鑰，不可以上傳：${files.joinToString("、")}")
            }
            if (!isLanguageSplitDisabled(archive)) {
                throw GradleException("AAB 沒有關閉語言分割，在 App 內切換語言可能沒有效果；設定 `bundle.language.enableSplit`")
            }
        }
        if (!hasCheckedBackendSettings.get()) {
            logger.warn("這份 AAB 沒有檢查後端設定，不可以上傳；要上傳時加上 -PrequireBackendSettings=true")
        }
    }

    /**
     * 找出含有金鑰的檔案
     *
     * @param archive AAB 的內容
     * @return 檔案在 AAB 裡的路徑；沒有金鑰時是空的
     */
    private fun findCredentialFiles(archive: ZipFile): List<String> = archive
        .entries()
        .asSequence()
        .filter { entry ->
            // 金鑰只有 ASCII 字元，在程式碼、資源與函式庫裡都是一個字元一個位元組
            val content = archive.getInputStream(entry).use { it.readBytes() }
            "sk-ant-" in content.toString(Charsets.ISO_8859_1)
        }.map { it.name }
        .toList()

    /**
     * 讀取 Google Play 產生 APK 時使用的設定，確認每一種語言都放在一起；沒有寫明時，Google Play 會分開
     *
     * @param archive AAB 的內容
     * @return 寫明不依語言分割時為 `true`
     * @throws GradleException 找不到這份設定時
     */
    private fun isLanguageSplitDisabled(archive: ZipFile): Boolean {
        val entry = archive.getEntry("BundleConfig.pb")
            ?: throw GradleException("AAB 裡找不到 BundleConfig.pb，請更新 CheckPlayBundle 讀取的位置")
        // 格式由 bundletool 定義，AGP 也以它建置 AAB，所以不用另外加依賴
        val config = archive.getInputStream(entry).use { BundleConfig.parseFrom(it) }
        return config.optimizations.splitsConfig.splitDimensionList
            .any { it.value == SplitDimension.Value.LANGUAGE && it.negate }
    }
}

/** 檢查 release 合併後的 manifest 不使用廣告識別碼，而且使用者同意之前不啟動 Firebase，也不收集任何紀錄；函式庫也會寫入 manifest */
@DisableCachingByDefault(because = "只讀取 manifest，沒有輸出")
abstract class CheckReleasePrivacy : DefaultTask() {

    /** 合併後的 manifest */
    @get:InputFile
    @get:PathSensitive(PathSensitivity.NONE)
    abstract val manifest: RegularFileProperty

    /** 不可以出現的權限 */
    @get:Input
    abstract val forbiddenPermissions: SetProperty<String>

    /** 不可以出現的 provider */
    @get:Input
    abstract val forbiddenProviders: SetProperty<String>

    /** 一定要寫成 `false` 的設定 */
    @get:Input
    abstract val disabledSettings: SetProperty<String>

    /**
     * 執行檢查
     *
     * @throws GradleException 有不可以出現的權限或 provider，或任何一個設定不是 `false` 時
     */
    @TaskAction
    fun check() {
        val document = DocumentBuilderFactory.newInstance().newDocumentBuilder().parse(manifest.get().asFile)
        val elements = document.getElementsByTagName("*").let { nodes ->
            (0 until nodes.length).map { nodes.item(it) as Element }
        }
        val permissions = elements
            .filter { it.tagName.startsWith("uses-permission") }
            .map { it.getAttribute("android:name") }
            .filter { it in forbiddenPermissions.get() }
        if (permissions.isNotEmpty()) {
            throw GradleException(
                "release 不可以要求 ${permissions.joinToString("、")}，在 AndroidManifest.xml 以 tools:node=\"remove\" 移除",
            )
        }
        val providers = elements
            .filter { it.tagName == "provider" }
            .map { it.getAttribute("android:name") }
            .filter { it in forbiddenProviders.get() }
        if (providers.isNotEmpty()) {
            throw GradleException(
                "release 不可以有 ${providers.joinToString("、")}，它會在使用者同意之前啟動 Firebase；" +
                    "在 AndroidManifest.xml 以 tools:node=\"remove\" 移除",
            )
        }
        val settings = elements
            .filter { it.tagName == "meta-data" }
            .associate { it.getAttribute("android:name") to it.getAttribute("android:value") }
        val enabled = disabledSettings.get().filter { settings[it] != "false" }
        if (enabled.isNotEmpty()) {
            throw GradleException("AndroidManifest.xml 的 ${enabled.joinToString("、")} 要是 false，使用者同意之前才不會收集")
        }
    }
}

/**
 * 把 AAB 裡的 mapping 上傳到 Crashlytics，縮減過的程式當機時才看得到原本的類別與行號
 *
 * mapping 由 AAB 取出，所以一定和那份 AAB 的程式相同
 */
@DisableCachingByDefault(because = "上傳到外部服務，每次都要執行")
abstract class UploadCrashlyticsMapping @Inject constructor(private val execOperations: ExecOperations) :
    DefaultTask() {

    /** 要上傳到 Google Play 的 AAB */
    @get:InputFile
    @get:PathSensitive(PathSensitivity.NONE)
    abstract val bundle: RegularFileProperty

    /** Firebase 的上傳工具 */
    @get:Classpath
    abstract val tools: ConfigurableFileCollection

    /** Android App 的 App ID，沒有設定時是空字串 */
    @get:Input
    abstract val googleAppId: Property<String>

    /** 保存 [googleAppId] 的 Gradle 屬性 */
    @get:Input
    abstract val googleAppIdProperty: Property<String>

    /** 寫在 App 裡的 mapping 編號 */
    @get:Input
    abstract val mappingFileId: Property<String>

    /**
     * 取出 mapping 並上傳
     *
     * @throws GradleException 沒有設定 App ID，或 AAB 裡沒有 mapping 時
     */
    @TaskAction
    fun upload() {
        if (googleAppId.get().isEmpty()) throw GradleException("缺少 Gradle 屬性 ${googleAppIdProperty.get()}")
        val mapping = temporaryDir.resolve("mapping.txt")
        ZipFile(bundle.get().asFile).use { archive ->
            val entry = archive.getEntry("BUNDLE-METADATA/com.android.tools.build.obfuscation/proguard.map")
                ?: throw GradleException("AAB 裡找不到 proguard.map，請更新 UploadCrashlyticsMapping 讀取的位置")
            archive.getInputStream(entry).use { input -> mapping.outputStream().use { input.copyTo(it) } }
        }
        execOperations.javaexec {
            classpath = tools
            mainClass = "com.google.firebase.crashlytics.buildtools.Buildtools"
            workingDir = temporaryDir
            args("-uploadMappingFile", mapping.path)
            args("-googleAppId", googleAppId.get())
            args("-mappingFileId", mappingFileId.get())
        }
    }
}

/**
 * 讀取開關用的 Gradle 屬性；其他寫法不當成 `false`，否則漏寫 `=true` 時會無聲略過
 *
 * @param name 屬性名稱
 * @return 屬性是 `true` 時為 `true`，沒有設定時為 `false`
 * @throws GradleException 內容不是 `true` 也不是 `false` 時
 */
fun switchProperty(name: String): Boolean = when (providers.gradleProperty(name).orNull) {
    null, "false" -> false
    "true" -> true
    else -> throw GradleException("$name 只能是 true 或 false，例如 -P$name=true")
}

/** 上傳 mapping 的工具，不進 App */
val crashlyticsTools = configurations.create("crashlyticsTools") { isCanBeConsumed = false }

dependencies {
    crashlyticsTools(appLibs.firebase.crashlytics.buildtools)
}

androidComponents {
    // 值不是機密，但不寫進公開的 repo；沒有設定時是空字串，執行時需要後端的功能會顯示失敗
    val firebaseProperties = mapOf(
        "FIREBASE_PROJECT_ID" to "buyledger.firebase.projectId",
        "FIREBASE_PROJECT_NUMBER" to "buyledger.firebase.projectNumber",
        "FIREBASE_APP_ID" to "buyledger.firebase.appId",
        "FIREBASE_API_KEY" to "buyledger.firebase.apiKey",
    )
    val firebaseAppIdProperty = firebaseProperties.getValue("FIREBASE_APP_ID")
    val productionHostProperty = "buyledger.backend.productionHost"
    val testBackendHostProperty = "buyledger.backend.testHost"

    // 開發與 CI 的建置不需要這些設定，只有上架用的建置要求
    val requiresBackendSettings = switchProperty("requireBackendSettings")

    // `:optimized-test` 每個測試都清除資料，連到後端會一直換成沒有登記過的 debug token；手動確認時才需要後端
    val connectsOptimizedToBackend = switchProperty("optimizedUsesBackend")

    onVariants { variant ->
        val hostProperty = if (variant.buildType == "release") productionHostProperty else testBackendHostProperty
        val hasBackend = variant.buildType != "optimized" || connectsOptimizedToBackend
        (firebaseProperties + ("BACKEND_HOST" to hostProperty)).forEach { (field, property) ->
            val value = if (hasBackend) {
                providers.gradleProperty(property).orElse("").map { it.trim() }
            } else {
                providers.provider { "" }
            }
            variant.buildConfigFields?.put(
                field,
                value.map {
                    val escaped = it.replace("\\", "\\\\").replace("\"", "\\\"")
                    BuildConfigField("String", "\"$escaped\"", null)
                },
            )
        }
    }

    onVariants(selector().withBuildType("release")) { variant ->
        // Crashlytics 啟動時一定要讀到，否則 App 會當掉；同一個版號每次建置都相同，才不影響建置快取
        val mappingFileId =
            variant.applicationId.zip(variant.outputs.first().versionCode) { applicationId, versionCode ->
                UUID.nameUUIDFromBytes("$applicationId:$versionCode".toByteArray()).toString().replace("-", "")
            }
        variant.resValues.put(
            variant.makeResValueKey("string", "com.google.firebase.crashlytics.mapping_file_id"),
            mappingFileId.map { ResValue(it, null) },
        )
        // Analytics 只從資源讀取 App ID，和 `BuildConfig` 使用同一個 Gradle 屬性
        val firebaseAppId = providers.gradleProperty(firebaseAppIdProperty).orElse("").map { it.trim() }
        if (firebaseAppId.get().isNotEmpty()) {
            variant.resValues.put(
                variant.makeResValueKey("string", "google_app_id"),
                firebaseAppId.map { ResValue(it, null) },
            )
        }

        val checkReleaseModules = tasks.register<CheckReleaseModules>("checkReleaseModules") {
            group = LifecycleBasePlugin.VERIFICATION_GROUP
            description = "檢查 release 沒有包含只給 Debug 建置與測試使用的共用模組與函式庫，而且 Ktor 只有一個版本"
            rootComponent = variant.runtimeConfiguration.incoming.resolutionResult.rootComponent
            // 和 `shared/` 的 `ModuleLayers` 標為 `isDebugOnly` 的模組相同
            debugOnlyModules = setOf(":shared:debug-support", ":shared:interop-probe")
            expectedModule = ":shared:bridge"
            debugOnlyLibraries = setOf("com.google.firebase:firebase-appcheck-debug")
            expectedLibrary = "com.google.firebase:firebase-appcheck-playintegrity"
            // engine 由 App 宣告，HttpClient 由共用模組與 LKAIKit 帶進來
            singleVersionGroup = "io.ktor"
        }
        // 每次建置 release 之前都檢查，不依賴 CI 有沒有列出這個任務
        tasks.named { it == "preReleaseBuild" }.configureEach { dependsOn(checkReleaseModules) }
        tasks.check { dependsOn(checkReleaseModules) }

        val checkBackendSettings = tasks.register<CheckBackendSettings>("checkBackendSettings") {
            group = LifecycleBasePlugin.VERIFICATION_GROUP
            description = "檢查上架用的 release 有後端主機與 Firebase 識別碼，而且不是測試環境的主機"
            (firebaseProperties.values + productionHostProperty).forEach { property ->
                settings.put(property, providers.gradleProperty(property).orElse("").map { it.trim() })
            }
            hostProperty = productionHostProperty
            testHostProperty = testBackendHostProperty
            testHost = providers.gradleProperty(testBackendHostProperty).orElse("").map { it.trim() }
        }
        if (requiresBackendSettings) {
            tasks.named { it == "preReleaseBuild" }.configureEach { dependsOn(checkBackendSettings) }
        }

        val checkReleasePrivacy = tasks.register<CheckReleasePrivacy>("checkReleasePrivacy") {
            group = LifecycleBasePlugin.VERIFICATION_GROUP
            description = "檢查 release 不使用廣告識別碼，而且使用者同意之前不啟動 Firebase，也不收集任何紀錄"
            manifest = variant.artifacts.get(SingleArtifact.MERGED_MANIFEST)
            forbiddenPermissions = setOf(
                "com.google.android.gms.permission.AD_ID",
                "android.permission.ACCESS_ADSERVICES_AD_ID",
                "android.permission.ACCESS_ADSERVICES_ATTRIBUTION",
            )
            // 字串資源有 `google_app_id`，留著它就會建立預設的 FirebaseApp
            forbiddenProviders = setOf("com.google.firebase.provider.FirebaseInitProvider")
            disabledSettings = setOf(
                "firebase_analytics_collection_enabled",
                "firebase_crashlytics_collection_enabled",
                "firebase_performance_collection_enabled",
                "google_analytics_adid_collection_enabled",
            )
        }
        tasks.check { dependsOn(checkReleasePrivacy) }

        val checkPlayBundle = tasks.register<CheckPlayBundle>("checkPlayBundle") {
            group = LifecycleBasePlugin.VERIFICATION_GROUP
            description = "建置 Release AAB，並檢查裡面沒有 AI 供應商的金鑰，也沒有把語言分開下載"
            bundle = variant.artifacts.get(SingleArtifact.BUNDLE)
            hasCheckedBackendSettings = requiresBackendSettings
            // `preReleaseBuild` 是 AGP 內部的任務，改名時上面的接法會無聲失效，所以要上架的 AAB 直接依賴這些檢查
            dependsOn(checkReleaseModules, checkReleasePrivacy)
            if (requiresBackendSettings) dependsOn(checkBackendSettings)
        }

        tasks.register<UploadCrashlyticsMapping>("uploadCrashlyticsMapping") {
            group = PublishingPlugin.PUBLISH_TASK_GROUP
            description = "把 Release AAB 的 mapping 上傳到 Crashlytics；和 checkPlayBundle 在同一個指令執行，再上傳那份 AAB"
            bundle = variant.artifacts.get(SingleArtifact.BUNDLE)
            tools.from(crashlyticsTools)
            googleAppId = firebaseAppId
            googleAppIdProperty = firebaseAppIdProperty
            this.mappingFileId = mappingFileId
            // 同一個指令執行兩者時，檢查沒有通過就不上傳
            mustRunAfter(checkPlayBundle)
        }
    }
}
