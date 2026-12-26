//
//  SharedStoreSource+SyntheticOrderList.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import KotlinCoroutineSupport

#if DEBUG

// MARK: - Init

extension SharedStoreSource
where
    ViewState == SyntheticOrderListViewState,
    Intent == any SyntheticOrderListIntent,
    Output == SyntheticOrderListEvent
{

    /// 接上合成訂單清單的外觀類別
    ///
    /// - Parameters:
    ///   - facade: 共用模組建立的 Store
    ///   - makeViewState: 把共用模組的狀態對映成畫面的值
    init(
        facade: SyntheticOrderListStoreFacade,
        makeViewState: @escaping @MainActor (SyntheticOrderListState) -> ViewState
    ) {
        self.init(
            state: facade.state,
            outputSequence: facade.outputSequence,
            currentState: { facade.currentState() },
            makeViewState: makeViewState,
            send: { facade.send(intent: $0) },
            takeOutputs: { facade.takeOutputs().map { SyntheticOrderListEvent($0) } },
            close: { facade.close() }
        )
    }
}

#endif
