package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.LedgerOrder

/**
 * 帳本每一種查詢的來源，一種查詢一個屬性
 *
 * 整組以一個型別交給相依注入容器：容器以去掉泛型的類別辨識型別，逐一登記時不同查詢會互相覆蓋
 *
 * @property orders 全部訂單
 */
public class LedgerQueries(public val orders: LedgerQuerySource<List<LedgerOrder>>)
