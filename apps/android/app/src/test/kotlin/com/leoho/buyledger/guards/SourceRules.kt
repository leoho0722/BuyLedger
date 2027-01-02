package com.leoho.buyledger.guards

import java.io.File

/** [SOURCE_ROOT] 以外會進 App 的程式，路徑從 `src/` 開始；規則掃描不到，所以只放依建置種類不同的這一個函式 */
internal val variantSources = listOf("appCheckDebug", "release")
    .map { "$it/kotlin/com/leoho/buyledger/platform/backend/AppCheckProviders.kt" }

/** App 的套件對應的目錄，[SourceRule] 的路徑都從這裡開始 */
internal const val SOURCE_ROOT = "src/main/kotlin/com/leoho/buyledger"

/**
 * 一個只有特定目錄或檔案可以使用的寫法，例如 API 或匯入的套件
 *
 * App 只有一個模組，分層靠套件名稱，放錯地方也能編譯，所以掃描原始碼
 *
 * @property reason 不可以在其他地方使用的理由，失敗時顯示
 * @property pattern 要找的寫法；比對前已經以 [codeOf] 去掉註解與字串，字串樣板裡的程式仍會檢查
 * @property sample 違反規則的一行程式，用來確認 [pattern] 找得到
 * @property directory 只檢查路徑以此開頭的檔案，例如目錄 `ui/`；空字串代表整個 App
 * @property excludedDirectory [directory] 裡可以使用、不檢查的目錄，例如 `ui/designsystem/`；沒有時為 `null`
 * @property allowedFiles 可以使用的檔案；檔案不再使用時要一起移除
 */
internal class SourceRule(
    val reason: String,
    val pattern: Regex,
    val sample: String,
    val directory: String = "",
    val excludedDirectory: String? = null,
    val allowedFiles: Set<String> = emptySet(),
)

/** `ui/` 裡各層可以匯入的方向，由下而上 */
private val importRules = listOf(
    SourceRule(
        reason = "格式化是最下層，不依賴畫面、導覽與設計系統",
        pattern = Regex("""\bcom\.leoho\.buyledger\.ui\.(?!format\b)"""),
        sample = "import com.leoho.buyledger.ui.components.titleId",
        directory = "ui/format/",
    ),
    SourceRule(
        reason = "導覽與設計系統都依賴視窗的登記，它不可以反過來依賴它們",
        pattern = Regex("""\bcom\.leoho\.buyledger\.ui\.(?!overlay\b)"""),
        sample = "import com.leoho.buyledger.ui.navigation.AppCoordinator",
        directory = "ui/overlay/",
    ),
    SourceRule(
        reason = "導覽只管理返回堆疊與 Store 的生命週期，不認得任何一個功能的畫面，也不使用設計系統",
        pattern = Regex("""\bcom\.leoho\.buyledger\.ui\.(?!(?:navigation|overlay)\b)"""),
        sample = "import com.leoho.buyledger.ui.orders.list.OrdersRoute",
        directory = "ui/navigation/",
    ),
    SourceRule(
        reason = "設計系統的元件只收自己的資料型別，認得領域的元件放 ui/components/；比對名稱的 nameKey 除外",
        pattern = Regex(
            """\bcom\.leoho\.buyledger\.(?!R\b|ui\.(?:designsystem|format|overlay)\b|shared\.coremodel\.nameKey\b)""",
        ),
        sample = "import com.leoho.buyledger.shared.presentation.insights.InsightsOrderHeatmap",
        directory = "ui/designsystem/",
    ),
    SourceRule(
        reason = "多個功能共用的元件不可以依賴其中一個功能或導覽",
        pattern = Regex("""\bcom\.leoho\.buyledger\.ui\.(?!(?:components|designsystem|format|overlay)\b)"""),
        sample = "import com.leoho.buyledger.ui.lookups.LookupRowItem",
        directory = "ui/components/",
    ),
)

