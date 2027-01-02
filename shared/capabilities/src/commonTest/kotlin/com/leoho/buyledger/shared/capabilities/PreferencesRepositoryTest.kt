@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.capabilities

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.withContext
import kotlin.test.Test
import kotlin.test.assertEquals

/** 測試 [PreferencesRepository] 的讀取、寫入與外部變更 */
class PreferencesRepositoryTest {

    // spectra-scenario: app-settings / A dashboard refresh does not re-read settings
    // spectra-scenario: app-settings / A dashboard refresh does not re-read settings / reading the held preferences twice
    /** 驗證建立時讀取一次，之後讀取目前值不再讀儲存 */
    @Test
    fun current_建立之後_只在建立時讀一次() = runTest {
        // Given
        val storage = InMemoryPreferenceStorage(mapOf(PreferencesCodec.DEFAULT_CURRENCY_KEY to "JPY"))

        // When
        val repository = PreferencesRepository(storage, backgroundScope)
        runCurrent()
        val currencies = listOf(repository.current(), repository.current()).map { it.defaultCurrencyCode }

        // Then
        assertEquals(listOf("JPY", "JPY"), currencies)
        assertEquals(1, storage.readKeys.count { it == PreferencesCodec.DEFAULT_CURRENCY_KEY })
    }

    /** 驗證寫入返回時目前值與儲存都已經更新 */
    @Test
    fun update_新的偏好_同步更新並寫入() = runTest {
        // Given
        val storage = InMemoryPreferenceStorage()
        val repository = PreferencesRepository(storage, backgroundScope)
        val updated = Preferences.defaults.copy(monthlyProfitGoalTwd = "12345.67")

        // When
        repository.update { updated }

        // Then
        assertEquals(updated, repository.current())
        assertEquals<Any?>(12345.67, storage.values[PreferencesCodec.MONTHLY_PROFIT_GOAL_KEY])
    }

    /** 驗證接連修改不同欄位時，後一次以前一次保存的內容為底，兩項都保留 */
    @Test
    fun update_連續修改不同欄位_兩項都保留() = runTest {
        // Given
        val storage = InMemoryPreferenceStorage()
        val repository = PreferencesRepository(storage, backgroundScope)

        // When
        repository.update { it.copy(language = PreferredLanguage.ENGLISH) }
        repository.update { it.copy(defaultCurrencyCode = "JPY") }

        // Then
        val expected = Preferences.defaults.copy(language = PreferredLanguage.ENGLISH, defaultCurrencyCode = "JPY")
        assertEquals(expected, repository.current())
        assertEquals(expected, PreferencesCodec(storage).read())
    }

    /** 驗證儲存被別處改過、通知還沒到時，修改仍以新的值為底 */
    @Test
    fun update_另一個來源改過之後_以新的值為底() = runTest {
        // Given
        val storage = InMemoryPreferenceStorage()
        val repository = PreferencesRepository(storage, backgroundScope)
        storage.values[PreferencesCodec.LANGUAGE_KEY] = PreferredLanguage.ENGLISH.storedValue

        // When
        val saved = repository.update { it.copy(defaultCurrencyCode = "JPY") }

        // Then
        val expected = Preferences.defaults.copy(language = PreferredLanguage.ENGLISH, defaultCurrencyCode = "JPY")
        assertEquals(expected, saved)
        assertEquals(expected, PreferencesCodec(storage).read())
    }

    /** 驗證修改結果和保存的值相同時不寫入，目前值仍換成保存的內容 */
    @Test
    fun update_值沒有改變_不寫入() = runTest {
        // Given
        val storage = InMemoryPreferenceStorage()
        val repository = PreferencesRepository(storage, backgroundScope)
        storage.values[PreferencesCodec.DEFAULT_CURRENCY_KEY] = "JPY"

        // When
        val saved = repository.update { it.copy(defaultCurrencyCode = "JPY") }

        // Then
        val expected = Preferences.defaults.copy(defaultCurrencyCode = "JPY")
        assertEquals(expected, saved)
        assertEquals(expected, repository.current())
        assertEquals<Set<String>>(setOf(PreferencesCodec.DEFAULT_CURRENCY_KEY), storage.values.keys)
    }

