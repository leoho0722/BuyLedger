//
//  ParityCase.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

/// 一個案例的名稱與輸入
struct ParityCase<Input> {

    // MARK: - Properties

    /// 案例名稱，在主題內不重複
    let name: String

    /// 案例輸入
    let input: Input
}
