package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.coremodel.LocalizedStandardNameCollator
import com.leoho.buyledger.shared.coremodel.NameCollator

/**
 * iOS 對照測試用正式的名稱排序 [LocalizedStandardNameCollator]
 *
 * @return 每次呼叫都回傳新的 [LocalizedStandardNameCollator]
 */
internal actual fun parityNameCollator(): NameCollator = LocalizedStandardNameCollator()
