//
//  FormattingCaseTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

/// 以現行的顯示格式比對案例表，Android 的顯示格式比對同一份檔案
struct FormattingCaseTests {

    /// 驗證金額、百分比、數字、日期與名稱在兩種語言的文字和案例表相同
    @Test("顯示格式和案例表相同")
    func format_顯示格式案例表_文字和案例表相同() async {
        // Given
        let subject = FormattingCasesParity()

        // When
        let mismatch = await ParityFixtureLibrary(sharedDirectory: "platform")
            .mismatch(in: subject)

        // Then
        #expect(mismatch == nil)
    }
}
