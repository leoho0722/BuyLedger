package com.leoho.buyledger.guards

import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 掃描正式程式碼與建置設定，檢查只有特定目錄或檔案可以使用的寫法；單元測試的工作目錄是模組的目錄 */
class SourceRulesTest {

    // spectra-scenario: keyboard-dismissal-paths / No non-public identifier matching remains
    // spectra-scenario: keyboard-dismissal-paths / No background-layer dismissal remains
    // spectra-scenario: material-and-bar-treatment / The title bar of a screen on Android
    // spectra-scenario: system-component-preference / A tinted progress bar on Android
    /** 驗證每條規則的寫法只出現在可以使用的檔案 */
    @Test
    fun sources_每條規則_只有列出的檔案使用() {
        // Given
        val sources = readSources()

        // When
        val violations = sourceRules.flatMap { it.violations(sources) }

        // Then
        assertEquals(emptyList(), violations)
    }

    /** 驗證每條規則檢查與排除的目錄都有檔案；檔案改名後規則沒有跟著改時，規則會檢查不到任何檔案而一直通過 */
    @Test
    fun sourceRules_檢查與排除的目錄_都有檔案() {
        // Given
        val paths = readSources().keys
        val directories = sourceRules.flatMap { listOfNotNull(it.directory, it.excludedDirectory) }.distinct()

        // When
        val unmatched = directories.filterNot { directory -> paths.any { it.startsWith(directory) } }

        // Then
        assertEquals(emptyList(), unmatched)
    }

    /** 驗證設計系統裡開啟視窗的每一個檔案都登記了顯示期間 */
    @Test
    fun sources_設計系統開啟視窗_都有登記() {
        // Given
        val sources = readSources()

        // When
        val unregistered = unregisteredWindows(sources)

        // Then
        assertEquals(emptyList(), unregistered)
    }

    /** 驗證會進 App 的檔案都是掃描得到的程式、`src/main` 的資源與 manifest，或是列出的檔案 */
    @Test
    fun sources_掃描不到的檔案_只有列出的() {
        // Given
        val root = File("src")
        // 測試的來源集不進 App，名稱後面可以接建置種類
        val sets =
            root.listFiles().orEmpty().filterNot { it.name.matches(Regex("(?:androidTest|screenshotTest|test).*")) }
        val known = scannedFiles().toSet() + File(root, "main/AndroidManifest.xml")
        val resources = File(root, "main/res")

        // When
        val unscanned = sets
            .flatMap { set -> set.walkTopDown().filter { it.isFile && !it.isHidden } }
            .filterNot { it in known || it.startsWith(resources) }
            .map { it.relativeTo(root).invariantSeparatorsPath }

        // Then
        assertEquals(variantSources, unscanned.sorted(), "規則只檢查 $SOURCE_ROOT 的 Kotlin 檔案，其他位置只能有 variantSources 列出的")
    }

    /** 驗證自己送出請求、建立用戶端或攔截請求的每一種寫法都會找到，名稱相近的寫法不會誤判 */
    @Test
    fun sourceRules_送出與攔截請求的寫法_全部找到而且不誤判() {
        // Given
        val direct = listOf(
            "HttpClient(engine) { expectSuccess = false }",
            "HttpClient { }.plugin(HttpSend).intercept { execute(it) }",
            "OkHttpClient().newCall(request).execute()",
            "val builder = OkHttpClient.Builder()",
            "URL(address.trim()).readText()",
            "uri.toURL().readBytes()",
            "source.openConnection()",
            "source.openStream()",
            "install(Logging) { level = LogLevel.HEADERS }",
            "addInterceptor(HttpLoggingInterceptor())",
            "config { addNetworkInterceptor { chain -> chain.proceed(chain.request()) } }",
            "interceptors() += logger",
            "eventListenerFactory(factory)",
        )
        val permitted = mapOf(
            "platform/backend/BackendHttpEngine.kt" to "fun makeHttpEngine(): HttpClientEngine = OkHttp.create {}",
            "platform/PlatformBindingsAssembly.kt" to "val isLoggingEnabled = httpEngine.isActive",
            "ui/settings/AIKeySheet.kt" to "InterceptPlatformTextInput(interceptor = PlatformTextInputInterceptor())",
        )

        // When
        val missed = direct.filterNot { isReported("platform/backend/BackendHttpEngine.kt", it) }
        val misreported = permitted.filter { (path, text) -> isReported(path, text) }

        // Then
        assertEquals(emptyList(), missed)
        assertEquals(emptyMap(), misreported)
    }

