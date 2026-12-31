//
//  SettingsService+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

@testable import BuyLedger

// MARK: - Computed Properties

extension SettingsService {

    /// 每個操作都沒有指定，被呼叫就讓測試失敗
    static var unset: Self {
        Self(
            load: UnsetOperation(name: "SettingsService.load").returning(SettingsSnapshot()),
            save: UnsetOperation(name: "SettingsService.save").returningNothing()
        )
    }
}
