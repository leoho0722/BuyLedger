//
//  StubSystemSettingsOpener.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import KotlinRuntime

@testable import BuyLedger

/// 不開啟任何畫面的系統設定能力
final class StubSystemSettingsOpener: KotlinBase, SharedCapabilities.SystemSettingsOpener {

    // MARK: - Internal Method

    /// 不做任何事
    func open() {}
}
