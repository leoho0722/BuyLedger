//
//  TimeLimitTrait+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/27.
//

import Testing

extension TimeLimitTrait.Duration {

    /// 判斷測試卡住的時間，不是效能要求
    ///
    /// CI 的虛擬機偶爾整台停住兩三分鐘，上限要比這種停頓長，停頓才不會被當成卡住
    static let hangLimit: Self = .minutes(5)
}
