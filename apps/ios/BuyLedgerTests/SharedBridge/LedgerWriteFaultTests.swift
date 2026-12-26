//
//  LedgerWriteFaultTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedDebugSupport
import Testing

@testable import BuyLedger

#if DEBUG

/// UI 測試注入的主檔、開團與刪除訂單失敗的單元測試
///
/// - Note: 交錯失敗的等待沒有結束時，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct LedgerWriteFaultTests {

    /// 驗證注入之後，各啟動參數只讓對應的寫入失敗
    ///
    /// - Parameters:
    ///   - arguments: App 啟動參數
    ///   - expected: 依新增類別、刪除類別、其他主檔寫入、開團寫入、刪除訂單的順序是否失敗
    /// - Throws: 建立資料庫或寫入失敗時丟出錯誤
    @Test(
        "依啟動參數只讓對應的寫入失敗",
        arguments: [
            (["-BLUITest", "-BLUITestLookupWriteFailure"], [true, true, true, false, false]),
            (["-BLUITest", "-BLUITestCampaignWriteFailure"], [false, false, false, true, false]),
            (
                ["-BLUITest", "-BLUITestStaggerCategoryWriteFailures"],
                [true, true, false, false, false]
            ),
            (
                [
                    "-BLUITest",
                    "-BLUITestLookupWriteFailure",
                    "-BLUITestStaggerCategoryWriteFailures",
                ],
                [true, true, true, false, false]
            ),
            (
                ["-BLUITest", "-BLUITestOrderDeleteFailure"],
                [false, false, false, false, true]
            ),
            (["-BLUITest"], [false, false, false, false, false]),
            (["-BLUITestLookupWriteFailure"], [false, false, false, false, false]),
        ] as [([String], [Bool])]
    )
    func injectLedgerWriteFault_各種啟動參數_只讓對應的寫入失敗(
        arguments: [String],
        expected: [Bool]
    ) async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            BLUITestHarness.injectLedgerWriteFaultIfNeeded(
                into: environment.object,
                configuration: BLUITestConfiguration(arguments: arguments),
                sleep: { _ in }
            )

            // When
            let failures = try await probeFailures(of: environment)

            // Then
            #expect(failures == expected)
        }
    }

    /// 驗證交錯失敗時刪除類別等到新增類別送出才回覆，不等新增的回覆；之後的刪除不再等待
    ///
    /// - Throws: 建立故障物件或等待失敗時丟出錯誤
    @Test("交錯失敗時刪除類別等新增類別送出才失敗，新增類別延遲後才回覆")
    func shouldFail_交錯失敗_刪除等新增送出() async throws {
        // Given
        let events = EventLog()
        let durations = LockedValue<[Duration]>([])
        let removalFinished = Signal()
        let staggeredFault = BLUITestLedgerWriteFault(
            configuration: BLUITestConfiguration(
                arguments: ["-BLUITest", "-BLUITestStaggerCategoryWriteFailures"]
            ),
            sleep: { duration in
                durations.withValue {
                    $0.append(duration)
                }
                // 新增類別的回覆排在刪除回覆之後
                await removalFinished.wait()
            }
        )
        let fault = KotlinReference(try #require(staggeredFault))
        let removal = Task {
            let shouldFail = try await fault.object.shouldFail(target: .CATEGORY_REMOVAL)
            events.append("removal")
            removalFinished.send()
            return shouldFail
        }
        // 讓刪除的工作先跑到等待的位置
        for _ in 0..<100 {
            await Task.yield()
        }

        // When
        events.append("addition")
        let additionFailed = try await fault.object.shouldFail(target: .CATEGORY_ADDITION)
        let removalFailed = try await removal.value
        let laterRemovalFailed = try await fault.object.shouldFail(target: .CATEGORY_REMOVAL)

        // Then
        #expect(events.events == ["addition", "removal"])
        #expect([removalFailed, additionFailed, laterRemovalFailed] == [true, true, true])
        #expect(durations.value == [.seconds(6)])
    }
}

// MARK: - Private Method

private extension LedgerWriteFaultTests {

    /// 對每一種寫入各執行一次找不到對象的寫入
    ///
    /// - Parameter environment: 已經注入故障的共用物件
    /// - Returns: 依新增類別、刪除類別、其他主檔寫入、開團寫入、刪除訂單的順序是否失敗
    /// - Throws: 呼叫共用模組失敗時丟出錯誤
    @concurrent
    nonisolated func probeFailures(
        of environment: KotlinReference<SharedEnvironment>
    ) async throws -> [Bool] {
        let targets: [SharedDebugSupport.LedgerWriteTarget] = [
            .CATEGORY_ADDITION,
            .CATEGORY_REMOVAL,
            .OTHER_LOOKUP,
            .CAMPAIGN,
            .ORDER_REMOVAL,
        ]
        var failures: [Bool] = []
        for target in targets {
            let failed = try await probeLedgerWrite(environment: environment.object, target: target)
            failures.append(failed)
        }
        return failures
    }
}

#endif
