//
//  SharedLedgerStatusTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import Testing

@testable import BuyLedger

/// `SharedLedgerStatus` 由共用模組的狀態轉換的單元測試
struct SharedLedgerStatusTests {

    // MARK: - Properties

    /// 遷移測試共用的時間與 App 版本
    private let values = MigrationTestValues()

    /// 驗證切換、改回與退役的時間各自對應到自己的欄位
    ///
    /// - Throws: 建立裝置、讀寫共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func init_記錄過切換改回與退役_時間對應到各自的欄位() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [OrderRecord.fixture()])
        try await device.importLegacyStore()
        let metaValues = [
            "primarySwitchedAt": "2000",
            "landedAt": "3000",
            "writeBackStoppedAt": "5000",
            "legacyStoreRetiredAt": "6000",
            "legacyDataThrough": "4000",
        ]
        for (key, value) in metaValues {
            try device.setSharedMeta(key, to: value)
        }

        // When
        let status = try await readStatus(on: device)

        // Then
        #expect(status.switchedAt == EpochMilliseconds(2_000))
        #expect(status.landedAt == EpochMilliseconds(3_000))
        #expect(
            status.retirement == LegacyStoreRetirement(
                writeBackStoppedAt: EpochMilliseconds(5_000),
                retiredAt: EpochMilliseconds(6_000),
                dataThrough: EpochMilliseconds(4_000)
            )
        )
        try device.remove()
    }

    /// 驗證三種完成標記有任何一種就算已經填入資料；匯入過之後，之前沒有 SwiftData 的紀錄不再算數
    ///
    /// - Parameter example: 完成標記與預期的判斷
    /// - Throws: 建立裝置、讀寫共用資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: MarkerExample.all)
    func isFilled_各種完成標記_有任何一種就算填入資料(example: MarkerExample) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [OrderRecord.fixture()])
        try await device.importLegacyStore()
        for (key, value) in example.changes {
            try device.setSharedMeta(key, to: value)
        }

        // When
        let status = try await readStatus(on: device)

        // Then
        #expect(status.isFilled == example.isFilled)
        #expect(status.isLegacyStoreAbsent == example.isLegacyStoreAbsent)
        #expect((status.startedEmptyAt != nil) == example.isStartedEmpty)
        try device.remove()
    }

    /// 驗證之前的版本最後一次比對相同的時間與沒有完成的寫回各自對應到自己的欄位
    ///
    /// - Throws: 建立裝置、讀寫共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func init_之前的版本留下比對與寫回的紀錄_內容對應到各自的欄位() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [OrderRecord.fixture()])
        try await device.importLegacyStore()
        let matchedAt = EpochMilliseconds(values.nextDayTime)
        try device.setSharedMeta("shadowLastCheckAt", to: String(matchedAt.value))
        try device.setSharedMeta("shadowLastCheckResult", to: "matched")
        try device.setSharedMeta("landingBackupName", to: "landing-1")

        // When
        let status = try await readStatus(on: device)

        // Then
        #expect(status.lastMatchedAt == matchedAt)
        #expect(status.unfinishedLanding?.backupName == "landing-1")
        try device.remove()
    }

    /// 驗證只匯入過時沒有退役與沒有完成的寫回，匯入完成的時間就是兩邊上次相同的時間
    ///
    /// - Throws: 建立裝置、讀取共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func init_只匯入過_沒有退役的紀錄() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [OrderRecord.fixture()])
        try await device.importLegacyStore()

        // When
        let status = try await readStatus(on: device)

        // Then
        #expect(status.importCompletedAt == EpochMilliseconds(values.launchTime))
        #expect(status.lastMatchedAt == status.importCompletedAt)
        #expect(status.retirement == nil)
        #expect(status.unfinishedLanding == nil)
        #expect(status.switchedAt == nil)
        #expect(status.orderCount == 1)
        try device.remove()
    }

    /// 驗證匯入時的筆數每一種紀錄各自對應，和帳本目前的筆數分開；讀不懂時只有它是 `nil`
    ///
    /// - Throws: 建立裝置、讀寫共用資料庫或刪除目錄失敗時丟出錯誤
    @Test
    func init_記錄過匯入時的筆數_對應到各自的紀錄種類() async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [OrderRecord.fixture()])
        try await device.importLegacyStore()
        let expected = Dictionary(
            uniqueKeysWithValues: DatasetEntity.allCases.enumerated().map { ($1, $0 + 2) }
        )
        let entries = expected.map { "\"\($0.key.rawValue)\":\($0.value)" }

        // When
        try device.setSharedMeta("importEntityCounts", to: "{\(entries.joined(separator: ","))}")
        let status = try await readStatus(on: device)
        try device.setSharedMeta("importEntityCounts", to: "unknown")
        let unreadableStatus = try await readStatus(on: device)

        // Then
        #expect(status.importedRecordCounts == expected)
        #expect(status.orderCount == 1)
        #expect(unreadableStatus.importedRecordCounts == nil)
        #expect(unreadableStatus.importCompletedAt == status.importCompletedAt)
        try device.remove()
    }
}

// MARK: - Nested Types

extension SharedLedgerStatusTests {

    /// 共用資料庫記下的完成標記
    struct MarkerExample: CustomTestStringConvertible, Sendable {

        /// 所有要驗證的完成標記
        static let all: [MarkerExample] = [
            Self(
                testDescription: "沒有任何標記",
                changes: ["importCompletedAt": nil],
                isFilled: false
            ),
            Self(testDescription: "匯入完成", changes: [:], isFilled: true),
            Self(
                testDescription: "新安裝，裝置上沒有 SwiftData",
                changes: ["importCompletedAt": nil, "legacyStoreAbsent": "2000"],
                isFilled: true,
                isLegacyStoreAbsent: true
            ),
            Self(
                testDescription: "使用者選擇以空白帳本開始",
                changes: ["importCompletedAt": nil, "startedEmptyAt": "2000"],
                isFilled: true,
                isStartedEmpty: true
            ),
            Self(
                testDescription: "新安裝之後又匯入過",
                changes: ["legacyStoreAbsent": "2000"],
                isFilled: true
            ),
        ]

        /// 顯示在測試結果裡的情境名稱
        let testDescription: String

        /// 在匯入完成的資料庫上要改變的欄位，`nil` 代表刪除
        let changes: [String: String?]

        /// 預期是否算填入資料
        let isFilled: Bool

        /// 預期是否當成裝置上沒有 SwiftData
        var isLegacyStoreAbsent = false

        /// 預期是否記下以空白帳本開始
        var isStartedEmpty = false
    }
}

// MARK: - Private Method

private extension SharedLedgerStatusTests {

    /// 開啟共用資料庫，讀出遷移狀態後關閉
    ///
    /// - Parameter device: 已經匯入的裝置
    /// - Returns: 遷移狀態
    /// - Throws: 讀不出來時由 `#require` 丟出，關閉失敗時丟出錯誤
    func readStatus(on device: MigrationTestDevice) async throws -> SharedLedgerStatus {
        let ledger = device.makeAssembly().makeOperations().ledger
        let status = try #require(await ledger.open().status)
        try await ledger.environment.object.close()
        return status
    }
}
