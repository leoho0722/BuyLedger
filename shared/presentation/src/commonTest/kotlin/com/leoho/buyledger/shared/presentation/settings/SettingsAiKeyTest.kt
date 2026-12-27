@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.settings

import com.leoho.buyledger.shared.capabilities.AiCredentialIssueResult
import com.leoho.buyledger.shared.capabilities.AiModelMenuRepository
import com.leoho.buyledger.shared.capabilities.AiModelMenuResult
import com.leoho.buyledger.shared.capabilities.AiModelSelection
import com.leoho.buyledger.shared.capabilities.BackendAiService
import com.leoho.buyledger.shared.capabilities.CredentialStorageFailure
import com.leoho.buyledger.shared.capabilities.CredentialWriteResult
import com.leoho.buyledger.shared.capabilities.LegacyDataState
import com.leoho.buyledger.shared.capabilities.PreferencesRepository
import com.leoho.buyledger.shared.capabilities.SecretText
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreTester
import com.leoho.buyledger.shared.presentation.currency.FakeCurrencyCatalogProvider
import com.leoho.buyledger.shared.presentation.makeTestRuntime
import com.leoho.buyledger.shared.presentation.testStore
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.time.Clock
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.test.TestResult
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest

/** 測試設定頁的自填金鑰：來源、儲存、清除、失敗與寫入途中關閉 */
class SettingsAiKeyTest {

    /** 保存自填金鑰的安全儲存，一開始沒有金鑰 */
    private val userCredentials = FakeSecureCredentialStorage()

    /** 快取的幣別清單，讀取不會結束，不影響自填金鑰 */
    private val catalog = FakeCurrencyCatalogProvider()

    /** 依 UTF-16 的順序比較，讓結果不受平台的名稱排序影響 */
    private val collator = NameCollator { lhs, rhs -> lhs.compareTo(rhs) }

    /** 測試使用的假金鑰 */
    private val key = SecretText("test-own-key-7f3a")

    /** 預設供應商的帳號名稱 */
    private val account = "anthropic"

    /** 剛開啟、還沒有任何操作的輸入畫面 */
    private val openedEditor = AiKeyEditor()

    /** 畫面出現後一直在讀取的幣別清單與模型選單 */
    private val loading = setOf<EffectKey>(
        SettingsEffectKey.LOAD_CURRENCY_CODES,
        SettingsEffectKey.LOAD_AI_MODEL_MENU,
    )

    // spectra-scenario: api-key-handling / The saved value is never shown
    /** 驗證畫面出現時依有沒有存過金鑰顯示來源 */
    @Test
    fun send_畫面出現而且存過金鑰_來源是自己的() = testSettings(runningEffects = loading) {
        // Given
        userCredentials.credentials[account] = key

        // When
        send(SettingsIntent.ScreenAppeared)

        // Then
        receive(AiKeySourceLoaded(AiKeySource.OWN)) { copy(aiKeySource = AiKeySource.OWN) }
    }

    /** 驗證沒有存過金鑰時顯示由 BuyLedger 提供 */
    @Test
    fun send_畫面出現而且沒有存過金鑰_來源是BuyLedger提供() = testSettings(runningEffects = loading) {
        // When
        send(SettingsIntent.ScreenAppeared)

        // Then
        receive(AiKeySourceLoaded(AiKeySource.PROVIDED)) { copy(aiKeySource = AiKeySource.PROVIDED) }
    }

    /** 驗證讀取失敗時顯示實際會使用的 BuyLedger 提供 */
    @Test
    fun send_讀取金鑰失敗_來源是BuyLedger提供() = testSettings(runningEffects = loading) {
        // Given
        userCredentials.credentials[account] = key
        userCredentials.readFailure = CredentialStorageFailure.FAILED

        // When
        send(SettingsIntent.ScreenAppeared)

        // Then
        receive(AiKeySourceLoaded(AiKeySource.PROVIDED)) { copy(aiKeySource = AiKeySource.PROVIDED) }
    }

    /** 驗證儲存時去除前後的空白與零寬空格，成功後關閉輸入畫面並更新來源 */
    @Test
    fun send_儲存金鑰_去除空白後存入並關閉輸入畫面() = testSettings {
        // Given
        openEditor()

        // When
        send(SettingsIntent.AiKeySaveTapped(SecretText(" \u200B${key.reveal()}\n\u200B"))) {
            copy(aiKeyEditor = AiKeyEditor(operation = AiKeyOperation.SAVE))
        }

        // Then
        receive(AiKeyWriteFinished(AiKeyOperation.SAVE, CredentialWriteResult.Succeeded)) {
            copy(aiKeySource = AiKeySource.OWN, aiKeyEditor = null)
        }
        receive(AiKeySourceLoaded(AiKeySource.OWN))
        assertEquals(mapOf(account to key), userCredentials.credentials.toMap())
    }

