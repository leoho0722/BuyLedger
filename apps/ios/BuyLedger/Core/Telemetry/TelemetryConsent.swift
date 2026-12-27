//
//  TelemetryConsent.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/27.
//

import BuyLedgerSharedCapabilities

/// 使用者是否同意收集使用情形、當機與執行速度的紀錄
///
/// raw value 是偏好儲存保存的字串，和共用模組相同
enum TelemetryConsent: String, Equatable, Sendable {

    /// 還沒選擇，先不收集
    case undecided

    /// 同意
    case granted

    /// 不同意
    case denied
}

// MARK: - Init

extension TelemetryConsent {

    /// 由偏好儲存讀到的字串建立，沒有值或認不得時視為還沒選擇
    ///
    /// - Parameter storedValue: 保存的字串
    init(storedValue: String?) {
        self = storedValue.flatMap(Self.init(rawValue:)) ?? .undecided
    }

    /// 由共用模組的選擇建立
    ///
    /// - Parameter consent: 共用模組的選擇
    init(_ consent: SharedCapabilities.TelemetryConsent) {
        switch consent {
        case .UNDECIDED:
            self = .undecided

        case .GRANTED:
            self = .granted

        case .DENIED:
            self = .denied
        }
    }
}

// MARK: - Computed Properties

extension TelemetryConsent {

    /// 是否可以收集，只有明確同意時為 `true`
    var isAllowed: Bool {
        self == .granted
    }
}
