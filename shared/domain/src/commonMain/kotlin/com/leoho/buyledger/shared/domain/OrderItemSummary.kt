package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.LedgerOrder

/** 列表中的商品摘要，依商品順序每項一行「名稱 x數量」；沒有商品時為 `null`，替代文字由畫面決定 */
public val LedgerOrder.itemSummary: String?
    get() = items
        .takeIf { it.isNotEmpty() }
        ?.joinToString(separator = "\n") { "${it.name} x${it.quantity}" }
