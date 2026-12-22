//
//  ParityFixtureError.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

/// 對照檔的讀寫與比對錯誤
enum ParityFixtureError: Error, Equatable {

    /// 案例名稱或順序和測試內的案例不同
    ///
    /// - Parameters:
    ///   - subject: 主題名稱
    ///   - committed: 對照檔內的案例名稱
    ///   - current: 測試內的案例名稱
    case caseNamesDiffer(subject: String, committed: [String], current: [String])

    /// 重算的結果和對照檔不同
    ///
    /// - Parameters:
    ///   - subject: 主題名稱
    ///   - caseName: 案例名稱
    ///   - difference: 第一個不同的欄位
    case expectedDiffers(subject: String, caseName: String, difference: ParityJSON.Difference)

    /// 對照檔的格式版本或主題名稱不符
    ///
    /// - Parameters:
    ///   - subject: 主題名稱
    ///   - committedVersion: 對照檔內的格式版本
    ///   - committedSubject: 對照檔內的主題名稱
    case headerDiffers(subject: String, committedVersion: Int, committedSubject: String)

    /// 對照檔的輸入和測試內的案例不同
    ///
    /// - Parameters:
    ///   - subject: 主題名稱
    ///   - caseName: 案例名稱
    ///   - difference: 第一個不同的欄位
    case inputDiffers(subject: String, caseName: String, difference: ParityJSON.Difference)

    /// 案例輸入無法組成公式需要的資料
    ///
    /// - Parameter reason: 原因
    case invalidInput(reason: String)

    /// 案例輸入違反對照檔的規則
    ///
    /// - Parameters:
    ///   - subject: 主題名稱
    ///   - violations: 每一項違反的說明
    case rulesViolated(subject: String, violations: [String])

    /// 對照檔無法讀寫
    ///
    /// - Parameters:
    ///   - subject: 主題名稱
    ///   - reason: 系統回報的原因
    case unreadable(subject: String, reason: String)
}
