package com.leoho.buyledger.shared.presentation.settings

import com.leoho.buyledger.shared.capabilities.AiModelMenuLookup
import com.leoho.buyledger.shared.capabilities.AiModelMenuRepository
import com.leoho.buyledger.shared.capabilities.AiModelSelection
import com.leoho.buyledger.shared.capabilities.AuthenticationResult
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticationPurpose
import com.leoho.buyledger.shared.capabilities.BiometricAuthenticator
import com.leoho.buyledger.shared.capabilities.CredentialStorageFailure
import com.leoho.buyledger.shared.capabilities.CredentialWriteResult
import com.leoho.buyledger.shared.capabilities.CurrencyCatalogProvider
import com.leoho.buyledger.shared.capabilities.LegacyDataState
import com.leoho.buyledger.shared.capabilities.Preferences
import com.leoho.buyledger.shared.capabilities.PreferencesRepository
import com.leoho.buyledger.shared.capabilities.SecretText
import com.leoho.buyledger.shared.capabilities.SecureCredentialStorage
import com.leoho.buyledger.shared.capabilities.TelemetryConsent
import com.leoho.buyledger.shared.capabilities.authenticateOrFailure
import com.leoho.buyledger.shared.capabilities.deleteOrFailure
import com.leoho.buyledger.shared.capabilities.readOrNull
import com.leoho.buyledger.shared.capabilities.saveOrFailure
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.presentation.CommitResult
import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer
import com.leoho.buyledger.shared.presentation.currency.initialCurrencyCodes
import com.leoho.buyledger.shared.presentation.currency.loadCurrencyCodes
import com.leoho.buyledger.shared.presentation.currency.mergedCurrencyCodes
import kotlin.time.Duration
import kotlinx.coroutines.flow.dropWhile

/** 設定頁副作用的鍵 */
internal enum class SettingsEffectKey : EffectKey {

    /** 訂閱保存的設定，讓別處的修改更新開著的設定頁 */
    OBSERVE_PREFERENCES,

    /** 讀取快取的幣別清單 */
    LOAD_CURRENCY_CODES,

    /** 取得 AI 模型選單；再次要求時只停止等待，請求照常進行 */
    LOAD_AI_MODEL_MENU,

    /** 讀取 AI 摘要目前使用誰的金鑰 */
    LOAD_AI_KEY_SOURCE,

    /** 儲存或清除自填的金鑰 */
    WRITE_AI_KEY,

    /** 啟用 App 鎖定前的本機驗證；再次要求時取消上一次 */
    AUTHENTICATE,

    /** 把一個修改寫進保存的設定 */
    WRITE_PREFERENCES,

    /** 寫入失敗後讀回目前保存的設定 */
    RELOAD_PREFERENCES,
}

/**
 * 設定頁的邏輯：使用者一修改就以保存的設定為底寫入，其他畫面訂閱保存的設定
 *
 * 別處的修改經訂閱更新畫面；自己的寫入全部完成之前不套用保存的內容，畫面才不會回到舊值
 *
 * @property preferencesRepository 讀寫設定
 * @property authenticator 啟用 App 鎖定前的本機驗證
 * @property currencyCatalog 快取的幣別清單
 * @property nameCollator 幣別代碼的排序規則
 * @property menus 後端提供的 AI 模型選單
 * @property selection 決定 AI 摘要使用哪一個模型
 * @property userCredentials 保存使用者自填金鑰的安全儲存
 * @property appVersion 平台提供的 App 版本與建置號
 * @property legacyData 舊版資料的狀態
 */