/** `ui/` 裡每個功能的目錄；依實際的目錄列出，新增功能時自動檢查。`ui/app/` 組裝全部的功能，不算在內 */
private val featureDirectories = File(SOURCE_ROOT, "ui")
    .listFiles()
    .orEmpty()
    .filter { it.isDirectory }
    .map { "ui/${it.name}/" }
    .sorted() - importRules.map { it.directory }.toSet() - "ui/app/"

/** 功能只能匯入下層與自己，每個功能一條 */
private val featureRules = featureDirectories.map { directory ->
    val ownPackage = directory.removeSurrounding("ui/", "/")
    SourceRule(
        reason = "功能之間不互相匯入，多個功能共用的元件放 ui/components/；全部的功能由 ui/app/ 組裝",
        pattern = Regex(
            """\bcom\.leoho\.buyledger\.ui\.(?!(?:components|designsystem|format|navigation|overlay|$ownPackage)\b)""",
        ),
        sample = "import com.leoho.buyledger.ui.app.AppScreen",
        directory = directory,
    )
}

/** 開啟選單、對話框、sheet 與其他視窗的寫法 */
private val windowPattern = Regex(
    """\b(?:LK(?:Menu|Dialog|Sheet)|(?:Basic)?AlertDialog|Dialog|(?:Date|Time)PickerDialog""" +
        """|ModalBottomSheet|(?:Exposed)?DropdownMenu|Popup)\s*[({]""",
)

/** 登記視窗顯示期間的寫法 */
private val registrationPattern = Regex("""\bTrackPresentation\s*\(""")

/** 一個型別名稱的讀取，例如 `javaClass.name` 與 `::class.simpleName` */
private const val TYPE_NAME =
    """(?:javaClass|java|class)\s*\??\s*\.\s*(?:name|simpleName|canonicalName|qualifiedName|typeName)\b"""

/** 收鍵盤不可以攔截整個視窗的觸控，也不可以用型別名稱辨認系統的介面 */
internal val keyboardInterceptionRules = listOf(
    SourceRule(
        reason = "不在視窗層級攔截觸控：收鍵盤要列舉每一個不該收起的介面，漏掉時不會有任何錯誤",
        pattern = Regex(
            """\b(?:dispatchTouchEvent|onInterceptTouchEvent|onTouchEvent|onUserInteraction|setOnTouchListener""" +
                """|OnTouchListener|motionEventSpy|pointerInteropFilter)\b""" +
                """|\bWindow\s*\.\s*Callback\b|\bwindow\s*\??\.\s*callback\b""",
        ),
        sample = "override fun dispatchTouchEvent(event: MotionEvent): Boolean {",
    ),
    SourceRule(
        reason = "比內容先收到觸控只用來分辨使用者的拖曳，而且只觀察；不可以用它決定點在哪裡要收鍵盤",
        pattern = Regex("""\bPointerEventPass\s*\.\s*Initial\b"""),
        sample = "awaitPointerEvent(PointerEventPass.Initial)",
        allowedFiles = setOf("ui/designsystem/KeyboardDismissal.kt"),
    ),
    SourceRule(
        reason = "不以型別名稱辨認系統或函式庫的介面：非公開的名稱隨版本改變，比對不到時不會有任何錯誤",
        pattern = Regex(
            """\bClass\s*\.\s*forName\b""" +
                // 名稱在比較的左邊，中間可以先轉換大小寫
                """|\b$TYPE_NAME(?:\s*\??\.\s*\w+\(\s*\))*""" +
                """\s*(?:[!=]=|!?\bin\b|\??\.\s*(?:contains|startsWith|endsWith|equals|matches)\b)""" +
                // 名稱在比較的右邊，或是拿去查清單；串接可以在點之前換行
                """|(?:[!=]=|\bcontains(?:Key)?\s*\()\s*(?:[\w.:?!]|\s+(?=\??\.))*\b$TYPE_NAME""" +
                """|\bwhen\s*\([^()]*\b$TYPE_NAME\s*\)""",
        ),
        sample = """if (view.javaClass.name == "PopupLayout") return""",
    ),
)

