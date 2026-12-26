//
//  SignificantTimeChangeService+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

@testable import BuyLedger

// MARK: - Computed Properties

extension SignificantTimeChangeService {

    /// 每個操作都沒有指定，被呼叫就讓測試失敗
    static var unset: Self {
        Self(
            changes: UnsetOperation(name: "SignificantTimeChangeService.changes").returning(
                AsyncStream<Void> { $0.finish() }
            )
        )
    }
}
