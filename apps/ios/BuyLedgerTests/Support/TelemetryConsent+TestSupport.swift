//
//  TelemetryConsent+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/27.
//

import BuyLedgerSharedCapabilities

@testable import BuyLedger

// MARK: - Computed Properties

extension TelemetryConsent {

    /// 共用模組對應的選擇；共用模組的型別不是 `Sendable`，不能直接當作測試的參數
    var shared: SharedCapabilities.TelemetryConsent {
        switch self {
        case .undecided:
            .UNDECIDED

        case .granted:
            .GRANTED

        case .denied:
            .DENIED
        }
    }
}
