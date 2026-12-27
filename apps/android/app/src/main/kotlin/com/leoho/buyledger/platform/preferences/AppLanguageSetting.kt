package com.leoho.buyledger.platform.preferences

import com.leoho.buyledger.shared.capabilities.PreferredLanguage

/** 系統保存的 App 語言，可以從任何執行緒讀寫 */
interface AppLanguageSetting {

    /**
     * 目前的 App 語言
     *
     * @return 畫面實際使用的語言，包含還沒選過、跟著系統語言的時候
     */
    fun current(): PreferredLanguage

    /**
     * 更改 App 語言，立刻就讀得到；和目前相同時不更改系統的設定
     *
     * @param language 新的語言
     */
    fun change(language: PreferredLanguage)

    /**
     * 回報從系統設定更改的語言，直到被取消
     *
     * @param onChange 語言已經改變；讀取 [current] 取得新的語言
     */
    suspend fun observeExternalChanges(onChange: () -> Unit)
}
