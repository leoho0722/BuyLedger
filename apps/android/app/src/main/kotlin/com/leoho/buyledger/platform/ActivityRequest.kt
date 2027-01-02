package com.leoho.buyledger.platform

import androidx.activity.result.ActivityResultLauncher
import androidx.activity.result.contract.ActivityResultContract
import androidx.appcompat.app.AppCompatActivity

/**
 * 需要 Activity 才能進行、之後才有結果的要求，例如系統對話框
 *
 * 函式都在主執行緒呼叫
 *
 * @param R 結果的型別
 */
interface ActivityRequest<R : Any> {

    /**
     * 接到一個 Activity；第一次才開始要求，之後只把結果接回來
     *
     * @param activity 目前的 Activity；不可在 [disconnect] 之後繼續持有
     * @param isFirstConnection 是不是第一次；Activity 重建之後為 `false`，系統的畫面仍在原本的位置
     * @param report 回報結果，`null` 代表使用者取消；只有第一次呼叫有作用
     */
    fun connect(
        activity: AppCompatActivity,
        isFirstConnection: Boolean,
        report: (R?) -> Unit,
    )

    /** 放開目前的 Activity：要重建、已經有結果，或不再需要結果 */
    fun disconnect()
}

/**
 * 以 Activity Result API 開啟的一種畫面，例如要求權限的對話框
 *
 * 名稱固定而不是每次不同：Activity 重建後以同一個名稱重新註冊，才收得到等待中的結果
 *
 * @param I 輸入的型別
 * @param R 結果的型別
 * @property key 整個 App 不重複的名稱；同一種畫面一次只能有一個要求
 * @property contract 開啟的畫面與結果的格式，`null` 代表使用者取消
 */
class ActivityResultType<I, R : Any>(val key: String, val contract: ActivityResultContract<I, R?>)

/**
 * 開啟另一個畫面並等待結果的要求
 *
 * @param I 輸入的型別
 * @param R 結果的型別
 * @property type 要開啟的畫面
 * @property input 開啟畫面時的輸入
 */
class ActivityResultRequest<I, R : Any>(val type: ActivityResultType<I, R>, private val input: I) :
    ActivityRequest<R> {

    /** 目前的 Activity 上的註冊 */
    private var launcher: ActivityResultLauncher<I>? = null

    /**
     * 註冊並在第一次時開啟畫面；重建期間送達的結果會在註冊時回報
     *
     * 系統會留著沒有人接的結果，註冊時立刻送出；第一次註冊時收到的屬於更早的要求，所以丟棄
     *
     * @param activity 目前的 Activity
     * @param isFirstConnection 是不是第一次
     * @param report 回報結果
     * @throws android.content.ActivityNotFoundException 裝置沒有可以處理的 App 時
     */
    override fun connect(
        activity: AppCompatActivity,
        isFirstConnection: Boolean,
        report: (R?) -> Unit,
    ) {
        var isAccepting = !isFirstConnection
        val launcher = activity.activityResultRegistry.register(type.key, type.contract) {
            if (isAccepting) report(it)
        }
        this.launcher = launcher
        if (isFirstConnection) {
            isAccepting = true
            launcher.launch(input)
        }
    }

    /** 解除註冊 */
    override fun disconnect() {
        launcher?.unregister()
        launcher = null
    }
}
