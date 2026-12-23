package com.leoho.buyledger.shared.coremodel

import java.text.Normalizer

public actual fun nameKey(name: String): String = Normalizer.normalize(name, Normalizer.Form.NFC)
