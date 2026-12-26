//
//  SharedAdapterTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import Foundation

@testable import BuyLedger

// MARK: - Computed Properties

private extension SharedWriteRunner {

    /// 不處理讀不懂的結果，也沒有人等待寫入結束
    static var untracked: SharedWriteRunner {
        SharedWriteRunner(pendingWrites: PendingWorkCounter(), onUnreadableResult: {})
    }
}

// MARK: - Init

extension SharedOrderAdapter {

    /// 建立不處理讀不懂的寫入結果的轉接，測試只在意寫入本身時使用
    ///
    /// - Parameters:
    ///   - environment: 共用物件
    ///   - makeUUID: 產生照片暫存檔的檔名
    ///   - requestPhotoRepair: 收到補回照片的要求時執行的動作
    init(
        environment: KotlinReference<SharedEnvironment>,
        makeUUID: @escaping @Sendable () -> UUID,
        requestPhotoRepair: @escaping LedgerMirroring.RequestPhotoRepair = { _ in }
    ) {
        self.init(
            environment: environment,
            makeUUID: makeUUID,
            writeRunner: .untracked,
            requestPhotoRepair: requestPhotoRepair
        )
    }
}

extension SharedCampaignAdapter {

    /// 建立不處理讀不懂的寫入結果的轉接，測試只在意寫入本身時使用
    ///
    /// - Parameter environment: 共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(environment: environment, writeRunner: .untracked)
    }
}

extension SharedLookupAdapter {

    /// 建立不處理讀不懂的寫入結果的轉接，測試只在意寫入本身時使用
    ///
    /// - Parameter environment: 共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.init(environment: environment, writeRunner: .untracked)
    }
}
