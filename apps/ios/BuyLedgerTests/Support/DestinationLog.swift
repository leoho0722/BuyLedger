//
//  DestinationLog.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

@testable import BuyLedger

/// 依順序記下 Coordinator 交給根層的目的地
@MainActor
final class DestinationLog {

    // MARK: - Properties

    /// 依順序的目的地
    private(set) var values: [AppDestination] = []
}

// MARK: - Internal Method

extension DestinationLog {

    /// 記下一個目的地
    ///
    /// - Parameter destination: 要前往的目的地
    func append(_ destination: AppDestination) {
        values.append(destination)
    }
}
