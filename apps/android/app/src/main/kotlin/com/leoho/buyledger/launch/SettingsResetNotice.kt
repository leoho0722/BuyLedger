package com.leoho.buyledger.launch

import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File

/**
 * 偏好設定檔毀損而恢復成預設值之後，要不要向使用者說明
 *
 * 讀完偏好設定之後才能建立，這時已經知道有沒有重設過
 *
 * @property record 重設過的紀錄，檔案存在代表還沒說明
 * @property scope 刪除紀錄的工作，和行程同壽命；旋轉時不會中斷
 * @property ioDispatcher 刪除檔案的派送器
 */
class SettingsResetNotice(
    private val record: File,
    private val scope: CoroutineScope,
    private val ioDispatcher: CoroutineDispatcher,
) {

    /** 目前要不要說明 */
    private val currentIsNeeded = MutableStateFlow(record.exists())

    /** 要不要說明，使用者看過之後是 `false` */
    val isNeeded: StateFlow<Boolean> = currentIsNeeded.asStateFlow()

    /** 記下使用者已經看過；紀錄刪不掉時仍讓使用者繼續，下次啟動再說明一次 */
    fun acknowledge() {
        scope.launch {
            withContext(ioDispatcher) { record.delete() }
            currentIsNeeded.value = false
        }
    }
}
