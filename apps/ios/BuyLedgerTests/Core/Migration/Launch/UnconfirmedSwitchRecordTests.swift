//
//  UnconfirmedSwitchRecordTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Synchronization
import Testing

@testable import BuyLedger

/// 狀態檔記下切換時存不進儲存裝置、也不能還原的單元測試：先阻擋，重試時以檔案實際的內容為準
struct UnconfirmedSwitchRecordTests {

    // spectra-scenario: primary-store-switch / The switch record cannot be confirmed
    /// 驗證切換的紀錄不能確認時不顯示主內容；重試後依檔案的內容使用已經記下的切換，或再切換一次
    ///
    /// - Parameter isWritten: 失敗之後檔案是否已經是新的內容
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [true, false])
    func perform_切換的紀錄不能確認_重試後依檔案的內容繼續(isWritten: Bool) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [OrderRecord.fixture()])
        try await device.importLegacyStore()
        let checksum = try await device.legacyChecksum()
        let launch = await device.launch(
            makeAssembly(on: device, isSwitchRecordWritten: isWritten)
        )
        let gate = launch.status.gate
        let recordedStore = device.state?.primaryStore
        let unreadableReason = LaunchBlockReason.stateFileUnreadable(canRebuildFromLedger: false)

        // When
        let mode = await launch.perform(.resolveBlock(.retry, reason: unreadableReason))

        // Then
        #expect(
            gate == .blocked(
                LaunchBlock(
                    reason: unreadableReason,
                    legacyStore: .pending(orderCount: 1),
                    sharedOrderCount: 1
                )
            )
        )
        #expect(recordedStore == (isWritten ? .shared : .swiftData))
        #expect(launch.status.gate == .ready)
        #expect(mode == .sharedPrimary)
        #expect(
            device.switchSummaries.map(\.outcomeCode)
                == (isWritten ? ["stateFileNotWritten"] : ["stateFileNotWritten", "switched"])
        )
        #expect(device.state?.primaryStore == .shared)
        #expect(try await launch.sharedStatus().switchedAt == device.state?.switchedAt)
        #expect(try await launch.sharedChecksum() == checksum)
        #expect(try await device.legacyChecksum() == checksum)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證還原的紀錄不能確認時改為顯示狀態檔讀不到；重試後依檔案的內容使用共用資料庫，或回到原本的選擇
    ///
    /// - Parameter isWritten: 失敗之後檔案是否已經是新的內容
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [true, false])
    func perform_還原的紀錄不能確認_重試後依檔案的內容繼續(isWritten: Bool) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [OrderRecord.fixture()])
        try await device.importLegacyStore()
        try device.removeLegacyRecords(of: OrderRecord.self)
        let launch = await device.launch(
            makeAssembly(on: device, isSwitchRecordWritten: isWritten)
        )
        let reason = LaunchBlockReason.legacyStoreEmpty(canRestore: true)
        let firstReason = launch.blockReason
        _ = await launch.perform(.resolveBlock(.restoreFromSharedLedger, reason: reason))
        let restoredReason = launch.blockReason
        let unreadableReason = LaunchBlockReason.stateFileUnreadable(canRebuildFromLedger: false)

        // When
        _ = await launch.perform(.resolveBlock(.retry, reason: unreadableReason))

        // Then
        #expect(firstReason == reason)
        #expect(restoredReason == unreadableReason)
        #expect(launch.blockReason == (isWritten ? nil : reason))
        #expect(device.state?.primaryStore == (isWritten ? .shared : .swiftData))
        #expect(device.state?.isLegacyStoreRetired == isWritten)
        #expect(try device.legacyPhotos().isEmpty)
        #expect(try await launch.sharedStatus().orderCount == 1)
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Nested Types

private extension UnconfirmedSwitchRecordTests {

    /// 記下切換時存不進儲存裝置，接著也不能還原的進度
    enum SwitchRecordFailure {

        /// 還沒記下切換
        case pending

        /// 已經寫檔，還沒確實存到儲存裝置
        case written

        /// 沒有存到儲存裝置，等著還原
        case notSynchronized

        /// 還原也失敗，之後恢復正常
        case finished
    }
}

// MARK: - Private Method

private extension UnconfirmedSwitchRecordTests {

    /// 建立隔天啟動的組裝，記下切換時不能確認狀態檔的內容
    ///
    /// - Parameters:
    ///   - device: 要啟動的裝置
    ///   - isSwitchRecordWritten: 失敗之後檔案是否已經是新的內容
    /// - Returns: 遷移的組裝
    func makeAssembly(
        on device: MigrationTestDevice,
        isSwitchRecordWritten: Bool
    ) -> MigrationAssembly {
        var assembly = device.makeAssembly(at: MigrationTestValues().nextDayTime)
        assembly.makeStateStore = { directory, writerBuild in
            makeStoreLosingSwitchRecord(
                in: directory,
                writerBuild: writerBuild,
                isWritten: isSwitchRecordWritten
            )
        }
        return assembly
    }

    /// 建立記下切換時存不進儲存裝置、也不能還原的儲存，之後的寫檔恢復正常
    ///
    /// - Parameters:
    ///   - directory: 放狀態檔與序號檔的目錄
    ///   - writerBuild: 目前 App 的組建版號
    ///   - isWritten: 失敗之後檔案是否已經是新的內容
    /// - Returns: 讀取過該目錄的儲存
    func makeStoreLosingSwitchRecord(
        in directory: URL,
        writerBuild: String,
        isWritten: Bool
    ) -> MigrationStateStore {
        let failure = Mutex(SwitchRecordFailure.pending)
        let stateFileURL = MigrationStateTestDirectory(url: directory).stateFileURL
        return MigrationStateStore(
            directory: directory,
            writerBuild: writerBuild,
            writeFile: { data, url in
                let isSwitchRecord = url == stateFileURL
                    && String(decoding: data, as: UTF8.self).contains(#""primaryStore":"shared""#)
                let isSkipped = try failure.withLock { failure -> Bool in
                    switch failure {
                    case .pending where isSwitchRecord:
                        failure = .written
                        return !isWritten

                    case .notSynchronized where url == stateFileURL:
                        failure = .finished
                        throw MigrationStateStoreTestSupport.WriteError.notWritten

                    case .pending, .written, .notSynchronized, .finished:
                        return false
                    }
                }
                if !isSkipped {
                    try data.write(to: url, options: .atomic)
                }
            },
            synchronize: { _ in
                try failure.withLock { failure in
                    guard failure == .written else {
                        return
                    }
                    failure = .notSynchronized
                    throw MigrationStateStoreTestSupport.WriteError.notWritten
                }
            }
        )
    }
}
