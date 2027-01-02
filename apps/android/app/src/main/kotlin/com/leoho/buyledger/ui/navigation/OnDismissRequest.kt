package com.leoho.buyledger.ui.navigation

import android.content.pm.ApplicationInfo
import android.util.Log
import androidx.activity.compose.BackHandler
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.platform.LocalContext

/** 系統 log 的標籤 */
private const val TAG = "OnDismissRequest"

/**
 * 由畫面決定怎麼回應使用者的關閉要求：返回鍵、返回手勢、sheet 的下滑，以及點擊 sheet 與對話框的外側
 *
 * 使用之後就不再自動移除這一層，要由 Store 的輸出關閉。沒有使用時，一般畫面、sheet 與對話框照常移除；
 * 表單則不關閉，避免輸入中的內容沒有詢問就消失，所以每個表單都要使用
 *
 * sheet 會先收起才回報，所以裡面的 Store 收到要求之後一定要關閉；需要先詢問是否捨棄的 sheet 不放進返回堆疊，
 * 由畫面以 `BLSheet` 開啟
 *
 * @param onRequest 處理關閉要求
 */
@Composable
fun OnDismissRequest(onRequest: () -> Unit) {
    val dismissal = LocalOverlayDismissal.current
    if (dismissal == null) {
        BackHandler(onBack = onRequest)
    } else {
        val currentRequest by rememberUpdatedState(onRequest)
        DisposableEffect(dismissal) {
            dismissal.onRequest = { currentRequest() }
            onDispose { dismissal.onRequest = null }
        }
    }
}

/**
 * 表單的預設：關閉要求沒有作用，並在偵錯版記錄下來
 *
 * 要放在表單的內容之前，表單自己的 [OnDismissRequest] 才會優先
 *
 * @param form 沒有處理關閉要求的表單
 */
@Composable
internal fun IgnoreFormDismissal(form: ScreenKey) {
    val context = LocalContext.current
    BackHandler {
        val isDebuggable = context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0
        // 畫面的參數可能含有編號或名稱，只記錄型別
        if (isDebuggable) Log.w(TAG, "這個表單沒有接關閉要求：${form::class.java.simpleName}")
    }
}