    /** 驗證建置設定沒有整批 opt in 只有特定檔案可以使用的 API */
    @Test
    fun buildScripts_需要optIn的API_沒有整批開放() {
        // Given
        val scripts = listOf(File("build.gradle.kts"), File("../build.gradle.kts"))

        // When
        val users = scripts.filter { script -> restrictedMarkers.any { it in script.readText() } }

        // Then
        assertEquals(emptyList(), users)
    }

    /** 驗證每條規則都找得到它要擋的寫法，寫在註解或字串裡時不算 */
    @Test
    fun violations_違反規則的一行_只有程式碼算使用() {
        // Given
        val isBroken = { rule: SourceRule, text: String ->
            isReported("${rule.directory}Violation.kt", text, listOf(rule))
        }

        // When
        val missed = sourceRules.filterNot { isBroken(it, it.sample) }
        val misreported = sourceRules.filter {
            isBroken(it, "/** ${it.sample} */\n// ${it.sample}\nval text = \"\"\"${it.sample}\"\"\"")
        }

        // Then
        assertEquals(emptyList(), missed.map { it.sample })
        assertEquals(emptyList(), misreported.map { it.sample })
    }

    /** 驗證字串樣板裡的程式會留下，包含再有字串與大括號的；註解、文字與跳脫的 `$` 換成空格，每一行的長度不變 */
    @Test
    fun codeOf_各種註解與字串_只留下程式碼() {
        // Given
        val codeByText = mapOf(
            "\"\${randomUUID()}.jpg\" + name" to "randomUUID() + name",
            "\"\$filesDir/keys.bin\" + name" to "filesDir + name",
            "\"\${code ?: \"無\"} 筆\" + name" to "code ?: + name",
            "\"\${ids.joinToString(\"、\") { \"\${it.id}\" }} 筆\" + name" to "ids.joinToString( ) { it.id } + name",
            "\"\\\${randomUUID()} \$1 \$\" + name" to "+ name",
            "\"\"\"\n\${'$'}name \${now()}\n\"\"\"\" + name" to "now() + name",
            "'\"' + name // now() \"" to "+ name",
            "'\\'' + '\\u0022' + name" to "+ + name",
            "/* /* now() */\nnow() */ name" to "name",
            "\"/* \" + name + \" */\"" to "+ name +",
        )

        // When
        val codes = codeByText.keys.associateWith { codeOf(it) }

        // Then
        assertEquals(codeByText, codes.mapValues { (_, code) -> code.trim().replace(Regex("""\s+"""), " ") })
        val lineLengths = { text: String -> text.lines().map { it.length } }
        assertEquals(codes.keys.map(lineLengths), codes.values.map(lineLengths))
    }

    /** 驗證寫在字串樣板裡的違規會找到，前面的樣板再有字串時也一樣；跳脫的樣板與字串的文字不會誤判 */
    @Test
    fun sourceRules_字串樣板裡的程式_全部找到而且不誤判() {
        // Given
        val executed = listOf(
            "val name = \"\${UUID.randomUUID()}.jpg\"",
            "val text = \"\${label ?: \"無\"} \${LocalDate.now()}\"",
            "val version = \"\"\"版本 \${BuildConfig.VERSION_NAME}\"\"\"",
            "val file = File(\"\$filesDir/keys.bin\")",
        )
        val written = listOf(
            "val name = \"\\\${UUID.randomUUID()}.jpg\"",
            "val text = \"\${label ?: \"無\"} LocalDate.now()\"",
            "val names = \"\${names.joinToString { \"\$it\" }} BuildConfig\"",
        )
        val path = "ui/orders/OrdersScreen.kt"

        // When
        val missed = executed.filterNot { isReported(path, it) }
        val misreported = written.filter { isReported(path, it) }

        // Then
        assertEquals(emptyList(), missed)
        assertEquals(emptyList(), misreported)
    }

