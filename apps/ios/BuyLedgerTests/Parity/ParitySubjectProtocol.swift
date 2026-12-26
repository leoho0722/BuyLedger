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

    /// 名稱與備註是否不受 `ParityInputRules` 的字元限制，預設為否
    ///
    /// - Note: 只有結果不受語系影響的主題可以開啟；數字的規則仍然適用
    var allowsAnyText: Bool { get }

    /// 是否以 `ParityInputRules` 檢查案例輸入，預設為是
    ///
    /// - Note: 平台案例表要收偏好儲存的原始值與服務回應的原文，所以關閉；案例名稱重複仍會檢查
    var appliesInputRules: Bool { get }

    /// 依序寫進對照檔的案例
    var cases: [ParityCase<Input>] { get }

    /// 以現行 Swift 實作計算一個案例的結果
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 公式算出的結果
    /// - Throws: 輸入無法組成公式需要的資料時拋出錯誤
    /// - Note: 只有讀寫資料庫的主題需要等待，公式主題以同步函式實作
    func evaluate(_ input: Input) async throws(ParityFixtureError) -> Expected
}

// MARK: - Computed Properties

extension ParitySubjectProtocol {

    /// 公式主題會依名稱排序，名稱的字元要受限制
    var allowsAnyText: Bool {
        false
    }

    /// 公式主題的輸入要讓兩個平台逐位相同，所以要檢查
    var appliesInputRules: Bool {
        true
    }
}
