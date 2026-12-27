package com.leoho.buyledger.platform.preferences

import android.app.LocaleManager
import android.content.ComponentCallbacks
import android.content.Context
import android.content.res.Configuration
import android.os.Build
import android.os.LocaleList
import androidx.appcompat.app.AppCompatDelegate
import androidx.core.content.ContextCompat
import androidx.core.os.LocaleListCompat
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.PreferredLanguage
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.launch

/**
 * 系統的個別 App 語言；Android 12 沒有這項設定，由 AppCompat 保存
 *
 * @property context application context
 * @property scope 更改系統設定的工作，在主執行緒執行
 */
class DeviceAppLanguage(private val context: Context, private val scope: CoroutineScope) : AppLanguageSetting {

    /** 更改 [language] 與 [unappliedChangeCount] 時持有 */
    private val lock = Any()

    /** 目前的 App 語言 */
    @Volatile
    private var language = readAppliedLanguage()

    /** 在 App 內更改、系統還沒套用的次數；這段期間系統給出的仍是舊的語言 */
    private var unappliedChangeCount = 0

    /**
     * 目前的 App 語言
     *
     * @return 畫面實際使用的語言，或剛更改的語言
     */
    override fun current(): PreferredLanguage = language

    /**
     * 更改 App 語言，系統之後會以新的語言重建畫面
     *
     * @param language 新的語言
     */
    override fun change(language: PreferredLanguage) {
        synchronized(lock) {
            if (language == this.language) return
            this.language = language
            unappliedChangeCount += 1
        }
        scope.launch {
            apply(language)
            // Android 12 的 AppCompat 之後才存檔，讀回來的可能是舊的，所以不再讀；這時也沒有其他地方能更改 App 語言
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                synchronized(lock) { unappliedChangeCount -= 1 }
            }
        }
    }

    /**
     * 系統通知設定改變時重新讀取語言，有改變時回報
     *
     * @param onChange 語言已經改變
     */
    override suspend fun observeExternalChanges(onChange: () -> Unit) {
        val callbacks = object : ComponentCallbacks {

            /**
             * 語言、旋轉或深色模式等設定改變
             *
             * @param newConfig 不使用，語言由字串資源判斷
             */
            override fun onConfigurationChanged(newConfig: Configuration) {
                if (refresh()) onChange()
            }

            /** 沒有可以釋放的記憶體 */
            @Deprecated("系統的介面仍要求實作")
            override fun onLowMemory() = Unit
        }
        context.registerComponentCallbacks(callbacks)
        try {
            // 建立之後、登記之前可能已經改變
            if (refresh()) onChange()
            awaitCancellation()
        } finally {
            context.unregisterComponentCallbacks(callbacks)
        }
    }

    /**
     * 改用系統目前套用的語言
     *
     * @return 和原本不同時為 `true`
     */
    private fun refresh(): Boolean = synchronized(lock) {
        if (unappliedChangeCount > 0) return false
        val appliedLanguage = readAppliedLanguage()
        val isChanged = appliedLanguage != language
        language = appliedLanguage
        isChanged
    }

    /**
     * 讀取系統選用的字串資源是哪一種語言；不比對語言代碼，裝置的語言清單有很多種寫法
     *
     * @return 畫面實際使用的語言
     */
    private fun readAppliedLanguage(): PreferredLanguage {
        val tag = ContextCompat.getString(context, R.string.app_language_tag)
        return PreferredLanguage.entries.first { it.languageTag == tag }
    }

    /**
     * 更改系統保存的 App 語言，在主執行緒呼叫
     *
     * @param language 新的語言
     */
    private fun apply(language: PreferredLanguage) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            // AppCompat 要有開著的 Activity 才會轉交給系統，所以直接更改
            context.getSystemService(LocaleManager::class.java).applicationLocales =
                LocaleList.forLanguageTags(language.languageTag)
        } else {
            AppCompatDelegate.setApplicationLocales(LocaleListCompat.forLanguageTags(language.languageTag))
        }
    }
}

/** 語言代碼，和兩份 `app_language.xml` 的內容相同 */
private val PreferredLanguage.languageTag: String
    get() = when (this) {
        PreferredLanguage.TRADITIONAL_CHINESE -> "zh-TW"
        PreferredLanguage.ENGLISH -> "en"
    }
