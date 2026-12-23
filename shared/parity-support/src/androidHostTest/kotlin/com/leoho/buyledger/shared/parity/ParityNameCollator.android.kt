package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.coremodel.NameCollator

internal actual fun parityNameCollator(): NameCollator = NaturalAsciiCollator()
