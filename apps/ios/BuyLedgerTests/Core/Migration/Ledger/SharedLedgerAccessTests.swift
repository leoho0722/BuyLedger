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

    /// 各種開啟結果，以及由它判斷出的狀況
    private static let accessCases: [AccessCase] = [
        AccessCase(access: .notOpened, isOpen: false, isBroken: false, markers: .unreadable),
        AccessCase(access: .missing, isOpen: false, isBroken: false, markers: .missing),
        AccessCase(access: .newerSchema, isOpen: false, isBroken: true, markers: .unreadable),
        AccessCase(
            access: .readable(
                SharedLedgerStatus(
                    importCompletedAt: nil,
                    lastImportOutcome: nil,
                    consecutiveImportFailures: 0,
                    switchedAt: EpochMilliseconds(1_000),
                    landedAt: EpochMilliseconds(2_000),
                    recordCounts: [:],
                    issues: []
                )
            ),
            isOpen: true,
            isBroken: false,
            markers: .readable(
                switchedAt: EpochMilliseconds(1_000),
                landedAt: EpochMilliseconds(2_000)
            )
        ),
        AccessCase(access: .unopenable, isOpen: false, isBroken: true, markers: .unreadable),
        AccessCase(access: .unreadable, isOpen: true, isBroken: true, markers: .unreadable),
    ]

    /// 驗證每一種開啟結果是否已開啟、是否不能使用，以及推斷主要來源用的紀錄
    ///
    /// - Parameter accessCase: 開啟結果與預期的判斷
    @Test(arguments: SharedLedgerAccessTests.accessCases)
    func markers_各種開啟結果_判斷是否開啟與能否使用(accessCase: AccessCase) {
        // Given
        let access = accessCase.access

        // When
        let markers = access.markers

        // Then
        #expect(markers == accessCase.markers)
        #expect(access.isOpen == accessCase.isOpen)
        #expect(access.isBroken == accessCase.isBroken)
    }
}

// MARK: - Nested Types

extension SharedLedgerAccessTests {

    /// 一種開啟結果與預期的判斷
    struct AccessCase: Sendable {

        /// 開啟共用資料庫的結果
        let access: SharedLedgerAccess

        /// 預期是否已經開啟
        let isOpen: Bool

        /// 預期是否不能使用
        let isBroken: Bool

        /// 預期用來推斷主要來源的紀錄
        let markers: SharedDatabaseMarkers
    }
}
