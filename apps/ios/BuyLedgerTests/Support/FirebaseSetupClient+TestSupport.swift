//
//  FirebaseSetupClient+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

@testable import BuyLedger

// MARK: - Computed Properties

extension FirebaseSetupClient {

    /// 每個操作都沒有指定，被呼叫就讓測試失敗
    static var unset: Self {
        Self(
            installAppCheckProvider: UnsetOperation(
                name: "FirebaseSetupClient.installAppCheckProvider"
            ).returningNothing(),
            configureApp: UnsetOperation(name: "FirebaseSetupClient.configureApp")
                .returningNothing()
        )
    }
}