    /** 驗證排除的目錄不檢查，名稱開頭相同的其他目錄仍要檢查 */
    @Test
    fun violations_有排除的目錄_只檢查其他目錄() {
        // Given
        val rule = SourceRule(
            reason = "測試",
            pattern = Regex("""\bLKMenu\b"""),
            sample = "LKMenu()",
            directory = "ui/",
            excludedDirectory = "ui/designsystem/",
        )
        val paths = listOf("backup/A.kt", "ui/B.kt", "ui/designsystem/C.kt", "ui/designsystemtools/D.kt")

        // When
        val violations = rule.violations(paths.associateWith { rule.sample })

        // Then
        val expected = listOf("ui/B.kt 不可以使用：測試", "ui/designsystemtools/D.kt 不可以使用：測試")
        assertEquals(expected, violations)
    }

    /** 驗證設計系統以外直接開啟視窗的每一種寫法都會找到，設計系統的元件與名稱相近的寫法不會誤判 */
    @Test
    fun sourceRules_畫面直接開啟視窗_全部找到而且不誤判() {
        // Given
        val direct = listOf(
            "LKMenu(expanded = isExpanded, onDismissRequest = onClose, items = items)",
            "LKDialog(title, confirmLabel, onConfirm, onDismiss)",
            "LKSheet(onDismissRequest = onClose) {}",
            "AlertDialog(onDismissRequest = onDismiss, confirmButton = {})",
            "BasicAlertDialog(onDismissRequest = onDismiss) {}",
            "Dialog(onDismissRequest = onDismiss) {}",
            "androidx.compose.ui.window.Dialog(onDismiss) {}",
            "DatePickerDialog(onDismissRequest = onDismiss, confirmButton = {}) {}",
            "TimePickerDialog(onDismissRequest = onDismiss, confirmButton = {}, title = {}) {}",
            "ModalBottomSheet(onDismissRequest = onClose) {}",
            "DropdownMenu(expanded = isExpanded, onDismissRequest = onClose) {}",
            "ExposedDropdownMenu(expanded = isExpanded, onDismissRequest = onClose) {}",
            "Popup { Text(title) }",
        )
        val permitted = listOf(
            "BLMenu(isExpanded, items, onClose)",
            "BLNoticeDialog(title, message, onDismiss)",
            "BLConfirmDialog(title, message, actions, cancelLabel, onCancel)",
            "BLDatePickerDialog(epochMillis, timeZone, onPick, onDismiss)",
            "BLSheet(title, onDismissRequest = onClose) {}",
            "LKMenuItem.Action(label, onSelect)",
            "ScreenPresentation.Dialog -> showDialog(entry)",
        )

        // When
        val missed = direct.filterNot { isReported("ui/orders/OrdersScreen.kt", it) }
        val misreported = permitted.filter { isReported("ui/orders/OrdersScreen.kt", it) } +
            direct.filter { isReported("ui/designsystem/BLDialogs.kt", it) }

        // Then
        assertEquals(emptyList(), missed)
        assertEquals(emptyList(), misreported)
    }

    /** 驗證設計系統的檔案開啟視窗的次數比登記多時會指出檔案，寫在註解裡的登記不算；沒有開啟視窗與其他目錄的檔案不會誤判 */
    @Test
    fun unregisteredWindows_各種檔案_只指出漏了登記的() {
        // Given
        val registration = "TrackPresentation(isPresented = true)"
        val window = "AlertDialog(onDismissRequest = onDismiss, confirmButton = {})"
        val sources = mapOf(
            "ui/designsystem/Commented.kt" to "// $registration\n$window",
            "ui/designsystem/Label.kt" to "Text(title)",
            "ui/designsystem/Registered.kt" to "$registration\n$window",
            "ui/designsystem/Second.kt" to "$registration\n$window\nLKMenu(isExpanded, onClose, items)",
            "ui/designsystem/Unregistered.kt" to window,
            "ui/navigation/Scene.kt" to window,
        )

        // When
        val unregistered = unregisteredWindows(sources)

        // Then
        val files = listOf("Commented", "Second", "Unregistered").map { "ui/designsystem/$it.kt" }
        assertEquals(files, unregistered.map { it.substringBefore(" ") })
        assertTrue(unregistered.all { "TrackPresentation" in it }, "$unregistered")
    }

