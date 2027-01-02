//
//  MockTelemetryCollector.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/27.
//

import BuyLedgerSharedCapabilities
import KotlinRuntime

@testable import BuyLedger

/// 收下選擇但不做任何事的遙測能力
final class MockTelemetryCollector: KotlinBase, SharedCapabilities.TelemetryCollector {

    // MARK: - Internal Method

    /// 固定視為套用成功
    ///
    /// - Parameter consent: 不使用
    func applyConsent(consent: SharedCapabilities.TelemetryConsent) async throws {}
}
