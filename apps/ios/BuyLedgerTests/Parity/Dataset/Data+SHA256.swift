//
//  Data+SHA256.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import CryptoKit
import Foundation

// MARK: - Computed Properties

extension Data {

    /// 內容的 SHA-256，小寫十六進位
    var sha256: String {
        SHA256.hash(data: self).map { String(format: "%02x", $0) }.joined()
    }
}
