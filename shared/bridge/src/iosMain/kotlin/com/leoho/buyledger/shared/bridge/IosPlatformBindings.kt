package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.presentation.StoreFaultReporter

/**
 * 由 iOS App 實作、建立容器時交給共用模組的平台功能
 *
 * @property storeFaultReporter 記錄畫面 Store 的錯誤
 */
public class IosPlatformBindings(public val storeFaultReporter: StoreFaultReporter)