/** 讓鍵盤收起的呼叫 */
private const val DISMISSAL = """\b(?:clearFocus|hideSoftInputFromWindow|\w*[Kk]eyboard\w*\s*\??\.\s*hide)\b"""

/** 一組小括號，裡面最多再一層 */
private const val PARENTHESES = """\([^()]*(?:\([^()]*\)[^()]*)*\)"""

/** 收鍵盤不可以接在畫面的背景；清單與捲動的內容會吃掉空白處的點擊，背景收不到 */
internal val backgroundDismissalRules = listOf(
    SourceRule(
        reason = "自己偵測手勢只用在照片的縮放，以及分辨使用者的拖曳；收鍵盤不可以接在畫面的背景",
        pattern = Regex("""\b(?:pointerInput|detectTapGestures)\b"""),
        sample = "Modifier.pointerInput(Unit) { detectTapGestures { focusManager.clearFocus() } }",
        allowedFiles = setOf("ui/designsystem/BLPhotoViewer.kt", "ui/designsystem/KeyboardDismissal.kt"),
    ),
    SourceRule(
        reason = "不用可以點擊的背景收鍵盤；捲動與鍵盤的動作鍵已經會收起，控制項要收起時寫在自己的動作裡",
        pattern = Regex(
            """\b(?:clickable|combinedClickable)\s*(?:""" +
                // 寫在參數裡的動作
                """\([^()]*?(?:$PARENTHESES[^()]*?)*?$DISMISSAL""" +
                // 寫在後面的大括號裡的動作
                """|(?:\([^()]*(?:$PARENTHESES[^()]*)*\))?\s*\{[^{}]*?(?:\{[^{}]*\}[^{}]*?)*?$DISMISSAL)""",
        ),
        sample = "Column(Modifier.fillMaxSize().clickable { focusManager.clearFocus() })",
    ),
)

/** 畫面的標題列只由 BLScreen 提供，畫面不自己畫 */
internal val titleBarRules = listOf(
    SourceRule(
        reason = "有標題列的畫面用 BLScreen；Scaffold 另外只用來放分頁列",
        pattern = Regex("""\bScaffold\s*[({]"""),
        sample = "Scaffold { padding -> OrdersContent(padding) }",
        allowedFiles = setOf("ui/app/BuyLedgerApp.kt", "ui/designsystem/BLScreen.kt"),
    ),
    SourceRule(
        reason = "標題列只由 BLScreen 放置，字級放大時它才會換成會變高的標題列",
        pattern = Regex("""\b(?:\w*TopAppBar|LKAppBar)\s*[({]|\btopBar\s*="""),
        sample = "TopAppBar(title = { Text(title) })",
        allowedFiles = setOf("ui/designsystem/BLScreen.kt"),
    ),
    SourceRule(
        reason = "返回鍵由 BLScreen 的標題列顯示，畫面自己放返回鍵等於自己畫標題列",
        pattern = Regex("""\bBLIcons\s*\.\s*Back\b"""),
        sample = "BLIconButton(BLIcons.Back, label = backLabel, onClick = onBack)",
        directory = "ui/",
        excludedDirectory = "ui/designsystem/",
    ),
)

/** 畫面不自己畫進度條的軌道與填色，用 LKProgress 或 BLTintedProgress */
internal val progressDrawingRules = listOf(
    SourceRule(
        reason = "進度用 LKProgress 或 BLTintedProgress；依比例決定寬度的色塊與自己畫的圖形放 ui/designsystem/",
        pattern = Regex(
            """\bLinearProgressIndicator\b|\bfillMax(?:Width|Size)\s*\(\s*[^\s)]""" +
                """|\b(?:Canvas|drawBehind|drawWithContent|drawWithCache)\s*[({]""",
        ),
        sample = "Box(Modifier.fillMaxWidth(progress).fillMaxHeight().background(tint))",
        directory = "ui/",
        excludedDirectory = "ui/designsystem/",
    ),
    SourceRule(
        reason = "依比例決定高度的色塊是自己畫的長條，放 ui/designsystem/",
        pattern = Regex("""\bfillMaxHeight\s*\(\s*[^\s)]"""),
        sample = "Box(Modifier.fillMaxHeight(progress).background(tint))",
        directory = "ui/",
        excludedDirectory = "ui/designsystem/",
        // sheet 的高度佔畫面的比例，不是進度
        allowedFiles = setOf("ui/aisummary/AISummarySheet.kt"),
    ),
)

