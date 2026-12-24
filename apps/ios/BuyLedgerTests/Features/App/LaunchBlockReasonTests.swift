//
//  LaunchBlockReasonTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// `LaunchBlockReason` 顯示文字的單元測試：什麼時候提示安裝較新的版本，以及什麼時候說成舊資料
struct LaunchBlockReasonTests {

    // spectra-scenario: shadow-dual-write / The landing cannot be verified
    // spectra-scenario: primary-store-switch / A truncated database file
    /// 驗證寫不回去時提示可以安裝回較新的版本，共用資料庫不能使用時說明檔案都會保留，其他原因沒有補充
    ///
    /// - Parameter reason: 阻擋的原因
    @Test(arguments: LaunchBlockReason.testCases)
    func hint_每一種阻擋原因_只補充需要的說明(reason: LaunchBlockReason) {
        // Given
        let expectedKey: String? = switch reason {
        case .landingFailed:
            "launch.block.message.newerVersionHint"

        case .sharedUnavailable:
            "launch.block.message.filesKept"

        case .newerState, .stateFileUnavailable, .insufficientSpace, .legacyStoreEmpty:
            nil
        }

        // When
        let hintKey = reason.hint?.key

        // Then
        #expect(hintKey == expectedKey)
    }

    /// 驗證分不出新舊或已經更新過時，筆數的標籤與動作名稱都不說成舊資料
    ///
    /// - Parameters:
    ///   - reason: 阻擋的原因
    ///   - titleKey: 預期的筆數標籤
    ///   - actionKey: 預期的動作名稱
    @Test(
        arguments: [
            (
                .stateFileUnavailable,
                "launch.block.label.deviceOrders",
                "launch.block.button.continueWithDeviceData"
            ),
            (
                .landingFailed(.photosMissing(orderIDs: ["A0005"]), attemptCount: 1),
                "launch.block.label.deviceOrders",
                "launch.block.button.continueWithoutPhotos"
            ),
            (
                .landingFailed(.notEqual, attemptCount: 2),
                "launch.block.label.legacyOrders",
                "launch.block.button.continueWithLegacyData"
            ),
            (
                .sharedUnavailable(.damaged),
                "launch.block.label.legacyOrders",
                "launch.block.button.continueWithLegacyData"
            ),
        ] as [(LaunchBlockReason, String, String)]
    )
    func title_以這台裝置上的資料繼續_只在確定較舊時說成舊資料(
        reason: LaunchBlockReason,
        titleKey: String,
        actionKey: String
    ) {
        // When
        let ordersTitle = reason.legacyOrdersTitle
        let actionTitle = reason.title(of: .continueWithLegacyStore)

        // Then
        #expect(ordersTitle.key == titleKey)
        #expect(actionTitle.key == actionKey)
    }

    /// 驗證空間不足時不說成舊資料：選擇維持沒有訂單時，SwiftData 是主要來源
    @Test
    func legacyOrdersTitle_空間不足_不說成舊資料() {
        // Given
        let reason = LaunchBlockReason.insufficientSpace(requiredByteCount: 1_000)

        // When
        let title = reason.legacyOrdersTitle

        // Then
        #expect(title.key == "launch.block.label.deviceOrders")
    }
}
