//
//  SharedStoreFaultReporterTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import OSLog
import Testing

@testable import BuyLedger

/// `SharedStoreFaultReporter` 寫下紀錄與中止的單元測試
struct SharedStoreFaultReporterTests {

    // MARK: - Properties

    /// 取代寫紀錄的動作收到的等級與內容
    private let records = EventLog()

    /// 取代中止的動作收到的內容
    private let failures = EventLog()

    /// 驗證寫入晚到的失敗只記錄，使用者離開畫面不會讓偵錯版中止
    @Test("寫入晚到的失敗只記錄，不中止")
    func report_寫入晚到失敗_只記錄() {
        // Given
        let reporter = makeReporter()

        // When
        reporter.report(kind: .LATE_COMMIT_FAILED, detail: "OrdersReducer：save，SAVE_FAILED")

        // Then
        #expect(records.events == ["error LATE_COMMIT_FAILED：OrdersReducer：save，SAVE_FAILED"])
        #expect(failures.events == [])
    }

    /// 驗證讀取失敗只記錄，畫面照常顯示失敗或保留原本的內容
    @Test("讀取失敗只記錄，不中止")
    func report_讀取失敗_只記錄() {
        // Given
        let reporter = makeReporter()

        // When
        reporter.report(kind: .LOAD_FAILED, detail: "CustomersReducer：OBSERVE_ORDERS，Storage")

        // Then
        #expect(records.events == ["error LOAD_FAILED：CustomersReducer：OBSERVE_ORDERS，Storage"])
        #expect(failures.events == [])
    }

    /// 驗證代表程式寫錯的種類先寫下紀錄再中止，紀錄只含種類與細節
    @Test("程式寫錯的種類記錄後中止，紀錄只含種類與細節")
    func report_程式寫錯的種類_記錄後中止() {
        // Given
        let reporter = makeReporter()

        // When
        reporter.report(kind: .OFF_MAIN_THREAD, detail: "CustomersReducer：send")
        reporter.report(kind: .REDUCER_FAILED, detail: "CustomersReducer：IllegalStateException")
        reporter.report(kind: .EFFECT_FAILED, detail: "CustomersReducer：query，NullPointerException")

        // Then
        let expected = [
            "OFF_MAIN_THREAD：CustomersReducer：send",
            "REDUCER_FAILED：CustomersReducer：IllegalStateException",
            "EFFECT_FAILED：CustomersReducer：query，NullPointerException",
        ]
        #expect(records.events == expected.map { "fault \($0)" })
        #expect(failures.events == expected)
    }

    /// 驗證共用模組的 Store 丟出訊息帶客戶名稱與金額的例外時，寫下的內容只有類別名稱
    ///
    /// - Throws: 暫存目錄建立、關閉環境或刪除目錄失敗時丟出錯誤
    @Test("例外訊息帶名稱與金額時，紀錄不含它們")
    @MainActor
    func report_例外訊息帶名稱與金額_紀錄不含它們() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let environment = KotlinReference(
            makeSharedEnvironment(
                configuration: directory.configuration(),
                bindings: SharedLedgerTestSupport.makeBindings(reporter: makeReporter()),
                requiresWriteBack: false
            )
        )

        // When
        injectStoreReducerFault(environment: environment.object)

        // Then
        let expected = ["REDUCER_FAILED：FaultInjectionReducer：IllegalStateException"]
        #expect(records.events == expected.map { "fault \($0)" })
        #expect(failures.events == expected)
        try await environment.object.close()
        try directory.remove()
    }
}

// MARK: - Private Method

private extension SharedStoreFaultReporterTests {

    /// 建立寫紀錄與中止都改成記下內容的回報物件
    ///
    /// - Returns: 受測物件
    func makeReporter() -> SharedStoreFaultReporter {
        SharedStoreFaultReporter(
            record: { [records] level, message in
                records.append("\(level == .fault ? "fault" : "error") \(message)")
            },
            fail: { [failures] in failures.append($0) }
        )
    }
}
