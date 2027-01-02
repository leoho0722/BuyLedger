package com.leoho.buyledger.shared.coremodel

import platform.Foundation.NSString
import platform.Foundation.precomposedStringWithCanonicalMapping

/**
 * 把同一個字的不同寫法統一成組合形式
 *
 * @param text 原本的文字
 * @return [text] 的組合形式 (NFC)；Foundation 不會把韓文音節和分開的尾音合成一個字
 */
@Suppress("CAST_NEVER_SUCCEEDS")
public actual fun composedText(text: String): String = (text as NSString).precomposedStringWithCanonicalMapping
