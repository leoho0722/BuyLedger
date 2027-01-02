package com.leoho.buyledger.platform

import androidx.appcompat.app.AppCompatActivity
import kotlinx.coroutines.CompletableDeferred

/**
 * App 範圍的物件取得目前 Activity 的唯一途徑
 *
 * Activity 會隨旋轉等設定變更重建，所以平台能力不保存 Activity，而是經 [request] 提出要求；
 * 重建期間等待中的要求留著，接到新的 Activity，Activity 不會再回來時以取消收尾
 *
 * 函式都在主執行緒呼叫
 */
class ActivityBridge {

    /** 還沒結束的 Activity，後建立的在後面 */
    private val activities = mutableListOf<AppCompatActivity>()

    /** 還沒有結果的要求 */
    private val pendingRequests = mutableListOf<PendingRequest<*>>()

    /**
     * 登記一個 Activity；在 `super.onCreate()` 之後呼叫，此時系統已經還原等待中的結果
     *
     * @param activity 建立中的 Activity
     * @param isRecreated 是不是系統重建的；只有重建的 Activity 會收到之前開啟的畫面的結果
     */
    fun attach(activity: AppCompatActivity, isRecreated: Boolean) {
        activities += activity
        // 接回或取消時可能立刻結束，迴圈期間清單會改變
        val waitingRequests = pendingRequests.filter { it.activity == null }
        if (isRecreated) {
            waitingRequests.forEach { it.connect(activity, isFirstConnection = false) }
        } else {
            // 系統從頭開啟畫面，原本的 Activity 不會重建，等待中的要求不會有結果
            waitingRequests.forEach { it.cancel() }
        }
    }

    /**
     * 移除一個 Activity；在 `onDestroy()` 呼叫
     *
     * @param activity 正在結束或等待重建的 Activity
     */
    fun detach(activity: AppCompatActivity) {
        activities -= activity
        pendingRequests.filter { it.activity === activity }.forEach { request ->
            if (activity.isFinishing) request.cancel() else request.disconnect()
        }
    }

    /**
     * 以目前的 Activity 提出要求並等待結果
     *
     * @param R 結果的型別
     * @param request 還沒使用過的要求
     * @return 結果，只會有一個；使用者取消、Activity 不會再回來，或目前沒有 Activity 時為 `null`
     * @throws kotlinx.coroutines.CancellationException 呼叫端被取消時，之後的結果不再接收
     */
    suspend fun <R : Any> request(request: ActivityRequest<R>): R? {
        val activity = activities.lastOrNull() ?: return null
        val pendingRequest = PendingRequest(request)
        pendingRequests += pendingRequest
        return try {
            pendingRequest.connect(activity, isFirstConnection = true)
            pendingRequest.await()
        } finally {
            pendingRequests -= pendingRequest
            pendingRequest.disconnect()
        }
    }

    /**
     * 一個等待結果的要求
     *
     * @param R 結果的型別
     * @property request 要求的內容
     */
    private class PendingRequest<R : Any>(private val request: ActivityRequest<R>) {

        /** 結果；只能完成一次，重複回報的結果不會再送出 */
        private val result = CompletableDeferred<R?>()

        /** 目前接著的 Activity；等待重建時為 `null` */
        var activity: AppCompatActivity? = null
            private set

        /**
         * 接到一個 Activity
         *
         * @param activity 目前的 Activity
         * @param isFirstConnection 是不是第一次
         */
        fun connect(activity: AppCompatActivity, isFirstConnection: Boolean) {
            this.activity = activity
            request.connect(activity, isFirstConnection) { result.complete(it) }
        }

        /** 放開目前的 Activity，已經放開時不做事 */
        fun disconnect() {
            if (activity == null) return
            activity = null
            request.disconnect()
        }

        /** 以取消結束等待 */
        fun cancel() {
            result.complete(null)
        }

        /**
         * 等待結果
         *
         * @return 結果，`null` 代表取消
         */
        suspend fun await(): R? = result.await()
    }
}
