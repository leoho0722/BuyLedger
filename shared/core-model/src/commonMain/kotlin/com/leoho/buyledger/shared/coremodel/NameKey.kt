package com.leoho.buyledger.shared.coremodel

/**
 * 比較名稱用的字串；兩個名稱的結果相同時就是同一個名稱
 *
 * 「が」可以寫成一個字元，也可以寫成「か」加濁點，Swift 比較字串時視為相同，Kotlin 的 `==` 則不同。
 * 只用來比較與分組，顯示與保存都用原本的名稱
 *
 * @param name 原本的名稱
 * @return 比較用的字串；採用的正規化形式依平台而不同
 */
public expect fun nameKey(name: String): String
