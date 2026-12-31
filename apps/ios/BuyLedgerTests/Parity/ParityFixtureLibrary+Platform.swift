//
//  ParityFixtureLibrary+Platform.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

// MARK: - Computed Properties

extension ParityFixtureLibrary {

    /// repo 內放平台案例表的目錄，錄製的開關和公式對照檔相同
    static var platformCases: ParityFixtureLibrary {
        ParityFixtureLibrary(
            directory: TestPaths().iosRoot
                .appending(path: "../../shared/fixtures/platform")
                .standardized,
            isRecording: ProcessInfo.processInfo.environment["BL_RECORD_PARITY_FIXTURES"] == "1"
        )
    }
}

// MARK: - Internal Method

extension ParityFixtureLibrary {

    /// 檢查一個主題並回傳失敗內容
    ///
    /// - Parameter subject: 要檢查的主題
    /// - Returns: 檢查失敗的錯誤；通過時為 `nil`
    func mismatch(in subject: some ParitySubjectProtocol) async -> ParityFixtureError? {
        do throws(ParityFixtureError) {
            try await check(subject)
            return nil
        } catch {
            return error
        }
    }
}
