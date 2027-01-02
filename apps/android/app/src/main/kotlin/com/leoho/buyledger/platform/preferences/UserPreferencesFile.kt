package com.leoho.buyledger.platform.preferences

import androidx.datastore.core.DataStore
import androidx.datastore.core.handlers.ReplaceFileCorruptionHandler
import androidx.datastore.preferences.core.PreferenceDataStoreFactory
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.emptyPreferences
import com.leoho.buyledger.platform.syncParentDirectory
import kotlinx.coroutines.CoroutineScope
import java.io.File
import java.util.concurrent.atomic.AtomicBoolean

/**
 * 開啟偏好設定檔；內容毀損時換成空的，讀到的都是預設值，並留下 [resetRecord] 讓 App 說明設定已經重設
 *
 * 紀錄寫不進去時不換掉原本的內容，讀取以 `IOException` 失敗，下次開啟 App 再試
 *
 * @param file 偏好設定檔；一個行程只能開啟一次
 * @param resetRecord 重設過的紀錄，和 [file] 放在同一個目錄
 * @param scope 讀寫檔案的工作，和行程同壽命
 * @return 保存偏好設定的檔案
 */
internal fun openUserPreferences(
    file: File,
    resetRecord: File,
    scope: CoroutineScope,
): DataStore<Preferences> {
    // 空的內容寫不進去時，之後存檔會再重設一次；這時使用者可能已經看過說明並重新設定，不可以再留一次紀錄
    val isRecorded = AtomicBoolean(false)
    return PreferenceDataStoreFactory.create(
        corruptionHandler = ReplaceFileCorruptionHandler {
            // 先留下紀錄再換掉內容；順序相反時，中途結束的行程會回到預設值卻沒有說明
            if (!isRecorded.get()) {
                resetRecord.createNewFile()
                resetRecord.syncParentDirectory()
                isRecorded.set(true)
            }
            emptyPreferences()
        },
        scope = scope,
        produceFile = { file },
    )
}