/** 切換分頁與移除畫面的方式；繞過時仍能編譯，但分頁停在舊的內容，或多關掉一個畫面 */
internal val tabNavigationRules = listOf(
    SourceRule(
        reason = "切換分頁用 AppCoordinator.select，它才會告知離開與顯示的分頁；漏掉時，畫面停在離開時的內容",
        pattern = Regex("""\bselectTab\b"""),
        sample = "coordinator.navigation.selectTab(AppTab.ORDERS.name)",
        allowedFiles = setOf("ui/navigation/AppCoordinator.kt", "ui/navigation/TabNavigation.kt"),
    ),
    SourceRule(
        reason = "分頁的顯示與隱藏只由 AppCoordinator 經 RootStores 告知；畫面另外送出時，Store 記下的會和選取的分頁不同",
        pattern = Regex("""\bTabVisibilityChanged\b"""),
        sample = "store.send(OrderListIntent.TabVisibilityChanged(isVisible = true))",
        allowedFiles = setOf("ui/navigation/RootStores.kt"),
    ),
    SourceRule(
        reason = "關閉自己用 TabBackStack.remove(id)：關閉的通知可能重複，pop() 會多移除下層的畫面",
        pattern = Regex("""\bpop\b"""),
        sample = "onClose = { navigation.selectedBackStack.pop() }",
        // 返回鍵與返回手勢移除的就是最上層
        allowedFiles = setOf("ui/navigation/TabBackStack.kt", "ui/navigation/TabbedNavDisplay.kt"),
    ),
)

/** 已經有 App 自己的元件或函式的功能，畫面不直接用 LeoKit、Compose 或系統的 */
internal val appComponentRules = listOf(
    SourceRule(
        reason = "操作的進度與結果用 AnnouncedBanner：LKBanner 第一次出現時 TalkBack 不會朗讀",
        pattern = Regex("""\bLKBanner\s*\("""),
        sample = "LKBanner(message, tone = LKBannerTone.Danger)",
        directory = "ui/",
        // 摘要的說明一開啟就在畫面上，不是操作的結果
        allowedFiles = setOf("ui/aisummary/AISummarySheet.kt", "ui/designsystem/AnnouncedBanner.kt"),
    ),
    SourceRule(
        reason = "輸入欄用 BLTextField、BLNumberField 或 BLSearchField，直接綁定 Store 的文字時，注音的組字會中斷",
        pattern = Regex("""\b(?:LK|Basic(?:Secure)?)TextField\b"""),
        sample = "BasicTextField(value = state.name, onValueChange = onNameChange)",
        directory = "ui/",
        excludedDirectory = "ui/designsystem/",
    ),
    SourceRule(
        reason = "數字與日期的格式用 ui/format/：系統的結果依 Android 版本而異，金額也要和 iOS 逐字元相同",
        pattern = Regex(
            """\b(?:(?:Compact)?(?:Number|Decimal)Format(?:ter)?|(?:Simple)?DateFormat|DateUtils""" +
                """|DateTimeFormatter(?:Builder)?)\b|\.\s*format(?:ted)?\s*\(""",
        ),
        sample = "val format = NumberFormat.getIntegerInstance()",
        directory = "ui/",
        excludedDirectory = "ui/format/",
    ),
    SourceRule(
        reason = "照片由 OrderPhotoLoader 讀取：它核對內容的雜湊，並縮小到顯示的大小",
        pattern = Regex("""\b(?:ImageDecoder|BitmapFactory)\b"""),
        sample = "val bitmap = BitmapFactory.decodeFile(path)",
        directory = "ui/",
    ),
)

