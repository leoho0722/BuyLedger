package com.leoho.buyledger.shared.coremodel

import java.text.Normalizer

/**
 * 取得比較名稱用的字串
 *
 * @param name 原本的名稱
 * @return [name] 的組合形式 (NFC)
 */
public actual fun nameKey(name: String): String = Normalizer.normalize(name, Normalizer.Form.NFC)
