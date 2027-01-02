//
//  BLToastMessage.swift
//  BuyLedger
//
//  Created by Leo Ho on 2027/1/2.
//

import Foundation

/// 一則短暫顯示的成功提示
struct BLToastMessage: Equatable, Sendable {

    // MARK: - Properties

    /// 第幾次提示；連續兩次的文字相同時，依它分辨是新的一次
    let sequence: Int32

    /// 提示的文字
    let text: LocalizedStringResource

    /// UI 測試用來找到提示的識別碼
    let accessibilityIdentifier: String
}
