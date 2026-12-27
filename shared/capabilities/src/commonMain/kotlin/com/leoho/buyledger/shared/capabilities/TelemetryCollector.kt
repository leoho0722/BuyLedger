package com.leoho.buyledger.shared.capabilities

import com.leoho.buyledger.shared.coremodel.StoredValueEnum
import com.leoho.buyledger.shared.coremodel.callPlatform
import kotlin.coroutines.cancellation.CancellationException

/**
 * 使用者是否同意收集使用情形、當機與執行速度的紀錄
 *
 * @property storedValue 偏好設定保存的字串
 */
public enum class TelemetryConsent(override val storedValue: String) : StoredValueEnum {

    /** 還沒選擇，先不收集 */
    UNDECIDED("undecided"),

    /** 同意 */
    GRANTED("granted"),

    /** 不同意 */
    DENIED("denied"),
}

/**
 * 平台收集使用情形、當機與執行速度紀錄的功能
 *
 * 啟動時由平台自己依保存的選擇設定，這裡只套用執行期間的改變
 */
public interface TelemetryCollector {

    /**
     * 套用使用者改變後的選擇，返回時已經生效；沒有同意時一併刪除裝置上還沒傳出的紀錄，SDK 已經排入傳送的不一定刪得掉
     *
     * @param consent 使用者目前的選擇
     */
    public suspend fun applyConsent(consent: TelemetryConsent)
}

/**
 * 套用使用者改變後的選擇，平台丟出的錯誤轉成失敗
 *
 * @param consent 使用者目前的選擇
 * @return 平台正常返回時為 `true`，丟出錯誤時為 `false`
 * @throws CancellationException 呼叫端被取消時
 */
public suspend fun TelemetryCollector.applyConsentOrFailure(consent: TelemetryConsent): Boolean =
    callPlatform(onFailure = { false }) {
        applyConsent(consent)
        true
    }
