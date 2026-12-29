package com.leoho.buyledger.platform

import android.app.Activity
import android.app.Instrumentation
import android.content.Intent
import android.content.IntentFilter
import android.net.Uri
import androidx.activity.ComponentActivity

/**
 * 開啟之後停住的系統檔案挑選器，由測試以 [finish] 決定什麼時候有結果；開啟的次數是 `hits`
 *
 * 不會真的開啟畫面，所以受測的 Activity 一直在前景
 */
class HeldDocumentPicker :
    Instrumentation.ActivityMonitor(
        IntentFilter(Intent.ACTION_CREATE_DOCUMENT).apply { addDataType(ARCHIVE_TYPE) },
        null, // 不直接回傳結果
        true, // 攔下開啟的要求
    ) {

    /**
     * 使用者選好位置或取消；在主執行緒呼叫
     *
     * @param activity 目前的 Activity，可以是重建之後的
     * @param document 使用者選的檔案；`null` 代表取消
     * @throws IllegalStateException androidx.activity 保存要求的格式改了，讀不到等待中的要求時
     * @throws NoSuchElementException 沒有開啟過挑選器時
     */
    fun finish(activity: ComponentActivity, document: Uri?) {
        activity.finishPendingRequest(documentResult(document))
    }

    /** 挑選器的設定 */
    companion object {

        /** 建立的檔案格式 */
        const val ARCHIVE_TYPE = "application/zip"
    }
}

/**
 * 使用者在檔案挑選器選擇的結果
 *
 * @param document 選的檔案；`null` 代表取消
 * @return 系統回傳的結果
 */
private fun documentResult(document: Uri?): Instrumentation.ActivityResult = if (document == null) {
    Instrumentation.ActivityResult(Activity.RESULT_CANCELED, null)
} else {
    Instrumentation.ActivityResult(Activity.RESULT_OK, Intent().setData(document))
}
