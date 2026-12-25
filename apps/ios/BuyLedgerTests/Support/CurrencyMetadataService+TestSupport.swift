//
//  CurrencyMetadataService+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

@testable import BuyLedger

// MARK: - Computed Properties

extension CurrencyMetadataService {

    /// 每個操作都沒有指定，被呼叫就讓測試失敗
    static var unset: Self {
        Self(
            fetchCodes: UnsetOperation(name: "CurrencyMetadataService.fetchCodes").returning([]),
            refreshIfStale: UnsetOperation(name: "CurrencyMetadataService.refreshIfStale")
                .returning(false)
        )
    }
}
