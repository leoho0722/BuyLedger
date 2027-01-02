package com.leoho.buyledger.shared.coremodel

import java.text.Normalizer

/**
 * 把同一個字的不同寫法統一成組合形式
 *
 * @param text 原本的文字
 * @return [text] 的組合形式 (NFC)
 */
public actual fun composedText(text: String): String = Normalizer.normalize(text, Normalizer.Form.NFC)
