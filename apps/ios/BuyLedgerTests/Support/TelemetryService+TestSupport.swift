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
            discardStoredRecords: UnsetOperation(name: "TelemetryService.discardStoredRecords")
                .returningNothing(),
            prepareCollection: UnsetOperation(name: "TelemetryService.prepareCollection")
                .returningNothing(),
            setCollectionAllowed: UnsetOperation(name: "TelemetryService.setCollectionAllowed")
                .returningNothing(),
            recordMigrationSummary: UnsetOperation(name: "TelemetryService.recordMigrationSummary")
                .returningNothing()
        )
    }
}