    // spectra-scenario: api-key-handling / Blank input is not saved
    /** 驗證只有空白與零寬空格時不儲存，輸入畫面保持開啟 */
    @Test
    fun send_儲存空白的金鑰_不寫入() = testSettings {
        // Given
        openEditor()

        // When
        send(SettingsIntent.AiKeySaveTapped(SecretText(" \n\t\u200B")))

        // Then
        assertEquals(emptyMap(), userCredentials.credentials.toMap())
    }

    /** 驗證清除前先確認，取消後不寫入 */
    @Test
    fun send_清除後取消_不寫入() = testSettings {
        // Given
        userCredentials.credentials[account] = key
        openEditor()

        // When
        send(SettingsIntent.AiKeyClearTapped) { copy(aiKeyEditor = AiKeyEditor(isConfirmingClear = true)) }
        send(SettingsIntent.AiKeyClearCancelled) { copy(aiKeyEditor = openedEditor) }

        // Then
        assertEquals(mapOf(account to key), userCredentials.credentials.toMap())
    }

    /** 驗證確認之後才收到關閉對話框的取消時，清除照常完成 */
    @Test
    fun send_確認清除後收到取消_仍完成清除() = testSettings {
        // Given
        userCredentials.credentials[account] = key
        openEditor()
        send(SettingsIntent.AiKeyClearTapped) { copy(aiKeyEditor = AiKeyEditor(isConfirmingClear = true)) }

        // When
        send(SettingsIntent.AiKeyClearConfirmed) {
            copy(aiKeyEditor = AiKeyEditor(operation = AiKeyOperation.CLEAR))
        }
        send(SettingsIntent.AiKeyClearCancelled)

        // Then
        receive(AiKeyWriteFinished(AiKeyOperation.CLEAR, CredentialWriteResult.Succeeded)) {
            copy(aiKeySource = AiKeySource.PROVIDED, aiKeyEditor = null)
        }
        receive(AiKeySourceLoaded(AiKeySource.PROVIDED))
        assertEquals(emptyMap(), userCredentials.credentials.toMap())
    }

    /** 驗證清除後移除金鑰、關閉輸入畫面並改回 BuyLedger 提供 */
    @Test
    fun send_清除金鑰_移除並改回BuyLedger提供() = testSettings {
        // Given
        userCredentials.credentials[account] = key
        openEditor()

        // When
        send(SettingsIntent.AiKeyClearConfirmed) {
            copy(aiKeyEditor = AiKeyEditor(operation = AiKeyOperation.CLEAR))
        }

        // Then
        receive(AiKeyWriteFinished(AiKeyOperation.CLEAR, CredentialWriteResult.Succeeded)) {
            copy(aiKeySource = AiKeySource.PROVIDED, aiKeyEditor = null)
        }
        receive(AiKeySourceLoaded(AiKeySource.PROVIDED))
        assertEquals(emptyMap(), userCredentials.credentials.toMap())
    }

    // spectra-scenario: api-key-handling / A failed save keeps the entry
    /** 驗證儲存失敗時輸入畫面保持開啟並說明，來源與原本的金鑰不變；再試一次成功後關閉 */
    @Test
    fun send_儲存失敗後再試_保留輸入畫面直到成功() = testSettings(runningEffects = loading) {
        // Given
        val previous = SecretText("test-previous-key")
        userCredentials.credentials[account] = previous
        send(SettingsIntent.ScreenAppeared)
        receive(AiKeySourceLoaded(AiKeySource.OWN)) { copy(aiKeySource = AiKeySource.OWN) }
        openEditor()
        userCredentials.writeFailure = CredentialStorageFailure.UNAVAILABLE

        // When
        send(SettingsIntent.AiKeySaveTapped(key)) {
            copy(aiKeyEditor = AiKeyEditor(operation = AiKeyOperation.SAVE))
        }

        // Then
        val failure = AiKeyFailure(AiKeyOperation.SAVE, CredentialStorageFailure.UNAVAILABLE)
        receive(
            AiKeyWriteFinished(
                AiKeyOperation.SAVE,
                CredentialWriteResult.Failed(CredentialStorageFailure.UNAVAILABLE),
            ),
        ) { copy(aiKeyEditor = AiKeyEditor(failure = failure)) }
        assertEquals(previous, userCredentials.credentials[account])

        // When：再試一次
        userCredentials.writeFailure = null
        send(SettingsIntent.AiKeySaveTapped(key)) {
            copy(aiKeyEditor = AiKeyEditor(operation = AiKeyOperation.SAVE))
        }

        // Then
        receive(AiKeyWriteFinished(AiKeyOperation.SAVE, CredentialWriteResult.Succeeded)) {
            copy(aiKeyEditor = null)
        }
        receive(AiKeySourceLoaded(AiKeySource.OWN))
        assertEquals(key, userCredentials.credentials[account])
    }

