//
//  TimeInterval+Extensions.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

// MARK: - Computed Properties

extension TimeInterval {

    /// 四捨五入到整秒的經過時間；期間系統時間往回調時為 0
    var elapsedWholeSeconds: Int {
        max(0, Int(rounded()))
    }
}
