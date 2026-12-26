//
//  UnconfirmedSwitchRecordTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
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
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        let checksum = try await device.legacyChecksum()
        let launch = await device.launch(
            makeAssembly(on: device, isSwitchRecordWritten: isWritten)
        )
        let gate = launch.status.gate
        let recordedStore = device.state?.primaryStore

        // When
        let mode = await launch.perform(.resolveBlock(.retry, reason: .stateFileUnavailable))

        // Then
        #expect(
            gate == .blocked(
                LaunchBlock(
                    reason: .stateFileUnavailable,
                    legacyOrderCount: 1,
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
        #expect(launch.operations.coordinator.primaryStore == .shared)
        #expect(launch.operations.coordinator.permission == .shadow)
        #expect(device.state?.primaryStore == .shared)
        #expect(try await launch.sharedStatus().switchedAt == device.state?.switchedAt)
        #expect(try await launch.sharedChecksum() == checksum)
        #expect(try await device.legacyChecksum() == checksum)
        try await launch.terminate()
        try device.remove()
    }

    /// 驗證還原的紀錄不能確認時改為顯示狀態檔不能使用；重試後依檔案的內容填回 SwiftData，或回到原本的選擇
    ///
    /// - Parameter isWritten: 失敗之後檔案是否已經是新的內容
    /// - Throws: 建立裝置、讀寫任何一個資料庫或刪除目錄失敗時丟出錯誤
    @Test(arguments: [true, false])
    func perform_還原的紀錄不能確認_重試後依檔案的內容繼續(isWritten: Bool) async throws {
        // Given
        let device = try MigrationTestDevice(inserting: [MigrationTestDevice.makeOrderRecord()])
        try await device.launchAfterImport().terminate()
        try device.removeLegacyRecords(of: OrderRecord.self)
        let launch = await device.launch(
            makeAssembly(on: device, isSwitchRecordWritten: isWritten)
        )
        let reason = LaunchBlockReason.legacyStoreEmpty(canRestore: true)
        let firstReason = launch.blockReason
        _ = await launch.perform(.resolveBlock(.restoreFromSharedStore, reason: reason))
        let restoredReason = launch.blockReason

        // When
        _ = await launch.perform(.resolveBlock(.retry, reason: .stateFileUnavailable))

        // Then
        #expect(firstReason == reason)
        #expect(restoredReason == .stateFileUnavailable)
        #expect(launch.blockReason == (isWritten ? nil : reason))
        #expect(device.state?.primaryStore == (isWritten ? .shared : .swiftData))
        #expect(try device.legacyPhotos().keys.sorted() == (isWritten ? ["A0001"] : []))
        #expect(try await launch.sharedStatus().orderCount == 1)
        try await launch.terminate()
        try device.remove()
    }
}

// MARK: - Private Method

private extension UnconfirmedSwitchRecordTests {

    /// 建立隔天啟動、以共用資料庫為主的組裝，記下切換時不能確認狀態檔的內容
    ///
    /// - Parameters:
    ///   - device: 要啟動的裝置
    ///   - isSwitchRecordWritten: 失敗之後檔案是否已經是新的內容
    /// - Returns: 遷移的組裝
    func makeAssembly(
        on device: MigrationTestDevice,
        isSwitchRecordWritten: Bool
    ) -> MigrationAssembly {
        var assembly = device.makeAssembly(
            at: MigrationTestDevice.landingTime,
            buildPrimaryStore: .shared
        )
        assembly.makeStateStore = { directory, writerBuild in
            MigrationStateStoreTestSupport.makeStoreLosingSwitchRecord(
                in: directory,
                writerBuild: writerBuild,
                isWritten: isSwitchRecordWritten
            )
        }
        return assembly
    }
}