    /** 驗證清除失敗時說明是清除沒有完成，金鑰與來源不變 */
    @Test
    fun send_清除失敗_保留金鑰並說明() = testSettings {
        // Given
        userCredentials.credentials[account] = key
        userCredentials.writeFailure = CredentialStorageFailure.FAILED
        openEditor()

        // When
        send(SettingsIntent.AiKeyClearConfirmed) {
            copy(aiKeyEditor = AiKeyEditor(operation = AiKeyOperation.CLEAR))
        }

        // Then
        val failure = AiKeyFailure(AiKeyOperation.CLEAR, CredentialStorageFailure.FAILED)
        receive(
            AiKeyWriteFinished(AiKeyOperation.CLEAR, CredentialWriteResult.Failed(CredentialStorageFailure.FAILED)),
        ) { copy(aiKeyEditor = AiKeyEditor(failure = failure)) }
        assertEquals(key, userCredentials.credentials[account])
    }

    /** 驗證寫入途中不能關閉或重新開啟輸入畫面，也不會開始第二次寫入 */
    @Test
    fun send_寫入途中關閉或再次寫入_不改變也不重複寫入() = testSettings {
        // Given
        val gate = CompletableDeferred<Unit>()
        var writeCount = 0
        userCredentials.beforeWrite = {
            writeCount += 1
            gate.await()
        }
        openEditor()
        send(SettingsIntent.AiKeySaveTapped(key)) {
            copy(aiKeyEditor = AiKeyEditor(operation = AiKeyOperation.SAVE))
        }

        // When
        send(SettingsIntent.AiKeyEditorDismissed)
        send(SettingsIntent.AiKeyEditorOpened)
        send(SettingsIntent.AiKeyClearTapped)
        send(SettingsIntent.AiKeySaveTapped(SecretText("test-second-key")))
        send(SettingsIntent.AiKeyClearConfirmed)
        gate.complete(Unit)

        // Then
        receive(AiKeyWriteFinished(AiKeyOperation.SAVE, CredentialWriteResult.Succeeded)) {
            copy(aiKeySource = AiKeySource.OWN, aiKeyEditor = null)
        }
        receive(AiKeySourceLoaded(AiKeySource.OWN))
        assertEquals(1, writeCount)
        assertEquals(key, userCredentials.credentials[account])
    }

    /** 驗證儲存之前開始的讀取較慢時，它讀到的舊來源不會蓋掉新的 */
    @Test
    fun send_讀取途中儲存成功_來源不會變回舊的() = testSettings(runningEffects = loading) {
        // Given
        val gate = CompletableDeferred<Unit>()
        userCredentials.beforeReadResult = { gate.await() }
        send(SettingsIntent.ScreenAppeared)
        openEditor()

        // When
        send(SettingsIntent.AiKeySaveTapped(key)) {
            copy(aiKeyEditor = AiKeyEditor(operation = AiKeyOperation.SAVE))
        }
        receive(AiKeyWriteFinished(AiKeyOperation.SAVE, CredentialWriteResult.Succeeded)) {
            copy(aiKeySource = AiKeySource.OWN, aiKeyEditor = null)
        }
        gate.complete(Unit)

        // Then：只收到儲存之後重新讀取的來源
        receive(AiKeySourceLoaded(AiKeySource.OWN))
    }

    /** 驗證輸入畫面沒有開啟時不寫入；關閉輸入畫面時不寫入也不改變來源 */
    @Test
    fun send_關閉輸入畫面後儲存_不寫入() = testSettings {
        // Given
        openEditor()

        // When
        send(SettingsIntent.AiKeyEditorDismissed) { copy(aiKeyEditor = null) }
        send(SettingsIntent.AiKeySaveTapped(key))
        send(SettingsIntent.AiKeyClearConfirmed)

        // Then
        assertEquals(emptyMap(), userCredentials.credentials.toMap())
    }

    /** 驗證只有使用自己的金鑰時才能清除，還沒讀完與由 BuyLedger 提供時不行 */
    @Test
    fun canClearAiKey_每種來源_只有自己的可以清除() = runTest {
        // Given
        val current = openStore().state.value

        // When
        val results = listOf(null, AiKeySource.PROVIDED, AiKeySource.OWN)
            .map { current.copy(aiKeySource = it).canClearAiKey }

        // Then
        assertEquals(listOf(false, false, true), results)
    }