    /** 驗證 `ui/` 的每一層匯入上層、功能匯入其他功能時會找到，匯入下層與自己時不會誤判；組裝全部功能的 `ui/app/` 不受限制 */
    @Test
    fun sourceRules_各層的匯入_只指出方向相反的() {
        // Given
        val names = listOf(
            "ui.format.formatTwd",
            "ui.overlay.TrackPresentation",
            "ui.designsystem.BLMenu",
            "ui.components.BLOrderRow",
            "ui.navigation.AppCoordinator",
            "ui.orders.list.OrdersRoute",
            "ui.dashboard.DashboardRoute",
            "ui.app.AppScreen",
            "shared.coremodel.OrderStatus",
            "shared.presentation.insights.InsightsOrderHeatmap",
        )
        val shared = names.takeLast(2)
        val expected = mapOf(
            "format" to names.take(1) + shared,
            "overlay" to listOf("ui.overlay.TrackPresentation") + shared,
            "designsystem" to names.take(3),
            "components" to names.take(4) + shared,
            "navigation" to listOf("ui.overlay.TrackPresentation", "ui.navigation.AppCoordinator") + shared,
            "orders" to names.take(6) + shared,
            "dashboard" to names.take(5) + "ui.dashboard.DashboardRoute" + shared,
            "app" to names,
        )

        // When
        val permitted = expected.mapValues { (directory, _) ->
            names.filterNot { isReported("ui/$directory/Example.kt", "import com.leoho.buyledger.$it") }
        }

        // Then
        assertEquals(expected, permitted)
    }

    /** 驗證畫面自己切換分頁、移除最上層或改用 App 以外的元件與格式時都會找到；名稱相近的寫法與可以使用的位置不會誤判 */
    @Test
    fun sourceRules_畫面繞過導覽與App的元件_全部找到而且不誤判() {
        // Given
        val path = "ui/orders/OrdersScreen.kt"
        val rules = tabNavigationRules + appComponentRules
        val bypassing = listOf(
            "coordinator.navigation.selectTab(AppTab.ORDERS.name)",
            "AppTabBar(selectedTab, activeOrderCount, onSelect = navigation::selectTab)",
            "store.send(OrderListIntent.TabVisibilityChanged(isVisible = true))",
            "backStack.pop()",
            "BLSheet(title, onDismissRequest = backStack::pop) {}",
            "LKBanner(message, tone = LKBannerTone.Danger)",
            "LKTextField(name, onValueChange = onNameChange)",
            "BasicTextField(name, onValueChange = onNameChange)",
            "BasicSecureTextField(state)",
            "NumberFormat.getPercentInstance()",
            "DecimalFormat(pattern)",
            "SimpleDateFormat(pattern, locale)",
            "DateTimeFormatter.ofPattern(pattern)",
            "DateTimeFormatterBuilder().appendPattern(pattern)",
            "NumberFormatter.withLocale(locale)",
            "DateUtils.formatDateTime(context, time, flags)",
            "String.format(pattern, count)",
            "\"%.2f\".format(rate)",
            "\"%d\".formatted(count)",
            "ImageDecoder.decodeBitmap(source)",
            "BitmapFactory.decodeFile(photo.path)",
        )
        val permitted = listOf(
            path to "coordinator.select(AppTab.ORDERS)",
            path to "backStack.popToRoot()",
            path to "AnnouncedBanner(message, tone = LKBannerTone.Danger)",
            path to "BLTextField(name, onValueChange = onNameChange, label = label)",
            "ui/designsystem/BLNumberField.kt" to "BasicTextField(text, onValueChange = onTextChange)",
            "ui/format/DateFormats.kt" to "DateTimeFormatter.ofPattern(pattern, locale)",
            path to "formatAmount(order.total)",
            "launch/AndroidLaunchPreparer.kt" to "DateTimeFormatter.ofPattern(pattern, Locale.ROOT)",
            "platform/OrderPhotoLoader.kt" to "ImageDecoder.decodeBitmap(source)",
        )

        // When
        val missed = bypassing.filterNot { isReported(path, it, rules) }
        val misreported = permitted.filter { (file, text) -> isReported(file, text, rules) }

        // Then
        assertEquals(emptyList(), missed)
        assertEquals(emptyList(), misreported)
    }

