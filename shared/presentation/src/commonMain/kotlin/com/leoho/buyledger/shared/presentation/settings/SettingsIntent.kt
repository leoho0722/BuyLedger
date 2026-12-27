package com.leoho.buyledger.shared.presentation.settings

import com.leoho.buyledger.shared.capabilities.AiModelMenu
import com.leoho.buyledger.shared.capabilities.AuthenticationResult
import com.leoho.buyledger.shared.capabilities.CredentialWriteResult
import com.leoho.buyledger.shared.capabilities.Preferences
import com.leoho.buyledger.shared.capabilities.PreferredLanguage
import com.leoho.buyledger.shared.capabilities.SecretText

/** 設定頁處理的意圖；副作用回報用的意圖是 `internal`，Swift 看不到也送不出 */
public sealed interface SettingsIntent {

    /** 畫面出現，每次出現都送；重新讀取快取的幣別清單與 AI 摘要金鑰的來源，AI 模型選單過期或從未收到時向後端取得 */
    public data object ScreenAppeared : SettingsIntent

    /**
     * 使用者選擇介面語言
     *
     * @property language 選擇的語言
     */
    public data class LanguageSelected(val language: PreferredLanguage) : SettingsIntent

    /**
     * 使用者切換 AI 摘要
     *
     * @property isEnabled 是否啟用
     */
    public data class AiSummaryToggled(val isEnabled: Boolean) : SettingsIntent

    /**
     * 使用者選擇或自行輸入 AI 摘要的模型
     *
     * @property model 模型名稱
     */
    public data class AiSummaryModelSelected(val model: String) : SettingsIntent

    /** 使用者要求重新取得 AI 模型選單 */
    public data object AiModelMenuRetryTapped : SettingsIntent

    /** 使用者開啟自填 AI 摘要金鑰的輸入畫面 */
    public data object AiKeyEditorOpened : SettingsIntent

    /** 使用者關閉輸入畫面；寫入進行中時不處理 */
    public data object AiKeyEditorDismissed : SettingsIntent

    /**
     * 使用者儲存自己的金鑰；唯一帶著金鑰的意圖，處理後不保留
     *
     * @property key 輸入的內容，印出時遮蔽；儲存前去除前後的空白，只有空白時不處理
     */
    public data class AiKeySaveTapped(val key: SecretText) : SettingsIntent

    /** 使用者要清除自己的金鑰，先顯示確認 */
    public data object AiKeyClearTapped : SettingsIntent

    /** 使用者取消清除，或平台關閉確認對話框 */
    public data object AiKeyClearCancelled : SettingsIntent

    /** 使用者確認清除自己的金鑰 */
    public data object AiKeyClearConfirmed : SettingsIntent

    /**
     * 使用者選擇新訂單的預設幣別
     *
     * @property code 幣別代碼
     */
    public data class DefaultCurrencySelected(val code: String) : SettingsIntent

    /**
     * 使用者修改每月淨獲利目標，每次按鍵送一次
     *
     * @property amountTwd 十進位字串，單位是新台幣；讀不懂時忽略，不當成 0
     */
    public data class MonthlyGoalChanged(val amountTwd: String) : SettingsIntent

    /**
     * 使用者切換 App 鎖定；啟用前要先通過本機驗證
     *
     * @property isEnabled 是否啟用
     */
    public data class AppLockToggled(val isEnabled: Boolean) : SettingsIntent

    /**
     * 使用者切換是否收集使用情形、當機與執行速度的紀錄
     *
     * @property isAllowed 是否同意
     */
    public data class TelemetryToggled(val isAllowed: Boolean) : SettingsIntent

    /** 使用者關閉說明 */
    public data object AlertDismissed : SettingsIntent

    /** 使用者點選資料遷移狀態頁的入口 */
    public data object MigrationStatusTapped : SettingsIntent
}

/** 開始訂閱保存的設定並讀取幣別清單，Store 建立後立刻送出一次 */
internal data object Started : SettingsIntent

/**
 * 幣別清單讀取完成
 *
 * @property codes 快取的幣別代碼；沒有快取或讀取失敗時是空清單
 */
internal data class CurrencyCodesLoaded(val codes: List<String>) : SettingsIntent

/**
 * 取得 AI 模型選單的工作結束
 *
 * @property menu 可以使用的選單，更新失敗時是上次收到的；從未收到時為 `null`
 */
internal data class AiModelMenuLoaded(val menu: AiModelMenu?) : SettingsIntent

/**
 * 讀完 AI 摘要目前使用誰的金鑰
 *
 * @property source 金鑰的來源；讀取失敗時視為沒有自填
 */
internal data class AiKeySourceLoaded(val source: AiKeySource) : SettingsIntent

/**
 * 自填金鑰的寫入結束
 *
 * @property operation 結束的動作
 * @property result 寫入的結果
 */
internal data class AiKeyWriteFinished(
    val operation: AiKeyOperation,
    val result: CredentialWriteResult,
) : SettingsIntent

/**
 * 啟用 App 鎖定前的本機驗證結束
 *
 * @property result 驗證結果
 */
internal data class AuthenticationFinished(val result: AuthenticationResult) : SettingsIntent

/**
 * 訂閱收到目前保存的設定，可能來自別處的修改或自己寫入的結果
 *
 * @property preferences 目前保存的整份設定
 */
internal data class SavedPreferencesReceived(val preferences: Preferences) : SettingsIntent

/**
 * 一次寫入完成
 *
 * @property saved 寫入後保存的整份設定
 */
internal data class PreferencesWriteFinished(val saved: Preferences) : SettingsIntent

/**
 * 寫入失敗後讀回的保存設定
 *
 * @property saved 目前保存的整份設定
 */
internal data class SavedPreferencesReloaded(val saved: Preferences) : SettingsIntent

/** 一次寫入丟出未預期的例外，錯誤由 Store 回報 */
internal data object PreferencesWriteFailed : SettingsIntent
