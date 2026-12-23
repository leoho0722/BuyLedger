//
//  LegacyOrder+PhotoHashes.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

@testable import BuyLedger

// MARK: - Init

extension LegacyOrder {

    /// 由紀錄轉換，並依順序算出每張照片的雜湊
    ///
    /// - Parameter record: 讀得到照片的訂單紀錄
    init(includingPhotoHashes record: OrderRecord) {
        self.init(record)
        photoHashes = record.photos.map(\.sha256)
    }
}