/** 每一條規則；新增只有特定目錄或檔案可以使用的寫法時加在這裡 */
internal val sourceRules = importRules + featureRules + listOf(
    SourceRule(
        reason = "選單、對話框與 sheet 用設計系統的元件，顯示期間才會登記，寫入失敗的通知才不會疊在上面",
        pattern = windowPattern,
        sample = "LKMenu(expanded = isExpanded, onDismissRequest = onClose, items = items)",
        directory = "ui/",
        excludedDirectory = "ui/designsystem/",
        // 顯示返回堆疊的 sheet 與對話框，通知由返回堆疊得知它們開著，不必登記
        allowedFiles = setOf("ui/navigation/OverlaySceneStrategy.kt"),
    ),
    SourceRule(
        reason = "短暫顯示的訊息經 BLToastState 交給 BLScreen，才會避開分頁列與系統列",
        pattern = Regex("""\bLKToastHost\b"""),
        sample = "LKToastHost(hostState)",
        directory = "ui/",
        excludedDirectory = "ui/designsystem/",
    ),
    SourceRule(
        reason = "LeoKit 0.3.0 的 Plain 按鈕停用時有半透明的黑底，改用 BLPlainButton",
        pattern = Regex("""\bLKButtonVariant\s*\.\s*Plain\b"""),
        sample = "LKButton(label, onClick = onSave, variant = LKButtonVariant.Plain, enabled = canSave)",
        directory = "ui/",
    ),
    SourceRule(
        reason = "備份時系統不建立 BuyLedgerApplication，也沒有共用容器，使用它們會讓每次備份都失敗",
        pattern = Regex("""\b(?:BuyLedgerApplication|AppDependencies|\w+Shared(?:Koin|Environment))\b"""),
        sample = "val environment = appSharedEnvironment()",
        directory = "backup/",
    ),
    SourceRule(
        reason = "畫面只經 Store 讀寫資料，不直接開啟資料庫或做啟動準備",
        pattern = Regex("""\bandroid\.database\b|\bAndroidLaunchPreparer\b"""),
        sample = "import android.database.sqlite.SQLiteDatabase",
        directory = "ui/",
    ),
    SourceRule(
        reason = "畫面由參數取得需要的物件，不收整組 AppDependencies",
        pattern = Regex("""\bAppDependencies\b"""),
        sample = "fun CustomersRoute(dependencies: AppDependencies)",
        directory = "ui/",
        allowedFiles = setOf("ui/app/AppScreen.kt", "ui/app/BuyLedgerApp.kt"),
    ),
    SourceRule(
        reason = "建置設定 (後端主機、Firebase 識別碼、是不是開發版) 只由組裝處讀取，再以參數傳入，" +
            "測試才不會連到真的服務，也不會隨建置種類改變行為",
        pattern = Regex("""\bBuildConfig\b"""),
        sample = "val host = BuildConfig.BACKEND_HOST",
        allowedFiles = setOf("BuyLedgerApplication.kt", "platform/backend/BackendSettings.kt"),
    ),
    SourceRule(
        reason = "Firebase 只由取得 App Check token 的程式，以及使用者同意後收集紀錄的程式使用",
        pattern = Regex("""\bcom\.google\.firebase\b"""),
        sample = "import com.google.firebase.FirebaseApp",
        allowedFiles = setOf("platform/backend/AppCheckTokenFetcher.kt", "platform/telemetry/TelemetrySdk.kt"),
    ),
    SourceRule(
        reason = "HTTP 的 engine 只有一個，由組裝處交給 AI 摘要與共用模組；其他地方不自己送出請求",
        pattern = Regex("""\b(?:io\.ktor|okhttp3)\b"""),
        sample = "import io.ktor.client.HttpClient",
        allowedFiles = setOf(
            "platform/LKAISummaryGenerator.kt",
            "platform/PlatformBindingsAssembly.kt",
            "platform/backend/BackendHttpEngine.kt",
        ),
    ),
    SourceRule(
        reason = "後端的請求只經 BackendClient、AI 摘要只經 LKAIKit 送出；App 不自己建立用戶端，也就不會接上看得到標頭的外掛",
        pattern = Regex(
            """\bHttpClient\s*[({]|\bURL\s*\(|\b(?:toURL|openConnection|openStream)\b""" +
                """|\b(?:(?:android|java)\.net\.http|HttpURLConnection|OkHttpClient)\b""",
        ),
        sample = "val client = HttpClient(engine)",
    ),
    SourceRule(
        reason = "攔截器與記錄請求的外掛看得到標頭，裡面有 App Check token 與 AI 供應商的憑證",
        pattern = Regex("""\b\w*[Ii]nterceptors?\b|\bLogging\b|\beventListener(?:Factory)?\b"""),
        sample = "addNetworkInterceptor(logger)",
        // engine 只能在這裡建立；其他目錄的 Interceptor 是 Compose 或協程的，和請求無關
        directory = "platform/",
    ),
    SourceRule(
        reason = "後端的用戶端由 :bridge 建立一份，App 只交出 engine、主機與 App Check token",
        pattern = Regex("""\bBackendServices\b"""),
        sample = "val services = BackendServices(engine, host, tokens)",
    ),
    SourceRule(
        reason = "共用物件由 :bridge 建立，App 不直接使用容器",
        pattern = Regex("""\borg\.koin\b"""),
        sample = "import org.koin.dsl.module",
    ),
    SourceRule(
        reason = "資料庫的連線只由共用模組使用",
        pattern = Regex("""\b(?:databaseHandle|DatabaseHandle)\b"""),
        sample = "environment.databaseHandle()",
    ),
    SourceRule(
        reason = "只有啟動準備可以開啟、建立或移開帳本，由組裝處交給它",
        pattern = Regex("""\b[lL]aunchLedger\b"""),
        sample = "environment.launchLedger()",
        allowedFiles = setOf("AppDependencies.kt", "launch/AndroidLaunchPreparer.kt"),
    ),
    SourceRule(
        reason = "共用容器只由 BuyLedgerApplication 開始並取用，其他地方由參數取得物件，測試才換得掉",
        pattern = Regex("""\b(?:appSharedEnvironment|startSharedKoin)\b"""),
        sample = "val environment = appSharedEnvironment()",
        allowedFiles = setOf("BuyLedgerApplication.kt"),
    ),
    SourceRule(
        reason = "App 層級的 Store 在整個行程只有一個",
        pattern = Regex("""\bmakeAppSessionStore\b"""),
        sample = "environment.makeAppSessionStore(preparer)",
        allowedFiles = setOf("AppDependencies.kt"),
    ),
    SourceRule(
        reason = "建立、移開與清空帳本只經共用模組的啟動入口",
        pattern = Regex("""\bLedgerLifecycleApi\b"""),
        sample = "@OptIn(LedgerLifecycleApi::class)",
    ),
    SourceRule(
        reason = "帳本的物件與 StoreRuntime 只由 :bridge 建立一份",
        pattern = Regex("""\bLedgerAssemblyApi\b"""),
        sample = "@OptIn(LedgerAssemblyApi::class)",
    ),
    SourceRule(
        reason = "共用模組給測試使用的入口，正式程式不可以使用",
        pattern = Regex("""\bSharedTestingApi\b"""),
        sample = "@OptIn(SharedTestingApi::class)",
    ),
    SourceRule(
        reason = "App 自己的檔案由 AppDirectories 決定位置，測試才隔離得到",
        pattern = Regex(
            """\b(?:(?:files|noBackupFiles|cache|data)Dir|getDir|getExternalFilesDir|openFileOutput)\b""" +
                """|\b(?:getDatabasePath|getSharedPreferences|preferencesDataStore)\b""",
        ),
        sample = """File(context.noBackupFilesDir, "keys.bin")""",
        allowedFiles = setOf("BuyLedgerApplication.kt", "backup/LedgerBackupAgent.kt"),
    ),
    SourceRule(
        reason = "輸入中的自填金鑰只留在記憶體：寫進保存的畫面狀態時，行程結束後仍留在系統裡",
        pattern = Regex("""\b(?:rememberSaveable\w*|SavedState\w*|savedState\w*)\b"""),
        sample = "var text by rememberSaveable { mutableStateOf(emptyText) }",
        directory = "ui/settings/AIKey",
    ),
    SourceRule(
        reason = "裝置的時區由 DeviceTimeZone 提供，畫面與共用模組才會同時改用新的時區",
        pattern = Regex("""\b(?:systemDefault(?:Zone)?|currentSystemDefault)\b|\bTimeZone\s*\.\s*getDefault\b"""),
        sample = "val timeZone = ZoneId.systemDefault()",
        allowedFiles = setOf("platform/DeviceTimeZone.kt"),
    ),
    SourceRule(
        reason = "現在時間、語言、週起始日與隨機值由參數取得，測試才能使用固定的值",
        pattern = Regex(
            """\bClock\s*\.\s*(?:System|system\w+)\b|\bcurrentTimeMillis\b""" +
                """|\b(?:Instant|Local(?:Date|Time|DateTime)|(?:Zoned|Offset)DateTime|Year(?:Month)?)\s*\.\s*now\b""" +
                """|\bDate\s*\(\s*\)|\bCalendar\s*\.\s*getInstance\b""" +
                """|\bLocale(?:List)?\s*\.\s*(?:getDefault|current)\b""" +
                """|\brandomUUID\b|\bUuid\s*\.\s*random\b|\bRandom\s*\.\s*(?:Default|next\w+)\b""",
        ),
        sample = "val today = LocalDate.now()",
        allowedFiles = setOf(
            "AppDependencies.kt",
            "BuyLedgerApplication.kt",
            "platform/PlatformBindingsAssembly.kt",
        ),
    ),
) + keyboardInterceptionRules + backgroundDismissalRules + titleBarRules + progressDrawingRules +
    tabNavigationRules + appComponentRules

