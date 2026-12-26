package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.LedgerQueries
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.customers.CustomersIntent
import com.leoho.buyledger.shared.presentation.customers.CustomersOutput
import com.leoho.buyledger.shared.presentation.customers.CustomersState
import com.leoho.buyledger.shared.presentation.customers.makeCustomersStore
import org.koin.core.Koin

/**
 * 從容器取出依賴建立客戶頁的 Store，兩個平台的入口都經過這裡
 *
 * Store 不登記在容器：容器以去掉泛型的類別辨識型別，各畫面的 Store 會互相覆蓋
 *
 * @return 已經開始讀取訂單的新 Store
 */
internal fun Koin.buildCustomersStore(): Store<CustomersState, CustomersIntent, CustomersOutput> =
    makeCustomersStore(
        runtime = get(),
        orders = get<LedgerQueries>().orders,
        nameCollator = get(),
    )