    /** 驗證多個執行緒同時修改時，每一次都以前一次的結果為底 */
    @Test
    fun update_多個執行緒同時修改_每次修改都保留() = runTest {
        // Given
        val storage = InMemoryPreferenceStorage()
        val repository = PreferencesRepository(storage, backgroundScope)
        val count = 200

        // When
        withContext(Dispatchers.Default) {
            repeat(count) {
                launch {
                    repository.update { preferences ->
                        val goal = preferences.monthlyProfitGoalTwd.toInt() + 1
                        preferences.copy(monthlyProfitGoalTwd = goal.toString())
                    }
                }
            }
        }

        // Then
        val initialGoal = Preferences.defaults.monthlyProfitGoalTwd.toInt()
        assertEquals("${initialGoal + count}", repository.current().monthlyProfitGoalTwd)
    }

    // spectra-scenario: shared-presentation-store / Changing the monthly goal on the settings screen
    /** 驗證其他程式碼改了儲存並發出通知後，收集者收到新的值 */
    @Test
    fun preferences_外部改變月目標_送出新的值() = runTest {
        // Given
        val storage = InMemoryPreferenceStorage()
        val repository = PreferencesRepository(storage, backgroundScope)
        val emitted = mutableListOf<Preferences>()
        backgroundScope.launch { repository.preferences.toList(emitted) }
        runCurrent()

        // When
        storage.values[PreferencesCodec.MONTHLY_PROFIT_GOAL_KEY] = 50_000.0
        storage.externalSignals.trySend(Unit)
        runCurrent()

        // Then
        val updated = Preferences.defaults.copy(monthlyProfitGoalTwd = "50000")
        assertEquals(listOf(Preferences.defaults, updated), emitted)
        assertEquals(updated, repository.current())
    }

    /** 驗證通知之後重新讀到相同的值時不送出 */
    @Test
    fun preferences_外部變更後值相同_不送出() = runTest {
        // Given
        val storage = InMemoryPreferenceStorage()
        val repository = PreferencesRepository(storage, backgroundScope)
        val emitted = mutableListOf<Preferences>()
        backgroundScope.launch { repository.preferences.toList(emitted) }
        runCurrent()
        storage.readKeys.clear()

        // When
        storage.externalSignals.trySend(Unit)
        runCurrent()

        // Then
        assertEquals(1, storage.readKeys.count { it == PreferencesCodec.DEFAULT_CURRENCY_KEY })
        assertEquals(listOf(Preferences.defaults), emitted)
    }

    /** 驗證重新讀取到一半時被寫入的偏好不會被舊內容蓋掉 */
    @Test
    fun current_重讀途中寫入_保留寫入的值() = runTest {
        // Given
        val storage = InMemoryPreferenceStorage()
        val repository = PreferencesRepository(storage, backgroundScope)
        runCurrent()
        val updated = Preferences.defaults.copy(
            language = PreferredLanguage.ENGLISH,
            defaultCurrencyCode = "JPY",
        )
        storage.onNextBooleanRead = { repository.update { updated } }

        // When
        storage.externalSignals.trySend(Unit)
        runCurrent()

        // Then
        assertEquals(updated, repository.current())
    }

    /** 驗證平台結束觀察後仍可讀寫 */
    @Test
    fun update_平台結束觀察之後_照常更新() = runTest {
        // Given
        val storage = InMemoryPreferenceStorage()
        val repository = PreferencesRepository(storage, backgroundScope)
        storage.externalSignals.close(IllegalStateException("error"))
        runCurrent()
        val updated = Preferences.defaults.copy(defaultCurrencyCode = "USD")

        // When
        repository.update { updated }

        // Then
        assertEquals(updated, repository.current())
    }
}
