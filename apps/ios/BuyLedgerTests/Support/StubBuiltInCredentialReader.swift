//
//  StubBuiltInCredentialReader.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import KotlinRuntime

@testable import BuyLedger

/// 任何名稱都回傳同一把假金鑰的內建金鑰能力
final class StubBuiltInCredentialReader: KotlinBase, SharedCapabilities.BuiltInCredentialReader {

    // MARK: - Internal Method

    /// 回傳固定的假金鑰
    ///
    /// - Parameter name: 不使用
    /// - Returns: 假金鑰
    func read(name: String) -> SharedCapabilities.SecretText? {
        SharedCapabilities.SecretText(value: "stub-credential")
    }
}
