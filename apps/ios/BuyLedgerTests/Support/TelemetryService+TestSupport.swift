//
//  TelemetryService+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

@testable import BuyLedger

// MARK: - Computed Properties

extension TelemetryService {

    /// 每個操作都沒有指定，被呼叫就讓測試失敗
    static var unset: Self {
        Self(
            enablePreInitializationCollection: UnsetOperation(
                name: "TelemetryService.enablePreInitializationCollection"
            ).returningNothing(),
            enableCollection: UnsetOperation(name: "TelemetryService.enableCollection")
                .returningNothing(),
            recordMigrationSummary: UnsetOperation(name: "TelemetryService.recordMigrationSummary")
                .returningNothing()
        )
    }
}