/** 需要 opt in 的共用模組 API；建置設定可以整批 opt in，原始碼裡看不到，所以另外檢查 */
internal val restrictedMarkers = listOf("LedgerLifecycleApi", "LedgerAssemblyApi", "SharedTestingApi")

/**
 * 找出違反這條規則的檔案
 *
 * @param sources 以相對於 [SOURCE_ROOT] 的路徑為鍵的原始碼
 * @return 每個違反的檔案一則說明，包含不可以使用卻使用的，以及列為可以使用卻沒有使用的
 */
internal fun SourceRule.violations(sources: Map<String, String>): List<String> {
    val users = sources
        .filterKeys { it.startsWith(directory) && (excludedDirectory == null || !it.startsWith(excludedDirectory)) }
        .filterValues { pattern.containsMatchIn(codeOf(it)) }
        .keys
    return (users - allowedFiles).map { "$it 不可以使用：$reason" } +
        (allowedFiles - users).map { "$it 已經沒有使用，從可以使用的檔案移除：$reason" }
}

/**
 * 找出設計系統裡開啟視窗卻沒有登記的檔案；比較開啟與登記的次數，在已經有登記的檔案再加一個視窗時也找得到
 *
 * @param sources 以相對於 [SOURCE_ROOT] 的路徑為鍵的原始碼
 * @return 每個漏了登記的檔案一則說明
 */
internal fun unregisteredWindows(sources: Map<String, String>): List<String> = sources
    .filterKeys { it.startsWith("ui/designsystem/") }
    .mapValues { codeOf(it.value) }
    .filterValues { windowPattern.findAll(it).count() > registrationPattern.findAll(it).count() }
    .map { "${it.key} 有視窗沒有以 TrackPresentation 登記：寫入失敗的通知不會等它關閉，會疊在上面" }
