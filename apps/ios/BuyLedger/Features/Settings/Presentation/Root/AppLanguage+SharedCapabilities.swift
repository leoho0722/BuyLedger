//
//  AppLanguage+SharedCapabilities.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities

// MARK: - Init

extension AppLanguage {

    /// 由共用模組的語言偏好建立
    ///
    /// - Parameter language: 共用模組的語言偏好
    init(_ language: SharedCapabilities.PreferredLanguage) {
        switch language {
        case .TRADITIONAL_CHINESE:
            self = .traditionalChinese

        case .ENGLISH:
            self = .english
        }
    }
}

// MARK: - Computed Properties

extension AppLanguage {

    /// 交給共用模組的語言偏好
    var sharedLanguage: SharedCapabilities.PreferredLanguage {
        switch self {
        case .traditionalChinese:
            .TRADITIONAL_CHINESE

        case .english:
            .ENGLISH
        }
    }
}
