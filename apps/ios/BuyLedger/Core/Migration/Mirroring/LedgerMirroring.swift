//
//  LedgerMirroring.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import ComposableArchitecture

/// 三個資料庫 Service 依主要來源讀寫，並確認另一個資料庫相同時共用的部分
struct LedgerMirroring: Sendable {

    // MARK: - Properties

    /// 記住主要來源與寫入的序號
    let coordinator: LedgerWriteCoordinator

    /// 要求比對兩個資料庫，立刻返回
    let requestComparison: @Sendable () -> Void

    /// 讀不出一筆訂單的照片時，要求由另一個資料庫補回
    let requestPhotoRepair: RequestPhotoRepair
}

// MARK: - Nested Types

extension LedgerMirroring {

    /// 要求讀過照片內容再比對一次，兩邊都沒有的照片已經記下，不用再要求
    typealias RequestPhotoRepair = @Sendable (_ orderID: LedgerOrder.ID) async -> Void
}

// MARK: - Computed Properties

extension LedgerMirroring {

    /// 寫入共用資料庫的方式，協調者的 `waitUntilIdle()` 會等這些寫入結束
    var writeRunner: SharedWriteRunner {
        SharedWriteRunner(
            pendingWrites: coordinator.pendingWrites,
            onUnreadableResult: confirmUnreadableWrite
        )
    }
}

// MARK: - Internal Method

extension LedgerMirroring {

    /// 共用資料庫已經寫入，卻讀不懂結果時，要求確認兩邊相同
    ///
    /// 先記下兩邊可能不同再要求比對，App 在比對之前終止時，下次啟動才看得出來要對齊
    func confirmUnreadableWrite() async {
        await coordinator.markUnverified()
        requestComparison()
    }
}

// MARK: - DependencyKey

/// `LedgerMirroring` 的依賴；需要狀態檔與共用容器，沒有合理的預設值，由 App 啟動時注入
enum LedgerMirroringKey: DependencyKey {

    /// 沒有注入時為 `nil`：三個資料庫 Service 會中止 App，幣別快取改用 SwiftData 的那一份
    static var liveValue: LedgerMirroring? { nil }
}

// MARK: - DependencyValues

extension DependencyValues {

    /// 依主要來源讀寫，並確認另一個資料庫相同的方式；沒有注入時的行為見 `LedgerMirroringKey`
    var ledgerMirroring: LedgerMirroring? {
        get { self[LedgerMirroringKey.self] }
        set { self[LedgerMirroringKey.self] = newValue }
    }
}