internal class SettingsReducer(
    private val preferencesRepository: PreferencesRepository,
    private val authenticator: BiometricAuthenticator,
    private val currencyCatalog: CurrencyCatalogProvider,
    private val nameCollator: NameCollator,
    private val menus: AiModelMenuRepository,
    private val selection: AiModelSelection,
    private val userCredentials: SecureCredentialStorage,
    private val appVersion: String,
    private val legacyData: LegacyDataState,
) : Reducer<SettingsState, SettingsIntent, SettingsOutput> {

    /**
     * 以保存的設定與上次收到的模型選單建立第一個狀態
     *
     * 畫面出現後才取得選單，在那之前也算載入中，才不會先顯示無法取得
     *
     * @return 還沒讀到幣別清單的狀態
     */
    override fun initialState(): SettingsState = SettingsState(
        preferences = preferencesRepository.current(),
        availableCurrencyCodes = initialCurrencyCodes,
        biometryKind = authenticator.biometryKind(),
        alert = null,
        appVersion = appVersion,
        showsMigrationStatusEntry = legacyData != LegacyDataState.ABSENT,
        aiModelMenu = menus.current(),
        isAiModelMenuLoading = true,
        allowsCustomAiModel = selection.allowsCustomModels,
        aiKeySource = null,
        aiKeyEditor = null,
    )

    /**
     * 處理一個意圖
     *
     * @param state 目前的狀態
     * @param intent 要處理的意圖
     * @return 新的狀態、要啟動的副作用與要送出的輸出
     */
    override fun reduce(
        state: SettingsState,
        intent: SettingsIntent,
    ): Next<SettingsState, SettingsIntent, SettingsOutput> = when (intent) {
        Started -> Next(
            state,
            effects = listOf(observePreferences(state.preferences), readCurrencyCodes()),
        )
        SettingsIntent.ScreenAppeared -> Next(
            state.copy(isAiModelMenuLoading = true),
            effects = listOf(
                readCurrencyCodes(),
                readAiKeySource(state),
                loadModelMenu(state) { menus.obtain(Duration.INFINITE) },
            ),
        )
        is CurrencyCodesLoaded -> Next(
            state.copy(
                availableCurrencyCodes = mergedCurrencyCodes(
                    intent.codes,
                    current = state.availableCurrencyCodes,
                    selected = state.preferences.defaultCurrencyCode,
                    nameCollator,
                ),
            ),
        )
        is SettingsIntent.LanguageSelected -> save(state) { it.copy(language = intent.language) }
        is SettingsIntent.AiSummaryToggled -> save(state) { it.copy(isAiSummaryEnabled = intent.isEnabled) }
        is SettingsIntent.AiSummaryModelSelected -> selectModel(state, intent.model)
        SettingsIntent.AiModelMenuRetryTapped -> Next(
            state.copy(isAiModelMenuLoading = true),
            effects = listOf(loadModelMenu(state) { menus.refresh() }),
        )
        is AiModelMenuLoaded -> Next(state.copy(aiModelMenu = intent.menu, isAiModelMenuLoading = false))
        is AiKeySourceLoaded -> Next(state.copy(aiKeySource = intent.source))
        // 已經開啟時不重設，寫入中的標記才不會被清掉
        SettingsIntent.AiKeyEditorOpened ->
            Next(if (state.aiKeyEditor == null) state.copy(aiKeyEditor = AiKeyEditor()) else state)
        SettingsIntent.AiKeyEditorDismissed ->
            if (state.isWritingAiKey) Next(state) else Next(state.copy(aiKeyEditor = null))
        is SettingsIntent.AiKeySaveTapped -> saveAiKey(state, intent.key)
        SettingsIntent.AiKeyClearTapped -> confirmAiKeyClear(state, isConfirming = true)
        SettingsIntent.AiKeyClearCancelled -> confirmAiKeyClear(state, isConfirming = false)
        SettingsIntent.AiKeyClearConfirmed ->
            writeAiKey(state, AiKeyOperation.CLEAR) { userCredentials.deleteOrFailure(it) }
        is AiKeyWriteFinished -> finishAiKeyWrite(state, intent)
        is SettingsIntent.DefaultCurrencySelected -> save(state) { it.copy(defaultCurrencyCode = intent.code) }
        is SettingsIntent.MonthlyGoalChanged -> changeMonthlyGoal(state, intent.amountTwd)
        is SettingsIntent.AppLockToggled -> toggleAppLock(state, intent.isEnabled)
        // 平台的開關由 App 層級的狀態套用，它訂閱同一份設定
        is SettingsIntent.TelemetryToggled -> save(state) {
            it.copy(telemetryConsent = if (intent.isAllowed) TelemetryConsent.GRANTED else TelemetryConsent.DENIED)
        }
        is AuthenticationFinished -> finishAuthentication(state, intent.result)
        SettingsIntent.AlertDismissed -> Next(state.copy(alert = null))
        SettingsIntent.MigrationStatusTapped -> openMigrationStatus(state)
        is SavedPreferencesReceived -> showSaved(state, intent.preferences)
        is SavedPreferencesReloaded -> showSaved(state, intent.saved)
        is PreferencesWriteFinished ->
            showSaved(state.copy(pendingWriteCount = state.pendingWriteCount - 1), intent.saved)
        PreferencesWriteFailed -> Next(
            state.copy(pendingWriteCount = state.pendingWriteCount - 1),
            effects = listOf(reloadPreferences()),
        )
    }

    /**
     * 讀取快取的幣別清單；只讀本機，每次出現都讀，啟動後才下載完成的清單也會列出來
     *
     * @return 讀取的副作用
     */
    private fun readCurrencyCodes(): Effect<SettingsIntent> =
        loadCurrencyCodes(SettingsEffectKey.LOAD_CURRENCY_CODES, currencyCatalog, ::CurrencyCodesLoaded)

    /**
     * 取得 AI 模型選單，失敗時記錄原因並沿用上次收到的
     *
     * @param state 目前的狀態
     * @param load 取得的方式
     * @return 取得的副作用
     */
    private fun loadModelMenu(
        state: SettingsState,
        load: suspend () -> AiModelMenuLookup,
    ): Effect<SettingsIntent> =
        Effect.Run<SettingsIntent>(
            key = SettingsEffectKey.LOAD_AI_MODEL_MENU,
            cancelInFlight = true,
            failureIntent = AiModelMenuLoaded(state.aiModelMenu),
        ) {
            val lookup = load()
            lookup.failure?.let { reportLoadFailure("${it::class.simpleName}") }
            emit(AiModelMenuLoaded(lookup.menu))
        }

    /**
     * 保存選擇的模型；選擇預設模型時保存成跟隨預設
     *
     * @param state 目前的狀態
     * @param model 選擇或輸入的模型
     * @return 新的狀態與寫入的副作用
     */
    private fun selectModel(
        state: SettingsState,
        model: String,
    ): Next<SettingsState, SettingsIntent, SettingsOutput> {
        val chosenModel = selection.choice(state.preferences.aiSummaryProviderId, model, state.aiModelMenu)
        return save(state) { it.copy(aiSummaryModel = chosenModel) }
    }

    /**
     * 讀取 AI 摘要目前使用誰的金鑰；每次出現都讀，其他裝置同步過來的修改也會反映
     *
     * @param state 目前的狀態
     * @return 讀取的副作用
     */
    private fun readAiKeySource(state: SettingsState): Effect<SettingsIntent> {
        val account = state.provider.credentialAccount
        return Effect.Run<SettingsIntent>(
            key = SettingsEffectKey.LOAD_AI_KEY_SOURCE,
            cancelInFlight = true,
            failureIntent = null,
        ) {
            val key = userCredentials.readOrNull(account)
            emit(AiKeySourceLoaded(if (key == null) AiKeySource.PROVIDED else AiKeySource.OWN))
        }
    }

    /**
     * 開始或取消清除前的確認
     *
     * 確認之後平台關閉對話框時也會送出取消，這時寫入已經開始，不影響它
     *
     * @param state 目前的狀態
     * @param isConfirming 是否顯示確認
     * @return 更新後的狀態；輸入畫面沒有開啟，或寫入進行中時不開始確認
     */
    private fun confirmAiKeyClear(
        state: SettingsState,
        isConfirming: Boolean,
    ): Next<SettingsState, SettingsIntent, SettingsOutput> {
        val editor = state.aiKeyEditor ?: return Next(state)
        if (state.isWritingAiKey) {
            return Next(state)
        }
        return Next(state.copy(aiKeyEditor = editor.copy(isConfirmingClear = isConfirming)))
    }

    /**
     * 儲存輸入的金鑰
     *
     * @param state 目前的狀態
     * @param key 輸入的內容
     * @return 進行中的狀態與寫入的副作用；去除前後空白後沒有內容時狀態不變
     */
    private fun saveAiKey(
        state: SettingsState,
        key: SecretText,
    ): Next<SettingsState, SettingsIntent, SettingsOutput> {
        val trimmed = key.reveal().trimmedWhitespace()
        if (trimmed.isEmpty()) {
            return Next(state)
        }
        return writeAiKey(state, AiKeyOperation.SAVE) { userCredentials.saveOrFailure(it, SecretText(trimmed)) }
    }

    /**
     * 開始寫入自填的金鑰；畫面關閉後仍會完成
     *
     * @param state 目前的狀態
     * @param operation 要執行的動作
     * @param write 以帳號名稱執行寫入
     * @return 進行中的狀態與寫入的副作用；輸入畫面沒有開啟，或已經有寫入進行中時狀態不變
     */
    private fun writeAiKey(
        state: SettingsState,
        operation: AiKeyOperation,
        write: suspend (account: String) -> CredentialWriteResult,
    ): Next<SettingsState, SettingsIntent, SettingsOutput> {
        if (state.aiKeyEditor == null || state.isWritingAiKey) {
            return Next(state)
        }
        val account = state.provider.credentialAccount
        val effect = Effect.Commit<SettingsIntent>(
            key = SettingsEffectKey.WRITE_AI_KEY,
            failureIntent = AiKeyWriteFinished(
                operation,
                CredentialWriteResult.Failed(CredentialStorageFailure.FAILED),
            ),
        ) {
            val result = write(account)
            val intent = AiKeyWriteFinished(operation, result)
            when (result) {
                CredentialWriteResult.Succeeded -> CommitResult.Completed(intent)
                is CredentialWriteResult.Failed -> CommitResult.Failed(intent, result.reason.name)
            }
        }
        return Next(
            state.copy(aiKeyEditor = AiKeyEditor(operation = operation)),
            effects = listOf(effect),
        )
    }

    /**
     * 套用寫入的結果
     *
     * @param state 目前的狀態
     * @param finished 結束的動作與結果
     * @return 成功時關閉輸入畫面並更新來源，失敗時保持開啟並說明
     */
    private fun finishAiKeyWrite(
        state: SettingsState,
        finished: AiKeyWriteFinished,
    ): Next<SettingsState, SettingsIntent, SettingsOutput> = when (val result = finished.result) {
        CredentialWriteResult.Succeeded -> {
            val source = when (finished.operation) {
                AiKeyOperation.SAVE -> AiKeySource.OWN
                AiKeyOperation.CLEAR -> AiKeySource.PROVIDED
            }
            // 寫入之前開始的讀取可能帶著舊的來源，重新讀取時會取消它
            Next(state.copy(aiKeySource = source, aiKeyEditor = null), effects = listOf(readAiKeySource(state)))
        }
        is CredentialWriteResult.Failed -> Next(
            state.copy(
                aiKeyEditor = AiKeyEditor(failure = AiKeyFailure(finished.operation, result.reason)),
            ),
        )
    }

    /**
     * 套用一個修改：畫面立刻更新，寫入時把同一個修改套用在保存的設定上
     *
     * @param state 目前的狀態
     * @param change 使用者的修改，只改它要改的欄位
     * @return 新的狀態與寫入的副作用
     */
    private fun save(
        state: SettingsState,
        change: (Preferences) -> Preferences,
    ): Next<SettingsState, SettingsIntent, SettingsOutput> = Next(
        state.copy(preferences = change(state.preferences), pendingWriteCount = state.pendingWriteCount + 1),
        effects = listOf(writePreferences(change)),
    )

    /**
     * 換成保存的設定
     *
     * @param state 目前的狀態
     * @param saved 保存的設定
     * @return 沒有寫入中的修改時換成 [saved]，否則狀態不變
     */
    private fun showSaved(
        state: SettingsState,
        saved: Preferences,
    ): Next<SettingsState, SettingsIntent, SettingsOutput> =
        // 還有寫入沒完成時，保存的內容還不包含全部的修改
        if (state.pendingWriteCount > 0) Next(state) else Next(state.copy(preferences = saved))

    /**
     * 修改月目標
     *
     * @param state 目前的狀態
     * @param amountTwd 輸入的十進位字串
     * @return 保存正規化後的目標；讀不懂時狀態不變
     */
    private fun changeMonthlyGoal(
        state: SettingsState,
        amountTwd: String,
    ): Next<SettingsState, SettingsIntent, SettingsOutput> {
        val amount = CanonicalDecimal.parse(amountTwd) ?: return Next(state)
        val goal = CanonicalDecimal.format(amount)
        return save(state) { it.copy(monthlyProfitGoalTwd = goal) }
    }

    /**
     * 切換 App 鎖定：關閉時立刻保存，啟用時先要求驗證
     *
     * @param state 目前的狀態
     * @param isEnabled 使用者要設定的值
     * @return 關閉後的狀態，或狀態不變並開始驗證
     */
    private fun toggleAppLock(
        state: SettingsState,
        isEnabled: Boolean,
    ): Next<SettingsState, SettingsIntent, SettingsOutput> =
        if (isEnabled) {
            Next(state, effects = listOf(authenticate()))
        } else {
            save(state) { it.copy(isBiometricUnlockEnabled = false) }
        }

    /**
     * 依驗證結果啟用 App 鎖定
     *
     * @param state 目前的狀態
     * @param result 驗證結果
     * @return 成功時啟用並保存；其他結果維持關閉並顯示說明
     */
    private fun finishAuthentication(
        state: SettingsState,
        result: AuthenticationResult,
    ): Next<SettingsState, SettingsIntent, SettingsOutput> = when (result) {
        AuthenticationResult.SUCCESS -> save(state) { it.copy(isBiometricUnlockEnabled = true) }
        AuthenticationResult.FAILURE, AuthenticationResult.CANCELLED ->
            Next(state.copy(alert = SettingsAlert.AUTHENTICATION_FAILED))
        AuthenticationResult.UNAVAILABLE -> Next(state.copy(alert = SettingsAlert.DEVICE_UNSUPPORTED))
    }

    /**
     * 開啟資料遷移狀態頁
     *
     * @param state 目前的狀態
     * @return 前往狀態頁的輸出；沒有這個入口時不送出
     */
    private fun openMigrationStatus(state: SettingsState): Next<SettingsState, SettingsIntent, SettingsOutput> =
        if (state.showsMigrationStatusEntry) {
            Next(state, outputs = listOf(SettingsOutput.Navigate(Destination.MigrationStatus)))
        } else {
            Next(state)
        }

    /**
     * 訂閱保存的設定
     *
     * @param known 狀態裡目前的設定，和它相同的第一個值不回報
     * @return 訂閱的副作用
     */
    private fun observePreferences(known: Preferences): Effect<SettingsIntent> = Effect.Run<SettingsIntent>(
        key = SettingsEffectKey.OBSERVE_PREFERENCES,
        cancelInFlight = false,
        failureIntent = null,
    ) {
        preferencesRepository.preferences
            .dropWhile { it == known }
            .collect { emit(SavedPreferencesReceived(it)) }
    }

    /**
     * 讀回目前保存的設定，換掉沒有寫成功的修改
     *
     * @return 讀取的副作用
     */
    private fun reloadPreferences(): Effect<SettingsIntent> = Effect.Run<SettingsIntent>(
        key = SettingsEffectKey.RELOAD_PREFERENCES,
        cancelInFlight = true,
        failureIntent = null,
    ) {
        emit(SavedPreferencesReloaded(preferencesRepository.current()))
    }

    /**
     * 要求啟用 App 鎖定前的本機驗證
     *
     * @return 驗證的副作用
     */
    private fun authenticate(): Effect<SettingsIntent> = Effect.Run<SettingsIntent>(
        key = SettingsEffectKey.AUTHENTICATE,
        cancelInFlight = true,
        failureIntent = AuthenticationFinished(AuthenticationResult.FAILURE),
    ) {
        val result = authenticator.authenticateOrFailure(BiometricAuthenticationPurpose.ENABLE_APP_LOCK)
        emit(AuthenticationFinished(result))
    }

    /**
     * 把一個修改寫進保存的設定；依修改的順序執行，設定頁關閉後仍會完成
     *
     * @param change 要套用的修改
     * @return 寫入的副作用
     */
    private fun writePreferences(change: (Preferences) -> Preferences): Effect<SettingsIntent> =
        Effect.Commit<SettingsIntent>(
            key = SettingsEffectKey.WRITE_PREFERENCES,
            failureIntent = PreferencesWriteFailed,
        ) {
            CommitResult.Completed(PreferencesWriteFinished(preferencesRepository.update(change)))
        }
}