    // spectra-scenario: keyboard-dismissal-paths / No non-public identifier matching remains
    /** 驗證攔截視窗觸控與比對型別名稱的各種寫法都會找到，記錄型別名稱與一般的比較不會誤判 */
    @Test
    fun keyboardInterceptionRules_各種寫法_只指出攔截視窗與比對型別名稱() {
        // Given
        val intercepting = listOf(
            "override fun dispatchTouchEvent(event: MotionEvent): Boolean = super.dispatchTouchEvent(event)",
            "override fun onUserInteraction() {",
            "window.decorView.setOnTouchListener { view, _ -> view.performClick() }",
            "window.callback = DismissingCallback(window.callback)",
            "class DismissingCallback(delegate: Window.Callback) : Window.Callback by delegate",
            "Modifier.motionEventSpy { focusManager.clearFocus() }",
            "val event = awaitPointerEvent(PointerEventPass.Initial)",
            """if (view.javaClass.name == "PopupLayout") return""",
            """if ("PopupLayout" != view::class.java.simpleName) focusManager.clearFocus()""",
            """if (view.javaClass.name.lowercase().contains("popup")) return""",
            """if (view::class.simpleName?.startsWith("Popup") == true) return""",
            "if (view.javaClass.name in excludedNames) return",
            "val isMenu = excludedNames.contains(view.javaClass.name)",
            "when (view.javaClass.simpleName) {",
            "val type = Class.forName(className)",
            "if (\"PopupLayout\" ==\n    view\n        ?.rootView\n        ?.parent\n        ?.javaClass\n        ?.name\n) return",
        )
        val permitted = listOf(
            "logWarning(\"不能還原返回堆疊：\${exception::class.java.simpleName}\")",
            "val type = exception::class.java.simpleName",
            "if (item.name == selected) return",
            "val isSame = item == selected\nval type = exception.javaClass.name",
            "check(item == selected)\nreturn exception\n    .javaClass\n    .simpleName",
            "window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)",
            "focusManager.clearFocus()",
        )
        val path = "ui/orders/OrdersScreen.kt"

        // When
        val missed = intercepting.filterNot { isReported(path, it, keyboardInterceptionRules) }
        val misreported = permitted.filter { isReported(path, it, keyboardInterceptionRules) }

        // Then
        assertEquals(emptyList(), missed)
        assertEquals(emptyList(), misreported)
    }

    // spectra-scenario: keyboard-dismissal-paths / No background-layer dismissal remains
    /** 驗證在背景收鍵盤的各種寫法都會找到，控制項自己的動作收鍵盤不會誤判 */
    @Test
    fun backgroundDismissalRules_各種寫法_只指出背景的手勢() {
        // Given
        val background = listOf(
            "Box(Modifier.pointerInput(Unit) { detectTapGestures { focusManager.clearFocus() } })",
            "Column(Modifier.fillMaxSize().clickable { focusManager.clearFocus() })",
            "Box(Modifier.clickable(interactionSource = remember { MutableInteractionSource() }) { keyboard?.hide() })",
            "Box(Modifier.clickable(indication = null, onClick = { focusManager.clearFocus() }))",
            "Box(Modifier.clickable(source(remember()), null) { softwareKeyboardController?.hide() })",
            "Modifier.combinedClickable(onLongClick = onSelect) {\n    scope.launch { load() }\n    clearFocus()\n}",
        )
        val permitted = listOf(
            "Modifier.clickable(role = Role.Button, onClick = onClick)",
            "Modifier.clickable { onSelect(order.id) }\n    .semantics { }\nfocusManager.clearFocus()",
            "BLSelectionRow(label, value, placeholder, onClick = { focusManager.clearFocus() })",
            "Modifier.clickable { scope.launch { sheetState.hide() } }",
        )
        val path = "ui/orders/OrdersScreen.kt"

        // When
        val missed = background.filterNot { isReported(path, it, backgroundDismissalRules) }
        val misreported = permitted.filter { isReported(path, it, backgroundDismissalRules) }

        // Then
        assertEquals(emptyList(), missed)
        assertEquals(emptyList(), misreported)
    }

