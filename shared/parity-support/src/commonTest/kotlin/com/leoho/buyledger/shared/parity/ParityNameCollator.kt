package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.coremodel.NameCollator

/**
 * 對照測試使用的名稱排序；iOS 用正式的實作，Android 還沒有正式的實作，用測試的規則
 *
 * @return 各平台的 actual 提供的 [NameCollator]
 */
internal expect fun parityNameCollator(): NameCollator
