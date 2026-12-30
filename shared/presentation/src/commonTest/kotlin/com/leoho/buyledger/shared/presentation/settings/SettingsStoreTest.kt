@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.settings

import com.leoho.buyledger.shared.capabilities.AiCredentialIssueResult
import com.leoho.buyledger.shared.capabilities.AiMenuModel
import com.leoho.buyledger.shared.capabilities.AiMenuProvider
import com.leoho.buyledger.shared.capabilities.AiModelMenu
import com.leoho.buyledger.shared.capabilities.AiModelMenuRepository
import com.leoho.buyledger.shared.capabilities.AiModelMenuResult
import com.leoho.buyledger.shared.capabilities.AiModelSelection
import com.leoho.buyledger.shared.capabilities.AuthenticationResult
import com.leoho.buyledger.shared.capabilities.BackendAiService
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticationPurpose
import com.leoho.buyledger.shared.capabilities.BiometryKind
import com.leoho.buyledger.shared.capabilities.CredentialWriteResult
import com.leoho.buyledger.shared.capabilities.LegacyDataState
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.capabilities.Preferences
import com.leoho.buyledger.shared.capabilities.PreferencesCodec
import com.leoho.buyledger.shared.capabilities.PreferencesRepository
import com.leoho.buyledger.shared.capabilities.PreferredLanguage
import com.leoho.buyledger.shared.capabilities.SecretText
import com.leoho.buyledger.shared.capabilities.TelemetryConsent
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreFaultKind
import com.leoho.buyledger.shared.presentation.StoreTester
import com.leoho.buyledger.shared.presentation.currency.FakeCurrencyCatalogProvider
import com.leoho.buyledger.shared.presentation.makeTestRuntime
import com.leoho.buyledger.shared.presentation.testStore
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.delay
import kotlinx.coroutines.test.TestResult
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.currentTime
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue
import kotlin.time.Clock
import kotlin.time.Duration.Companion.hours
import kotlin.time.Duration.Companion.seconds
import kotlin.time.Instant

/** 測試設定頁的 Store：第一個狀態、保存、別處的修改、幣別清單、AI 模型選單、App 鎖定與輸出 */
class SettingsStoreTest {

    /** 保存設定的地方；每個測試各有一個 */
    private val storage = FakePreferenceStorage()

    /** 啟用 App 鎖定前的本機驗證，沒有另外指定時成功 */
    private val authenticator = FakeBiometricAuthenticator()

    /** 快取的幣別清單，沒有另外指定時讀取不會結束 */
    private val catalog = FakeCurrencyCatalogProvider()

    /** 保存自填金鑰的安全儲存，一開始沒有金鑰 */
    private val userCredentials = FakeSecureCredentialStorage()

    /** 提供 AI 模型選單的後端，沒有另外指定時立刻提供 [menu] */
    private val backend = FakeMenuService()

    /** 後端的模型選單，預設是 Sonnet */
    private val menu = AiModelMenu(
        listOf(
            AiMenuProvider(
                "anthropic",
                defaultModel = "claude-sonnet-5-6",
                models = listOf(
                    AiMenuModel("claude-sonnet-5-6", "Claude Sonnet 5.6"),
                    AiMenuModel("claude-haiku-5-5", "Claude Haiku 5.5"),
                ),
            ),
        ),
    )

    /** 依 UTF-16 的順序比較，讓結果不受平台的名稱排序影響 */
    private val collator = NameCollator { lhs, rhs -> lhs.compareTo(rhs) }

    /** 送出開始的意圖後一直執行的副作用 */
    private val observing = setOf<EffectKey>(SettingsEffectKey.OBSERVE_PREFERENCES)

    /** 受測的 reducer 使用的 repository，由 [testSettings] 建立 */
    private lateinit var repository: PreferencesRepository

    /** 每一項都和預設值不同的設定，只有 App 鎖定是關閉 */
    private val customized = Preferences(
        language = PreferredLanguage.ENGLISH,
        defaultCurrencyCode = "USD",
        monthlyProfitGoalTwd = "120000",
        isAiSummaryEnabled = true,
        aiSummaryProviderId = "anthropic",
        aiSummaryModel = "claude-haiku-5-5",
        isBiometricUnlockEnabled = false,
        telemetryConsent = TelemetryConsent.GRANTED,
    )

    /** 驗證沒有保存過任何設定時，第一個狀態是預設的設定與幣別 */
    @Test
    fun makeSettingsStore_沒有保存過設定_第一個狀態是預設值() = runTest {
        // 不用 `StoreTester`：受測的是建立 Store 的函式與第一個狀態
        // Given / When
        val store = openStore()
        val state = store.state.value
        store.close()
        testScheduler.runCurrent()

        // Then
        val expected = SettingsState(
            preferences = Preferences(
                language = PreferredLanguage.TRADITIONAL_CHINESE,
                defaultCurrencyCode = "TWD",
                monthlyProfitGoalTwd = "80000",
                isAiSummaryEnabled = false,
                aiSummaryProviderId = "anthropic",
                aiSummaryModel = null,
                isBiometricUnlockEnabled = false,
                telemetryConsent = TelemetryConsent.UNDECIDED,
            ),
            availableCurrencyCodes = listOf("TWD", "KRW", "JPY", "USD", "CNY"),
            biometryKind = BiometryKind.FACE,
            alert = null,
            appVersion = "3.0.0 (430)",
            showsMigrationStatusEntry = true,
            aiModelMenu = null,
            isAiModelMenuLoading = true,
            allowsCustomAiModel = false,
            aiKeySource = null,
            aiKeyEditor = null,
        )
        assertEquals(expected, state)
        assertEquals(AiMenuModel("claude-sonnet-5-6", "claude-sonnet-5-6"), state.aiModel)
    }

