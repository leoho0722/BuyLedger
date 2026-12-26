//
//  SyntheticOrderListHandle.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared

#if DEBUG

/// 持有一個合成訂單清單 Store 的 handle
typealias SyntheticOrderListHandle = SharedStoreHandle<
    SyntheticOrderListViewState,
    any SyntheticOrderListIntent,
    SyntheticOrderListEvent
>

#endif
