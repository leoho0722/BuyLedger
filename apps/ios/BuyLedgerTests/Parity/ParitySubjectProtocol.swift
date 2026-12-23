//
//  ParitySubjectProtocol.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

/// 一個公式主題：固定的案例輸入，以及以現行 Swift 實作算出結果的方法
protocol ParitySubjectProtocol {

    /// 案例輸入的形狀
    associatedtype Input: Codable

    /// 案例結果的形狀
    associatedtype Expected: Codable

    /// 主題名稱，也是對照檔的檔名
    var name: String { get }

    /// 依序寫進對照檔的案例
    var cases: [ParityCase<Input>] { get }

    /// 以現行 Swift 實作計算一個案例的結果
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 公式算出的結果
    /// - Throws: 輸入無法組成公式需要的資料時拋出錯誤
    func evaluate(_ input: Input) throws(ParityFixtureError) -> Expected
}