    // spectra-scenario: api-key-handling / The key stays out of shared state
    /** 驗證狀態、輸出與印出的意圖都沒有金鑰的內容 */
    @Test
    fun send_儲存金鑰_狀態輸出與印出的意圖沒有金鑰() = runTest {
        // 不用 `StoreTester`：要收集每一個狀態與輸出的文字
        // Given
        val store = openStore()
        val printed = mutableListOf<String>()
        val intents = listOf(
            SettingsIntent.AiKeyEditorOpened,
            SettingsIntent.AiKeySaveTapped(key),
            SettingsIntent.ScreenAppeared,
        )

        // When
        for (intent in intents) {
            printed += intent.toString()
            store.send(intent)
            printed += store.state.value.toString()
            testScheduler.runCurrent()
            printed += store.state.value.toString()
            printed += store.takeOutputs().map { it.toString() }
        }
        val state = store.state.value
        store.close()

        // Then
        assertEquals(AiKeySource.OWN, state.aiKeySource)
        assertNull(state.aiKeyEditor)
        assertEquals("AiKeySaveTapped(key=SecretText(***))", intents[1].toString())
        assertFalse(printed.any { key.reveal() in it }, "印出了金鑰")
    }

    /** 驗證儲存後立刻離開設定頁時，金鑰仍會存入 */
    @Test
    fun close_儲存後立刻離開_仍會寫入() = runTest {
        // 不用 `StoreTester`：它的 `finish` 會先等寫入結束才關閉
        // Given
        val store = openStore()
        store.send(SettingsIntent.AiKeyEditorOpened)

        // When
        store.send(SettingsIntent.AiKeySaveTapped(key))
        store.close()
        testScheduler.runCurrent()

        // Then
        assertEquals(mapOf(account to key), userCredentials.credentials.toMap())
    }

    /**
     * 以窮舉的方式測試設定頁的 reducer
     *
     * @param runningEffects 測試結束時預期還在執行的副作用
     * @param body 送出意圖並說明結果
     * @return 測試的結果
     */
    private fun testSettings(
        runningEffects: Set<EffectKey> = emptySet(),
        body: suspend StoreTester<SettingsState, SettingsIntent, SettingsOutput>.() -> Unit,
    ): TestResult = testStore(
        runningEffects = runningEffects,
        makeReducer = {
            SettingsReducer(
                preferencesRepository = PreferencesRepository(FakePreferenceStorage(), backgroundScope),
                authenticator = FakeBiometricAuthenticator(),
                currencyCatalog = catalog,
                nameCollator = collator,
                menus = makeMenus(),
                selection = AiModelSelection(allowsCustomModels = false),
                userCredentials = userCredentials,
                appVersion = "3.0.0 (430)",
                legacyData = LegacyDataState.ABSENT,
            )
        },
        body = body,
    )

    /**
     * 以正式的建立函式開啟設定頁的 Store
     *
     * @return 還沒執行任何副作用的 Store
     */
    private fun TestScope.openStore(): Store<SettingsState, SettingsIntent, SettingsOutput> = makeSettingsStore(
        runtime = makeTestRuntime(),
        preferencesRepository = PreferencesRepository(FakePreferenceStorage(), backgroundScope),
        authenticator = FakeBiometricAuthenticator(),
        currencyCatalog = catalog,
        nameCollator = collator,
        menus = makeMenus(),
        selection = AiModelSelection(allowsCustomModels = false),
        userCredentials = userCredentials,
        appVersion = "3.0.0 (430)",
        legacyData = LegacyDataState.ABSENT,
    )

    /**
     * 建立後端一直沒有回應的模型選單，不影響自填金鑰
     *
     * @return 還沒收到選單的 [AiModelMenuRepository]
     */
    private fun TestScope.makeMenus(): AiModelMenuRepository =
        AiModelMenuRepository(SilentBackend, FakePreferenceStorage(), backgroundScope, Clock.System)

    /** 開啟輸入畫面 */
    private fun StoreTester<SettingsState, SettingsIntent, SettingsOutput>.openEditor() {
        send(SettingsIntent.AiKeyEditorOpened) { copy(aiKeyEditor = openedEditor) }
    }

    /** 一直沒有回應的後端 */
    private object SilentBackend : BackendAiService {

        /**
         * 等到被取消
         *
         * @return 不會返回
         */
        override suspend fun fetchModelMenu(): AiModelMenuResult = awaitCancellation()

        /**
         * 設定頁不使用憑證
         *
         * @param providerId 供應商代碼
         * @return 不會返回
         * @throws IllegalStateException 被呼叫時
         */
        override suspend fun issueCredential(providerId: String): AiCredentialIssueResult = error("設定頁不取得憑證")
    }
}
