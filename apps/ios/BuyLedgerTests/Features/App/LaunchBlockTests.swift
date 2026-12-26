//
//  LaunchBlockTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// `LaunchBlock` 的單元測試：SwiftData 也打不開時，可以選擇的動作與補充說明
struct LaunchBlockTests {

    // spectra-scenario: primary-store-switch / Neither store can be opened
    /// 驗證 SwiftData 打不開時，以它的資料繼續改為先復原它，並說明檔案都會保留
    ///
    /// - Parameter cause: 不能使用共用資料庫的原因
    @Test(arguments: SharedUnavailableCause.allCases)
    func resolutions_兩個資料庫都打不開_先復原SwiftData(cause: SharedUnavailableCause) {
        // Given
        let block = LaunchBlock(reason: .sharedUnavailable(cause), isLegacyStoreAvailable: false)

        // When
        let resolutions = block.resolutions

        // Then
        #expect(resolutions == [.retry, .recoverLegacyStore])
        #expect(block.hint?.key == "launch.block.message.bothUnavailable")
    }

    // spectra-scenario: shadow-dual-write / Neither the migration state file nor SwiftData can be used
    /// 驗證狀態檔不能用而 SwiftData 也打不開時只能重試：復原之後再繼續，會移開可能完好的共用資料庫
    @Test
    func resolutions_狀態檔不能用而SwiftData打不開_只能重試() {
        // Given
        let block = LaunchBlock(reason: .stateFileUnavailable, isLegacyStoreAvailable: false)

        // When
        let resolutions = block.resolutions

        // Then
        #expect(resolutions == [.retry])
        #expect(block.hint?.key == "launch.block.message.oneCopyUnavailable")
    }

    /// 驗證 SwiftData 正常時，每一種原因的動作與補充說明都由原因決定
    ///
    /// - Parameter reason: 阻擋的原因
    @Test(arguments: LaunchBlockReason.testCases)
    func resolutions_SwiftData正常_由原因決定(reason: LaunchBlockReason) {
        // Given
        let block = LaunchBlock(reason: reason)

        // When
        let resolutions = block.resolutions

        // Then
        #expect(resolutions == reason.resolutions)
        #expect(!resolutions.contains(.recoverLegacyStore))
        #expect(block.hint?.key == reason.hint?.key)
    }
}
