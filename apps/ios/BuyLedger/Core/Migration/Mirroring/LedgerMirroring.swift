//
//  LedgerMirroring.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

/// 三個資料庫 Service 寫入共用資料庫，並確認 SwiftData 相同時共用的部分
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
