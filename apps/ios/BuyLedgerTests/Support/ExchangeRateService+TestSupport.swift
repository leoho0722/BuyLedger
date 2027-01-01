//
//  ExchangeRateService+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

@testable import BuyLedger

// MARK: - Computed Properties

extension ExchangeRateService {

    /// 每個操作都沒有指定，被呼叫就讓測試失敗
    static var unset: Self {
        Self(
            fetchLatest: UnsetOperation(name: "ExchangeRateService.fetchLatest").returning(
                FXRateSnapshot(
                    date: Date(timeIntervalSince1970: 0),
                    base: .twd,
                    rates: [:],
                    source: nil
                )
            )
        )
    }
}
