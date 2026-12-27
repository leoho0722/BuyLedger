package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.coremodel.NameCollator

/**
 * Android 的名稱排序由 App 實作，對照測試改用測試的規則 [NaturalAsciiCollator]
 *
 * @return 每次呼叫都回傳新的 [NaturalAsciiCollator]
 */
internal actual fun parityNameCollator(): NameCollator = NaturalAsciiCollator()
