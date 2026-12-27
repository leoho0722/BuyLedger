package com.leoho.buyledger.platform.preferences

import com.leoho.buyledger.shared.capabilities.PreferredLanguage
import kotlinx.coroutines.flow.MutableSharedFlow

/**
 * 只存在記憶體的 App 語言
 *
 * @property language 目前的語言
 */
internal class FakeAppLanguage(
    private var language: PreferredLanguage = PreferredLanguage.TRADITIONAL_CHINESE,
) : AppLanguageSetting {

    /** 從系統設定更改的通知 */
    private val externalChanges = MutableSharedFlow<Unit>()

    /**
     * 目前的語言
     *
     * @return 最近一次更改的語言
     */
    override fun current(): PreferredLanguage = language

    /**
     * 在 App 內更改語言
     *
     * @param language 新的語言
     */
    override fun change(language: PreferredLanguage) {
        this.language = language
    }

    /**
     * 回報 [changeInSystemSettings] 的更改
     *
     * @param onChange 語言已經改變
     */
    override suspend fun observeExternalChanges(onChange: () -> Unit) {
        externalChanges.collect { onChange() }
    }

    /**
     * 當作使用者在系統設定更改語言
     *
     * @param language 新的語言
     */
    suspend fun changeInSystemSettings(language: PreferredLanguage) {
        this.language = language
        externalChanges.emit(Unit)
    }
}
