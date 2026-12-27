//
//  SharedLedgerAccessTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Testing

@testable import BuyLedger

/// `SharedLedgerAccess` 的單元測試
struct SharedLedgerAccessTests {

    // MARK: - Properties

    /// SwiftData 退役的紀錄
    private static let retirement = LegacyStoreRetirement(
        stoppedAt: EpochMilliseconds(3_000),
        dataThrough: EpochMilliseconds(2_500)
    )

    /// 各種開啟結果，以及推斷主要來源用的紀錄
    private static let accessCases: [AccessCase] = [
        AccessCase(access: .notOpened, markers: .unreadable),
        AccessCase(access: .missing, markers: .missing),
        AccessCase(access: .newerSchema, markers: .unreadable),
        AccessCase(
            access: .readable(
                SharedLedgerStatus(
                    importCompletedAt: nil,
                    lastImportOutcome: nil,
                    consecutiveImportFailures: 0,
                    switchedAt: EpochMilliseconds(1_000),
                    landedAt: EpochMilliseconds(2_000),
                    recordCounts: [:],
                    issues: [],
                    retirement: retirement
                )
            ),
            markers: .readable(
                switchedAt: EpochMilliseconds(1_000),
                landedAt: EpochMilliseconds(2_000),
                retirement: retirement
            )
        ),
        AccessCase(access: .unopenable, markers: .unreadable),
        AccessCase(access: .unreadable, markers: .unreadable),
    ]

    /// 驗證每一種開啟結果各自對應到推斷主要來源用的紀錄
    ///
    /// - Parameter accessCase: 開啟結果與預期的紀錄
    @Test(arguments: SharedLedgerAccessTests.accessCases)
    func markers_各種開啟結果_對應到推斷用的紀錄(accessCase: AccessCase) {
        // Given
        let access = accessCase.access

        // When
        let markers = access.markers

        // Then
        #expect(markers == accessCase.markers)
    }
}

// MARK: - Nested Types

extension SharedLedgerAccessTests {

    /// 一種開啟結果與預期的紀錄
    struct AccessCase: Sendable {

        /// 開啟共用資料庫的結果
        let access: SharedLedgerAccess

        /// 預期用來推斷主要來源的紀錄
        let markers: SharedDatabaseMarkers
    }
}
