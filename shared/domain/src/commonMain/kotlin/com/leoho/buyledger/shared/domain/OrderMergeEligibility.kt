package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.nameKey

/**
 * 判斷這筆訂單能不能併入 [primary]
 *
 * @param primary 主訂單
 * @return 不是同一筆、兩者的狀態都可以合併，而且幣別與客戶名稱相同時為 `true`
 */
public fun LedgerOrder.canMergeInto(primary: LedgerOrder): Boolean =
    id != primary.id &&
        primary.status.canMerge() &&
        status.canMerge() &&
        currency == primary.currency &&
        nameKey(customer.name) == nameKey(primary.customer.name)
