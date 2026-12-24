package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.coremodel.NameCollator

/**
 * Android 還沒有正式的名稱排序，對照測試改用測試的規則 [NaturalAsciiCollator]
 *
 * @return 每次呼叫都回傳新的 [NaturalAsciiCollator]
 */
internal actual fun parityNameCollator(): NameCollator = NaturalAsciiCollator()