    // spectra-scenario: app-settings / The first frame uses the persisted language / state at construction
    /** 驗證已有保存的設定時，第一個狀態就是保存的內容，不必等副作用 */
    @Test
    fun makeSettingsStore_已有保存的設定_第一個狀態就是保存的內容() = runTest {
        // 不用 `StoreTester`：受測的是建立 Store 的函式與第一個狀態
        // Given
        save(customized)

        // When
        val store = openStore()
        val preferences = store.state.value.preferences
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(customized, preferences)
    }

    /** 驗證建立 Store 後不必送意圖就讀取幣別清單 */
    @Test
    fun makeSettingsStore_建立後_立刻讀取幣別清單() = runTest {
        // 不用 `StoreTester`：受測的是建立 Store 的函式
        // Given
        catalog.succeed(listOf("USD", "EUR"))

        // When
        val store = openStore()
        testScheduler.runCurrent()
        val codes = store.state.value.availableCurrencyCodes
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf("EUR", "TWD", "USD"), codes)
    }

    /** 驗證讀到幣別清單後換成排序後的新清單，並補上清單沒有的預設幣別 */
    @Test
    fun send_讀到幣別清單_排序並補上預設幣別() = testSettings(
        saved = customized.copy(defaultCurrencyCode = "JPY"),
        runningEffects = observing,
    ) {
        // Given
        catalog.succeed(listOf("USD", "EUR"))

        // When
        send(Started)

        // Then
        receive(CurrencyCodesLoaded(listOf("USD", "EUR"))) {
            copy(availableCurrencyCodes = listOf("EUR", "JPY", "USD"))
        }
    }

    /** 驗證幣別清單已經有預設幣別時不重複列出 */
    @Test
    fun send_幣別清單已有預設幣別_不重複() = testSettings(runningEffects = observing) {
        // Given
        catalog.succeed(listOf("USD", "TWD"))

        // When
        send(Started)

        // Then
        receive(CurrencyCodesLoaded(listOf("USD", "TWD"))) {
            copy(availableCurrencyCodes = listOf("TWD", "USD"))
        }
    }

    /** 驗證讀取幣別清單失敗時保留原本的清單 */
    @Test
    fun send_讀取幣別清單失敗_保留原本的清單() = testSettings(runningEffects = observing) {
        // Given
        catalog.fail()

        // When
        send(Started)

        // Then
        receive(CurrencyCodesLoaded(emptyList()))
    }

    /** 驗證讀到空的幣別清單時保留原本的清單 */
    @Test
    fun send_讀到空的幣別清單_保留原本的清單() = testSettings(runningEffects = observing) {
        // Given
        catalog.succeed(emptyList())

        // When
        send(Started)

        // Then
        receive(CurrencyCodesLoaded(emptyList()))
    }

    /** 驗證畫面再次出現時重新讀取幣別清單，啟動後才下載完成的清單也會列出來 */
    @Test
    fun send_畫面再次出現_重新讀取幣別清單() = testSettings(runningEffects = observing) {
        // Given
        catalog.succeed(emptyList())
        send(Started)
        receive(CurrencyCodesLoaded(emptyList()))

        // When
        catalog.succeed(listOf("USD", "TWD", "EUR"))
        send(SettingsIntent.ScreenAppeared)

        // Then
        receive(CurrencyCodesLoaded(listOf("USD", "TWD", "EUR"))) {
            copy(availableCurrencyCodes = listOf("EUR", "TWD", "USD"))
        }
        receive(AiKeySourceLoaded(AiKeySource.PROVIDED)) {
            copy(aiKeySource = AiKeySource.PROVIDED)
        }
        receive(AiModelMenuLoaded(menu)) { copy(aiModelMenu = menu, isAiModelMenuLoading = false) }
        assertEquals(2, catalog.requestCount)
    }

    // spectra-scenario: app-localization / Relaunch restores English
    /** 驗證選擇語言時保存一次整份設定 */
    @Test
    fun send_選擇語言_保存整份設定() = testSettings {
        // Given
        val expected = Preferences.defaults.copy(language = PreferredLanguage.ENGLISH)

        // When
        sendEdit(SettingsIntent.LanguageSelected(PreferredLanguage.ENGLISH), expected)

        // Then
        assertSavedOnce(expected)
    }

    // spectra-scenario: ai-order-summary / Toggle persists across launches
    /** 驗證開啟 AI 摘要時保存一次整份設定 */
    @Test
    fun send_開啟AI摘要_保存整份設定() = testSettings {
        // Given
        val expected = Preferences.defaults.copy(isAiSummaryEnabled = true)

        // When
        sendEdit(SettingsIntent.AiSummaryToggled(true), expected)

        // Then
        assertSavedOnce(expected)
    }

    // spectra-scenario: ai-order-summary / Saving settings writes the provider with the model
    /** 驗證選擇預設以外的摘要模型時保存一次整份設定 */
    @Test
    fun send_選擇摘要模型_保存選取的模型() = testSettings {
        // Given
        val expected = Preferences.defaults.copy(aiSummaryModel = "claude-haiku-5-5")

        // When
        val state = sendEdit(SettingsIntent.AiSummaryModelSelected("claude-haiku-5-5"), expected)

        // Then
        assertSavedOnce(expected)
        assertEquals("claude-haiku-5-5", state.aiModel.id)
    }

    // spectra-scenario: ai-order-summary / Saving settings writes the provider with the model
    /** 驗證選擇選單的預設模型時保存成跟隨預設；選擇內建的預設模型但選單的預設不是它時，保存模型代碼 */
    @Test
    fun send_選擇選單的預設模型_保存成跟隨預設() = testSettings {
        // Given
        val haikuMenu = AiModelMenu(menu.providers.map { it.copy(defaultModel = "claude-haiku-5-5") })
        backend.respond = { AiModelMenuResult.Success(haikuMenu.providers) }
        appear(loaded = haikuMenu)

        // When
        val chosen = sendEdit(
            SettingsIntent.AiSummaryModelSelected("claude-sonnet-5-6"),
            Preferences.defaults.copy(aiSummaryModel = "claude-sonnet-5-6"),
        )

        // Then
        assertEquals("claude-sonnet-5-6", storage.values[PreferencesCodec.AI_SUMMARY_MODEL_KEY])
        assertEquals("claude-sonnet-5-6", chosen.aiModel.id)

        // When
        val followed = sendEdit(SettingsIntent.AiSummaryModelSelected("claude-haiku-5-5"), Preferences.defaults)

        // Then
        assertEquals("", storage.values[PreferencesCodec.AI_SUMMARY_MODEL_KEY])
        assertEquals("claude-haiku-5-5", followed.aiModel.id)
    }

    // spectra-scenario: ai-order-summary / Choosing a model from the backend menu
    /** 驗證畫面出現後列出選單的全部模型與顯示名稱，選好的模型以選單的名稱顯示 */
    @Test
    fun send_畫面出現_列出後端提供的模型() = testSettings(saved = customized) {
        // Given / When
        val state = appear(loaded = menu)

        // Then
        assertEquals(AiModelOptions.Available(menu.providers.single().models), state.aiModelOptions)
        assertEquals(AiMenuModel("claude-haiku-5-5", "Claude Haiku 5.5"), state.aiModel)
    }

    // spectra-scenario: ai-order-summary / A user's own key with a model of the menu
    /** 驗證儲存自己的金鑰之後，選好的模型與可以選擇的模型都和儲存前相同，也不重新取得選單 */
    @Test
    fun send_選過模型後儲存自己的金鑰_模型與選單不變() = testSettings(saved = customized) {
        // Given
        val before = appear(loaded = menu)
        send(SettingsIntent.AiKeyEditorOpened) { copy(aiKeyEditor = AiKeyEditor()) }

        // When
        send(SettingsIntent.AiKeySaveTapped(SecretText("own-key-for-test"))) {
            copy(aiKeyEditor = AiKeyEditor(operation = AiKeyOperation.SAVE))
        }
        lateinit var saved: SettingsState
        receive(AiKeyWriteFinished(AiKeyOperation.SAVE, CredentialWriteResult.Succeeded)) {
            saved = copy(aiKeySource = AiKeySource.OWN, aiKeyEditor = null)
            saved
        }
        receive(AiKeySourceLoaded(AiKeySource.OWN))

        // Then
        assertEquals(AiModelOptions.Available(menu.providers.single().models), saved.aiModelOptions)
        assertEquals(before.aiModelOptions, saved.aiModelOptions)
        assertEquals(AiMenuModel("claude-haiku-5-5", "Claude Haiku 5.5"), saved.aiModel)
        assertEquals(1, backend.requestCount)
    }

    // spectra-scenario: ai-order-summary / The menu has never been received
    /** 驗證從未收到選單而且取得失敗時沒有可選擇的模型，仍知道目前使用的模型；重試期間是載入中，成功後列出模型 */
    @Test
    fun send_從未收到選單_沒有可選擇的模型並可以重試() = testSettings {
        // Given
        backend.respond = { AiModelMenuResult.Failed(NetworkFailure.Transport) }

        // When
        val failed = appear(loaded = null, faultCode = "Transport")

        // Then
        assertEquals(AiModelOptions.Unavailable, failed.aiModelOptions)
        assertEquals("claude-sonnet-5-6", failed.aiModel.id)

        // When
        backend.respond = {
            delay(3.seconds)
            AiModelMenuResult.Success(menu.providers)
        }
        send(SettingsIntent.AiModelMenuRetryTapped) {
            copy(isAiModelMenuLoading = true).also { assertEquals(AiModelOptions.Loading, it.aiModelOptions) }
        }
        testScope.testScheduler.advanceTimeBy(4.seconds)

        // Then
        val loaded = receiveModelMenu(menu)
        assertEquals(AiModelOptions.Available(menu.providers.single().models), loaded.aiModelOptions)
    }

    // spectra-scenario: ai-order-summary / The menu cannot be refreshed
    /** 驗證選單在兩天前收到時，正在更新與更新失敗都列出上次的模型 */
    @Test
    fun send_過期的選單更新失敗_列出上次的模型() = testSettings {
        // Given
        val received = appear(loaded = menu)
        testScope.testScheduler.advanceTimeBy(48.hours)
        backend.respond = { AiModelMenuResult.Failed(NetworkFailure.Http(statusCode = 503)) }

        // When
        val state = appear(loaded = menu, faultCode = "Http")

        // Then
        val updating = received.copy(isAiModelMenuLoading = true)
        assertEquals(AiModelOptions.Available(menu.providers.single().models), updating.aiModelOptions)
        assertEquals(AiModelOptions.Available(menu.providers.single().models), state.aiModelOptions)
        assertEquals(2, backend.requestCount)
    }

    // spectra-scenario: ai-order-summary / The backend offers a provider that this version does not support
    /** 驗證選單有這個版本不支援的供應商時只列出支援的，沒有回報失敗；只剩不支援的時候沒有可選擇的模型 */
    @Test
    fun send_選單有不支援的供應商_只列出支援的模型() = testSettings {
        // Given
        val other = AiMenuProvider("other", "example-model", listOf(AiMenuModel("example-model", "Example")))
        val mixed = AiModelMenu(listOf(other) + menu.providers)
        val unsupported = AiModelMenu(listOf(other))

        // When
        backend.respond = { AiModelMenuResult.Success(mixed.providers) }
        val state = appear(loaded = mixed)

        // Then
        assertEquals(AiModelOptions.Available(menu.providers.single().models), state.aiModelOptions)

        // When
        testScope.testScheduler.advanceTimeBy(25.hours)
        backend.respond = { AiModelMenuResult.Success(unsupported.providers) }
        val lastState = appear(loaded = unsupported)

        // Then
        assertEquals(AiModelOptions.Unavailable, lastState.aiModelOptions)
    }

    /** 驗證剛收到的選單沒有支援的供應商時，重試不沿用它，而是重新向後端取得 */
    @Test
    fun send_剛收到的選單沒有支援的供應商_重試時重新取得() = testSettings {
        // Given
        val unsupported = AiModelMenu(
            listOf(AiMenuProvider("other", "example-model", listOf(AiMenuModel("example-model", "Example")))),
        )
        backend.respond = { AiModelMenuResult.Success(unsupported.providers) }
        appear(loaded = unsupported)
        backend.respond = { AiModelMenuResult.Success(menu.providers) }

        // When
        send(SettingsIntent.AiModelMenuRetryTapped) { copy(isAiModelMenuLoading = true) }

        // Then
        val state = receiveModelMenu(menu)
        assertEquals(AiModelOptions.Available(menu.providers.single().models), state.aiModelOptions)
        assertEquals(2, backend.requestCount)
    }

    // spectra-scenario: ai-order-summary / A custom model is available only in Debug
    /** 驗證選單以外的模型只有允許自行輸入時才使用，不允許時顯示預設模型，保存的內容不變 */
    @Test
    fun aiModel_保存選單以外的模型_只有允許自行輸入時使用() {
        for ((allowsCustomModels, model) in listOf(true to "example-model", false to "claude-sonnet-5-6")) {
            testSettings(
                saved = customized.copy(aiSummaryModel = "example-model"),
                allowsCustomModels = allowsCustomModels,
            ) {
                // Given / When
                val state = appear(loaded = menu)

                // Then
                assertEquals(allowsCustomModels, state.allowsCustomAiModel)
                assertEquals(model, state.aiModel.id)
                assertEquals("example-model", PreferencesCodec(storage).read().aiSummaryModel)
            }
        }
    }

    // spectra-scenario: shared-presentation-store / Changing the default currency
    /** 驗證選擇日圓後，每個鍵保存的值與格式和原本的設定頁寫入的相同 */
    @Test
    fun send_選擇預設幣別_保存的鍵與格式不變() = testSettings {
        // Given
        val expected = Preferences.defaults.copy(defaultCurrencyCode = "JPY")

        // When
        sendEdit(SettingsIntent.DefaultCurrencySelected("JPY"), expected)

        // Then
        val expectedValues = mapOf<String, Any>(
            "settings.language" to "traditionalChinese",
            "settings.defaultCurrency" to "JPY",
            "settings.monthlyProfitGoalTwd" to 80_000.0,
            "settings.useAiSummary" to false,
            "settings.aiSummaryProvider" to "anthropic",
            "settings.aiSummaryModel" to "",
            "settings.isBiometricUnlockEnabled" to false,
            "settings.telemetryConsent" to "undecided",
        )
        assertEquals<Map<String, Any>>(expectedValues, storage.values)
    }

    // spectra-scenario: app-settings / A settings write reaches every screen
    /** 驗證修改月目標時保存一次正規化後的整份設定 */
    @Test
    fun send_修改月目標_保存正規化的目標() = testSettings {
        // Given
        val expected = Preferences.defaults.copy(monthlyProfitGoalTwd = "120000")

        // When
        sendEdit(SettingsIntent.MonthlyGoalChanged("0120000.00"), expected)

        // Then
        assertSavedOnce(expected)
    }

    // spectra-scenario: app-settings / Rapid edits keep the last value
    // spectra-scenario: app-settings / Rapid edits keep the last value / three keystrokes
    /** 驗證寫入還沒開始就接連修改月目標時，仍依輸入的順序寫入，最後保存的是最後輸入的值 */
    @Test
    fun send_連續修改月目標_依輸入的順序寫入() = testSettings(saved = customized.copy(monthlyProfitGoalTwd = "0")) {
        // Given
        val amounts = listOf("1", "12", "120")

        // When
        amounts.forEachIndexed { index, amount ->
            val expected = customized.copy(monthlyProfitGoalTwd = amount)
            send(SettingsIntent.MonthlyGoalChanged(amount)) {
                copy(preferences = expected, pendingWriteCount = index + 1)
            }
        }
        // 前兩次寫入完成時還有後面的修改，畫面停在最後輸入的值
        amounts.forEachIndexed { index, amount ->
            receive(PreferencesWriteFinished(customized.copy(monthlyProfitGoalTwd = amount))) {
                copy(pendingWriteCount = amounts.lastIndex - index)
            }
        }

        // Then
        val writtenGoals = storage.writes
            .filter { it.first == PreferencesCodec.MONTHLY_PROFIT_GOAL_KEY }
            .map { it.second }
        assertEquals(listOf<Any>(1.0, 12.0, 120.0), writtenGoals)
        assertEquals("120", PreferencesCodec(storage).read().monthlyProfitGoalTwd)
    }

    /** 驗證讀不懂的月目標不當成 0：畫面的值不變，也不保存 */
    @Test
    fun send_月目標讀不懂_不改變也不保存() = testSettings {
        // Given
        val unreadableAmounts = listOf("", "12.", "1,200", "abc")

        // When
        for (amount in unreadableAmounts) {
            send(SettingsIntent.MonthlyGoalChanged(amount))
        }
        testScope.testScheduler.runCurrent()

        // Then
        assertNothingSaved()
    }

    /** 驗證寫入丟出例外時回報錯誤，畫面改回目前保存的值 */
    @Test
    fun send_寫入丟出例外_回報錯誤並改回保存的值() = testSettings {
        // Given
        storage.failingWriteCount = 1
        val expected = Preferences.defaults.copy(isAiSummaryEnabled = true)

        // When
        send(SettingsIntent.AiSummaryToggled(true)) { copy(preferences = expected, pendingWriteCount = 1) }

        // Then
        expectFault(StoreFaultKind.EFFECT_FAILED)
        receive(PreferencesWriteFailed) { copy(pendingWriteCount = 0) }
        receive(SavedPreferencesReloaded(Preferences.defaults)) { copy(preferences = Preferences.defaults) }
    }

    /** 驗證前一次寫入失敗、後一次成功時，全部完成後畫面是實際保存的內容 */
    @Test
    fun send_第一次寫入失敗第二次成功_畫面是保存的內容() = testSettings {
        // Given
        storage.failingWriteCount = 1
        val english = Preferences.defaults.copy(language = PreferredLanguage.ENGLISH)
        val both = english.copy(defaultCurrencyCode = "JPY")
        val saved = Preferences.defaults.copy(defaultCurrencyCode = "JPY")

        // When
        send(SettingsIntent.LanguageSelected(PreferredLanguage.ENGLISH)) {
            copy(preferences = english, pendingWriteCount = 1)
        }
        send(SettingsIntent.DefaultCurrencySelected("JPY")) { copy(preferences = both, pendingWriteCount = 2) }

        // Then
        expectFault(StoreFaultKind.EFFECT_FAILED)
        receive(PreferencesWriteFailed) { copy(pendingWriteCount = 1) }
        receive(PreferencesWriteFinished(saved)) { copy(preferences = saved, pendingWriteCount = 0) }
        receive(SavedPreferencesReloaded(saved))
    }

    /** 驗證別處修改保存的設定時，開著的設定頁跟著更新 */
    @Test
    fun update_別處修改設定_更新狀態而且不送出輸出() = testSettings(runningEffects = observing) {
        // Given
        startObserving()

        // When
        repository.update { customized }

        // Then
        receive(SavedPreferencesReceived(customized)) { copy(preferences = customized) }
        expectOutputs()
    }

    /** 驗證寫入完成前收到不含這次修改的保存內容時不套用，完成後畫面有兩邊的修改 */
    @Test
    fun send_寫入完成前收到別處的修改_不回到舊值() = testSettings(runningEffects = observing) {
        // Given
        startObserving()
        val elsewhere = Preferences.defaults.copy(defaultCurrencyCode = "KRW")
        val edited = Preferences.defaults.copy(language = PreferredLanguage.ENGLISH)
        val both = elsewhere.copy(language = PreferredLanguage.ENGLISH)

        // When
        // 別處的通知排在這次寫入之前，設定頁收到時自己的修改還沒寫入
        repository.update { elsewhere }
        send(SettingsIntent.LanguageSelected(PreferredLanguage.ENGLISH)) {
            copy(preferences = edited, pendingWriteCount = 1)
        }

        // Then
        receive(SavedPreferencesReceived(elsewhere))
        receive(PreferencesWriteFinished(both)) { copy(preferences = both, pendingWriteCount = 0) }
        receive(SavedPreferencesReceived(both))
    }

    /** 驗證訂閱中接連修改兩項時，寫入完成與之後的通知都不讓畫面回到舊值 */
    @Test
    fun send_訂閱中接連修改兩項_途中不回到舊值() = testSettings(runningEffects = observing) {
        // Given
        startObserving()
        val english = Preferences.defaults.copy(language = PreferredLanguage.ENGLISH)
        val both = english.copy(defaultCurrencyCode = "JPY")

        // When
        send(SettingsIntent.LanguageSelected(PreferredLanguage.ENGLISH)) {
            copy(preferences = english, pendingWriteCount = 1)
        }
        send(SettingsIntent.DefaultCurrencySelected("JPY")) { copy(preferences = both, pendingWriteCount = 2) }

        // Then
        receive(PreferencesWriteFinished(english)) { copy(pendingWriteCount = 1) }
        receive(PreferencesWriteFinished(both)) { copy(pendingWriteCount = 0) }
        receive(SavedPreferencesReceived(both))
    }

    /** 驗證兩個設定頁共用設定時，甲改語言、乙改幣別後兩項都保存，兩邊的畫面相同 */
    @Test
    fun send_兩個設定頁各改一項_兩項都保存而且畫面相同() = runTest {
        // 不用 `StoreTester`：受測的是兩個 Store 經同一個 repository 互相更新
        // Given
        val sharedRepository = PreferencesRepository(storage, backgroundScope)
        val first = openStore(sharedRepository)
        val second = openStore(sharedRepository)
        testScheduler.runCurrent()

        // When
        // 乙修改時還沒收到甲的修改
        first.send(SettingsIntent.LanguageSelected(PreferredLanguage.ENGLISH))
        second.send(SettingsIntent.DefaultCurrencySelected("JPY"))
        testScheduler.runCurrent()
        val firstPreferences = first.state.value.preferences
        val secondPreferences = second.state.value.preferences
        first.close()
        second.close()
        testScheduler.runCurrent()

        // Then
        val expected = Preferences.defaults.copy(language = PreferredLanguage.ENGLISH, defaultCurrencyCode = "JPY")
        assertEquals(expected, PreferencesCodec(storage).read())
        assertEquals(expected, firstPreferences)
        assertEquals(expected, secondPreferences)
    }

    // spectra-scenario: app-lock / Successful authentication enables protection
    /** 驗證本機驗證成功後才啟用 App 鎖定，並保存整份設定 */
    @Test
    fun send_開啟App鎖定而且驗證成功_啟用並保存整份設定() = testSettings(saved = customized) {
        // Given
        val expected = customized.copy(isBiometricUnlockEnabled = true)

        // When
        send(SettingsIntent.AppLockToggled(true))

        // Then
        receive(AuthenticationFinished(AuthenticationResult.SUCCESS)) {
            copy(preferences = expected, pendingWriteCount = 1)
        }
        receive(PreferencesWriteFinished(expected)) { copy(pendingWriteCount = 0) }
        assertSavedOnce(expected)
        assertEquals(listOf(BiometricAuthenticationPurpose.ENABLE_APP_LOCK), authenticator.purposes.toList())
    }

    // spectra-scenario: app-lock / Failed authentication leaves protection off
    /** 驗證本機驗證失敗或取消時維持關閉並顯示說明，不保存；關閉說明後可以再試 */
    @Test
    fun send_開啟App鎖定但驗證失敗或取消_維持關閉並顯示說明() = testSettings {
        for (result in listOf(AuthenticationResult.FAILURE, AuthenticationResult.CANCELLED)) {
            // Given
            authenticator.respond = { result }

            // When
            send(SettingsIntent.AppLockToggled(true))

            // Then
            receive(AuthenticationFinished(result)) { copy(alert = SettingsAlert.AUTHENTICATION_FAILED) }
            send(SettingsIntent.AlertDismissed) { copy(alert = null) }
        }
        assertNothingSaved()
    }

    /** 驗證平台丟出錯誤時當成驗證失敗，維持關閉並顯示說明 */
    @Test
    fun send_開啟App鎖定但平台丟出錯誤_維持關閉並顯示說明() = testSettings {
        // Given
        authenticator.respond = { error("驗證中斷") }

        // When
        send(SettingsIntent.AppLockToggled(true))

        // Then
        receive(AuthenticationFinished(AuthenticationResult.FAILURE)) {
            copy(alert = SettingsAlert.AUTHENTICATION_FAILED)
        }
        assertNothingSaved()
    }

    // spectra-scenario: app-lock / Unsupported device cannot enable protection
    /** 驗證裝置不能進行本機驗證時維持關閉並顯示說明，不要求驗證也不保存 */
    @Test
    fun send_開啟App鎖定但裝置不支援_顯示說明而且不要求驗證() = testSettings {
        // Given
        authenticator.canAuthenticate = false

        // When
        send(SettingsIntent.AppLockToggled(true))

        // Then
        receive(AuthenticationFinished(AuthenticationResult.UNAVAILABLE)) {
            copy(alert = SettingsAlert.DEVICE_UNSUPPORTED)
        }
        send(SettingsIntent.AlertDismissed) { copy(alert = null) }
        assertTrue(authenticator.purposes.isEmpty(), "要求了驗證")
        assertNothingSaved()
    }

    /** 驗證上一次驗證還沒結束又要求啟用時，只採用最後一次的結果 */
    @Test
    fun send_驗證途中再次開啟App鎖定_只採用最後一次的結果() = testSettings {
        // Given
        val expected = Preferences.defaults.copy(isBiometricUnlockEnabled = true)
        var isFirstCancelled = false
        authenticator.respond = {
            try {
                awaitCancellation()
            } finally {
                isFirstCancelled = true
            }
        }
        send(SettingsIntent.AppLockToggled(true))
        testScope.testScheduler.runCurrent()
        authenticator.respond = { AuthenticationResult.SUCCESS }

        // When
        send(SettingsIntent.AppLockToggled(true))

        // Then
        receive(AuthenticationFinished(AuthenticationResult.SUCCESS)) {
            copy(preferences = expected, pendingWriteCount = 1)
        }
        receive(PreferencesWriteFinished(expected)) { copy(pendingWriteCount = 0) }
        assertTrue(isFirstCancelled, "第一次驗證沒有取消")
        assertEquals(2, authenticator.purposes.size)
    }

    /** 驗證關閉 App 鎖定不經驗證，立刻保存整份設定 */
    @Test
    fun send_關閉App鎖定_不經驗證立刻保存() = testSettings(saved = customized.copy(isBiometricUnlockEnabled = true)) {
        // Given / When
        sendEdit(SettingsIntent.AppLockToggled(false), expected = customized)

        // Then
        assertTrue(authenticator.purposes.isEmpty(), "要求了驗證")
        assertSavedOnce(customized)
    }

    // spectra-scenario: telemetry-transparency / Changing the choice in settings applies at once
    /** 驗證切換收集紀錄時保存一次整份設定，開啟與關閉都不需要驗證 */
    @Test
    fun send_切換收集紀錄_保存整份設定() = testSettings(saved = customized) {
        // Given
        val denied = customized.copy(telemetryConsent = TelemetryConsent.DENIED)

        // When / Then
        sendEdit(SettingsIntent.TelemetryToggled(false), expected = denied)
        assertSavedOnce(denied)
        storage.writes.clear()
        sendEdit(SettingsIntent.TelemetryToggled(true), expected = customized)
        assertSavedOnce(customized)
        assertTrue(authenticator.purposes.isEmpty(), "要求了驗證")
    }

    /** 驗證點選資料遷移狀態送出一次前往狀態頁的輸出，狀態不變 */
    @Test
    fun send_點選資料遷移狀態_輸出前往狀態頁() = testSettings {
        // Given / When
        send(SettingsIntent.MigrationStatusTapped)

        // Then
        expectOutputs(SettingsOutput.Navigate(Destination.MigrationStatus))
    }

    // spectra-scenario: shared-presentation-store / A platform without legacy data
    /** 驗證沒有舊版資料時不會送出資料遷移狀態頁這個目的地 */
    @Test
    fun send_沒有舊版資料_不送出資料遷移狀態頁() = testSettings(legacyData = LegacyDataState.ABSENT) {
        // Given / When
        send(SettingsIntent.MigrationStatusTapped)

        // Then
        expectOutputs()
    }

    // spectra-scenario: shared-presentation-store / A platform without legacy data
    /** 驗證只有沒有舊版資料時不顯示資料遷移狀態頁的入口，還沒匯入與已經匯入都顯示 */
    @Test
    fun makeSettingsStore_舊版資料的每種狀態_只有不存在時沒有入口() = runTest {
        // 不用 `StoreTester`：受測的是建立 Store 的函式與第一個狀態
        // Given / When
        val entries = LegacyDataState.entries.associateWith { legacyData ->
            val store = openStore(legacyData = legacyData)
            store.state.value.showsMigrationStatusEntry
                .also { store.close() }
        }
        testScheduler.runCurrent()

        // Then
        val expected = mapOf(
            LegacyDataState.ABSENT to false,
            LegacyDataState.PENDING_IMPORT to true,
            LegacyDataState.IMPORTED to true,
        )
        assertEquals(expected, entries)
    }

    /** 驗證修改後立刻離開時，設定仍會寫入 */
    @Test
    fun close_修改後立刻離開_仍會寫入() = runTest {
        // 不用 `StoreTester`：它的 `finish` 會先等寫入結束才關閉
        // Given
        val store = openStore()
        val expected = Preferences.defaults.copy(language = PreferredLanguage.ENGLISH)

        // When
        store.send(SettingsIntent.LanguageSelected(PreferredLanguage.ENGLISH))
        store.close()
        testScheduler.runCurrent()

        // Then
        assertSavedOnce(expected)
    }

    /** 驗證等待本機驗證時離開會取消驗證，不啟用也不保存 */
    @Test
    fun close_驗證途中離開_取消驗證而且不保存() = runTest {
        // 不用 `StoreTester`：要在驗證還沒結束時關閉
        // Given
        var isCancelled = false
        authenticator.respond = {
            try {
                awaitCancellation()
            } finally {
                isCancelled = true
            }
        }
        val store = openStore()
        store.send(SettingsIntent.AppLockToggled(true))
        testScheduler.runCurrent()

        // When
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(1, authenticator.purposes.size)
        assertTrue(isCancelled, "驗證沒有取消")
        assertEquals(Preferences.defaults, store.state.value.preferences)
        assertNothingSaved()
    }

    /**
     * 以窮舉的方式測試設定頁的 reducer
     *
     * @param saved 建立前已經保存的設定
     * @param legacyData 舊版資料的狀態
     * @param allowsCustomModels 是否可以使用選單以外的模型
     * @param runningEffects 測試結束時預期還在執行的副作用
     * @param body 送出意圖並說明結果
     * @return 測試的結果
     */
    private fun testSettings(
        saved: Preferences = Preferences.defaults,
        legacyData: LegacyDataState = LegacyDataState.IMPORTED,
        allowsCustomModels: Boolean = false,
        runningEffects: Set<EffectKey> = emptySet(),
        body: suspend StoreTester<SettingsState, SettingsIntent, SettingsOutput>.() -> Unit,
    ): TestResult {
        save(saved)
        return testStore(
            runningEffects = runningEffects,
            makeReducer = {
                repository = PreferencesRepository(storage, backgroundScope)
                SettingsReducer(
                    preferencesRepository = repository,
                    authenticator = authenticator,
                    currencyCatalog = catalog,
                    nameCollator = collator,
                    userCredentials = userCredentials,
                    menus = makeMenus(),
                    selection = AiModelSelection(allowsCustomModels),
                    appVersion = "3.0.0 (430)",
                    legacyData = legacyData,
                )
            },
            body = body,
        )
    }

    /**
     * 以正式的建立函式開啟設定頁的 Store
     *
     * @param preferencesRepository 讀寫設定；沒有指定時建立新的
     * @param legacyData 舊版資料的狀態
     * @return 還沒執行任何副作用的 Store
     */
    private fun TestScope.openStore(
        preferencesRepository: PreferencesRepository = PreferencesRepository(storage, backgroundScope),
        legacyData: LegacyDataState = LegacyDataState.IMPORTED,
    ): Store<SettingsState, SettingsIntent, SettingsOutput> = makeSettingsStore(
        runtime = makeTestRuntime(),
        preferencesRepository = preferencesRepository,
        authenticator = authenticator,
        currencyCatalog = catalog,
        nameCollator = collator,
        userCredentials = userCredentials,
        menus = makeMenus(),
        selection = AiModelSelection(allowsCustomModels = false),
        appVersion = "3.0.0 (430)",
        legacyData = legacyData,
    )

    /**
     * 建立使用 [backend] 的模型選單，時間是測試的虛擬時間
     *
     * @return 還沒收到選單的 [AiModelMenuRepository]
     */
    private fun TestScope.makeMenus(): AiModelMenuRepository {
        val clock = object : Clock {
            override fun now(): Instant = Instant.fromEpochMilliseconds(currentTime)
        }
        return AiModelMenuRepository(backend, FakePreferenceStorage(), backgroundScope, clock)
    }

    /**
     * 送出畫面出現的意圖，並說明取得模型選單的結果；幣別清單以空清單讀完，沒有自己的金鑰
     *
     * @param loaded 取得之後的選單；從未收到時為 `null`
     * @param faultCode 紀錄裡的失敗種類；預期成功時為 `null`
     * @return 取得選單之後的狀態
     */
    private fun StoreTester<SettingsState, SettingsIntent, SettingsOutput>.appear(
        loaded: AiModelMenu?,
        faultCode: String? = null,
    ): SettingsState {
        catalog.succeed(emptyList())
        send(SettingsIntent.ScreenAppeared) { copy(isAiModelMenuLoading = true) }
        receive(CurrencyCodesLoaded(emptyList()))
        receive(AiKeySourceLoaded(AiKeySource.PROVIDED)) { copy(aiKeySource = AiKeySource.PROVIDED) }
        val state = receiveModelMenu(loaded)
        if (faultCode != null) {
            expectFault(StoreFaultKind.LOAD_FAILED, detail = "RecordingReducer：LOAD_AI_MODEL_MENU，$faultCode")
        }
        return state
    }

    /**
     * 說明取得模型選單的結果
     *
     * @param menu 取得之後的選單；從未收到時為 `null`
     * @return 取得選單之後的狀態
     */
    private fun StoreTester<SettingsState, SettingsIntent, SettingsOutput>.receiveModelMenu(
        menu: AiModelMenu?,
    ): SettingsState {
        lateinit var state: SettingsState
        receive(AiModelMenuLoaded(menu)) {
            state = copy(aiModelMenu = menu, isAiModelMenuLoading = false)
            state
        }
        return state
    }

    /**
     * 送出一個修改，並說明狀態與寫入
     *
     * @param intent 使用者的修改
     * @param expected 修改後的整份設定
     * @return 寫入完成後的狀態
     */
    private fun StoreTester<SettingsState, SettingsIntent, SettingsOutput>.sendEdit(
        intent: SettingsIntent,
        expected: Preferences,
    ): SettingsState {
        send(intent) { copy(preferences = expected, pendingWriteCount = 1) }
        lateinit var state: SettingsState
        receive(PreferencesWriteFinished(expected)) {
            state = copy(pendingWriteCount = 0)
            state
        }
        return state
    }

    /** 送出開始的意圖讓設定頁訂閱保存的設定，幣別清單以空清單讀完 */
    private fun StoreTester<SettingsState, SettingsIntent, SettingsOutput>.startObserving() {
        catalog.succeed(emptyList())
        send(Started)
        receive(CurrencyCodesLoaded(emptyList()))
    }

    /**
     * 準備建立 Store 之前已經保存的設定，不算進寫入的紀錄
     *
     * @param preferences 已經保存的設定
     */
    private fun save(preferences: Preferences) {
        PreferencesCodec(storage).write(preferences)
        storage.writes.clear()
    }

    /**
     * 確認八個鍵各寫入一次，而且讀回來的內容相同
     *
     * @param expected 預期保存的設定
     */
    private fun assertSavedOnce(expected: Preferences) {
        assertEquals(expected, PreferencesCodec(storage).read())
        assertEquals(8, storage.writes.size)
        assertEquals(8, storage.writes.distinctBy { it.first }.size)
    }

    /** 確認沒有任何寫入 */
    private fun assertNothingSaved() {
        assertTrue(storage.writes.isEmpty(), "寫入了 ${storage.writes}")
    }

    /** 依 [respond] 提供模型選單的後端 */
    private inner class FakeMenuService : BackendAiService {

        /** 收到選單請求時的回應 */
        var respond: suspend () -> AiModelMenuResult = { AiModelMenuResult.Success(menu.providers) }

        /** 收到選單請求的次數 */
        var requestCount = 0
            private set

        /**
         * 記下請求並回傳 [respond] 的結果
         *
         * @return [respond] 的結果
         */
        override suspend fun fetchModelMenu(): AiModelMenuResult {
            requestCount += 1
            return respond()
        }

        /**
         * 設定頁不使用憑證
         *
         * @param providerId 供應商代碼
         * @return 不會返回
         * @throws IllegalStateException 被呼叫時
         */
        override suspend fun issueCredential(providerId: String): AiCredentialIssueResult = error("測試沒有準備憑證")
    }
}
