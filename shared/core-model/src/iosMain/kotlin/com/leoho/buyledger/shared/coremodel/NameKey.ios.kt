package com.leoho.buyledger.shared.coremodel

import platform.Foundation.NSString
import platform.Foundation.decomposedStringWithCanonicalMapping

/**
 * 取得比較名稱用的字串
 *
 * 用分解形式：Foundation 的組合形式不會把韓文音節和分開的尾音合成一個字
 *
 * @param name 原本的名稱
 * @return [name] 的分解形式 (NFD)
 */
@Suppress("CAST_NEVER_SUCCEEDS")
public actual fun nameKey(name: String): String = (name as NSString).decomposedStringWithCanonicalMapping