    // spectra-scenario: material-and-bar-treatment / The title bar of a screen on Android
    /** 驗證畫面自己放標題列的各種寫法都會找到；分頁列的 Scaffold 只有組裝處可以使用，它也不能放標題列 */
    @Test
    fun titleBarRules_畫面自己放標題列_全部找到而且不誤判() {
        // Given
        val drawn = listOf(
            "Scaffold { padding -> OrdersContent(padding) }",
            "Scaffold(topBar = { OrdersBar() }) {}",
            "TopAppBar(title = { Text(title) })",
            "CenterAlignedTopAppBar(title = {})",
            "LargeTopAppBar(title = {})",
            "LKAppBar(title = title)",
            "BLIconButton(BLIcons.Back, label = backLabel, onClick = onBack)",
        )
        val permitted = listOf(
            "BLScreen(title, leading = BLScreenLeading.Back(onBack)) {}",
            "AppTabBar(selectedTab, activeOrderCount, onSelect)",
            "BLSheet(title, onDismissRequest = onClose) {}",
        )
        val path = "ui/orders/OrdersScreen.kt"

        // When
        val missed = drawn.filterNot { isReported(path, it, titleBarRules) }
        val misreported = permitted.filter { isReported(path, it, titleBarRules) } +
            drawn.filter { isReported("ui/designsystem/BLScreen.kt", it, titleBarRules) }
        val isTabScaffoldReported = isReported("ui/app/BuyLedgerApp.kt", "Scaffold(bottomBar = {}) {}", titleBarRules)
        val isAppTitleBarReported = isReported("ui/app/BuyLedgerApp.kt", "TopAppBar(title = {})", titleBarRules)

        // Then
        assertEquals(emptyList(), missed)
        assertEquals(emptyList(), misreported)
        assertFalse(isTabScaffoldReported, "分頁列的 Scaffold 被擋下")
        assertTrue(isAppTitleBarReported, "組裝處可以自己放標題列")
    }

    // spectra-scenario: system-component-preference / A tinted progress bar on Android
    /** 驗證畫面自己畫軌道與填色的各種寫法都會找到，使用進度條元件與填滿寬高不會誤判；設計系統可以自己畫 */
    @Test
    fun progressDrawingRules_畫面自己畫進度_全部找到而且不誤判() {
        // Given
        val drawn = listOf(
            "Box(Modifier.fillMaxWidth(progress).fillMaxHeight().background(tint))",
            "Box(Modifier.fillMaxWidth( 0.4f ).background(tint))",
            "Box(Modifier.fillMaxSize(fraction = ratio).background(tint))",
            "Box(Modifier.fillMaxHeight(ratio).background(tint))",
            "LinearProgressIndicator(progress = { progress }, color = tint)",
            "Canvas(Modifier.height(height)) { drawTrack(progress) }",
            "Modifier.drawBehind { drawRect(tint, size = size.copy(width = size.width * progress)) }",
            "Modifier.drawWithContent { drawContent() }",
        )
        val permitted = listOf(
            "BLTintedProgress(ratio.toFloat(), tint)",
            "LKProgress(progress)",
            "Modifier.fillMaxWidth().fillMaxHeight().fillMaxSize()",
            "Modifier.background(LKTheme.colors.bgCanvas)",
        )
        val path = "ui/insights/InsightsRankingCards.kt"

        // When
        val missed = drawn.filterNot { isReported(path, it, progressDrawingRules) }
        val misreported = permitted.filter { isReported(path, it, progressDrawingRules) } +
            drawn.filter { isReported("ui/designsystem/BLTintedProgress.kt", it, progressDrawingRules) }

        // Then
        assertEquals(emptyList(), missed)
        assertEquals(emptyList(), misreported)
    }

    /**
     * 讀取 App 的全部原始碼；一個檔案都沒有時測試失敗，掃描才不會空過
     *
     * @return 以相對於 [SOURCE_ROOT] 的路徑為鍵的原始碼
     */
    private fun readSources(): Map<String, String> {
        val root = File(SOURCE_ROOT)
        val sources = scannedFiles().associate { it.relativeTo(root).invariantSeparatorsPath to it.readText() }
        assertTrue(sources.isNotEmpty(), "沒有讀到原始碼：${root.absolutePath}")
        return sources
    }

    /**
     * 列出規則會檢查的檔案
     *
     * @return [SOURCE_ROOT] 裡的 Kotlin 檔案
     */
    private fun scannedFiles(): List<File> = File(SOURCE_ROOT).walkTopDown().filter { it.extension == "kt" }.toList()

    /**
     * 判斷一個檔案有沒有違反規則
     *
     * @param path 相對於 [SOURCE_ROOT] 的路徑
     * @param text 檔案的內容
     * @param rules 要檢查的規則
     * @return 違反任何一條時為 `true`
     */
    private fun isReported(
        path: String,
        text: String,
        rules: List<SourceRule> = sourceRules,
    ): Boolean = rules.any { rule -> rule.violations(mapOf(path to text)).any { it.startsWith("$path 不可以使用") } }
}
