package com.leoho.buyledger.shared.presentation.session

import com.leoho.buyledger.shared.capabilities.TelemetryCollector
import com.leoho.buyledger.shared.capabilities.TelemetryConsent

/** 記下套用過的選擇、由測試決定會不會失敗的平台收集功能 */
internal class MockTelemetryCollector : TelemetryCollector {

    /** 依順序記下的選擇 */
    val applied: MutableList<TelemetryConsent> = mutableListOf()

    /** 套用時是否丟出錯誤 */
    var isFailing: Boolean = false

    /**
     * 記下選擇
     *
     * @param consent 使用者目前的選擇
     * @throws IllegalStateException [isFailing] 為 `true` 時
     */
    override suspend fun applyConsent(consent: TelemetryConsent) {
        applied.add(consent)
        check(!isFailing) { "測試指定的失敗" }
    }
}
