//
//  BiometricAuthService+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

@testable import BuyLedger

// MARK: - Computed Properties

extension BiometricAuthService {

    /// 每個操作都沒有指定，被呼叫就讓測試失敗
    static var unset: Self {
        Self(
            isAvailable: UnsetOperation(name: "BiometricAuthService.isAvailable").returning(false),
            authenticate: UnsetOperation(name: "BiometricAuthService.authenticate")
                .returning(.failure),
            biometryType: UnsetOperation(name: "BiometricAuthService.biometryType")
                .returning(.unavailable)
        )
    }
}
