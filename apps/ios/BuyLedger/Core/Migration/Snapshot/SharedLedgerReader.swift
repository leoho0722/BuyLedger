//
//  SharedLedgerReader.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedData

/// 讀出共用資料庫的帳本，並找出遺失或毀損的照片
struct SharedLedgerReader: Sendable {

    // MARK: - Properties

    /// 取快照、計算雜湊與檢查照片
    let inspector: KotlinReference<SharedData.LedgerInspector>
}

// MARK: - Nested Types

extension SharedLedgerReader {

    /// 遺失或毀損的一張照片
    struct DamagedPhoto: Equatable, Sendable {

        /// 使用這張照片的訂單編號
        let orderID: LedgerDifference.Key

        /// 照片應有的 SHA-256
        let sha256: String
    }

    /// 檢查照片檔的方式
    enum PhotoCheck: Sendable {

        /// 只比對檔案大小
        case size

        /// 讀過每張照片的內容
        case content

        /// 共用模組的對應值
        var sharedCheck: SharedData.checksum.PhotoCheck {
            switch self {
            case .size:
                .SIZE

            case .content:
                .CONTENT
            }
        }
    }
}

// MARK: - Internal Method

extension SharedLedgerReader {

    /// 一次讀出整份帳本，不含照片的內容
    ///
    /// - Returns: 帳本的快照
    /// - Throws: 讀取失敗時丟出 `SharedLedgerError`
    func takeSnapshot() async throws(
        SharedLedgerError
    ) -> KotlinReference<SharedData.LedgerSnapshot> {
        let result = try await SharedLedgerError.mapCall {
            try await inspector.object.takeSnapshot()
        }
        switch result.sealedType() {
        case .loaded(let result):
            return KotlinReference(result.value.snapshot)

        case .failed(let result):
            throw SharedLedgerError(result.value.failure)
        }
    }

    /// 計算逐筆雜湊與金額合計；毀損的照片不影響結果
    ///
    /// - Parameter snapshot: 帳本的快照
    /// - Returns: 計算的結果
    /// - Throws: 所在的工作被取消時丟出 `SharedLedgerError`
    func makeReport(
        of snapshot: KotlinReference<SharedData.LedgerSnapshot>
    ) async throws(SharedLedgerError) -> KotlinReference<SharedData.RawDatasetReport> {
        // 帶入毀損的照片會讓那些訂單不在逐筆雜湊內，被當成共用資料庫沒有的訂單
        KotlinReference(
            try await SharedLedgerError.mapCall {
                try await inspector.object.report(snapshot: snapshot.object, damagedPhotos: [])
            }
        )
    }

    /// 找出快照引用的照片中遺失或毀損的
    ///
    /// - Parameters:
    ///   - snapshot: 帳本的快照
    ///   - check: 檢查照片檔的方式
    /// - Returns: 每筆訂單遺失或毀損的照片
    /// - Throws: 沒有檢查完時丟出 `SharedLedgerError`
    func damagedPhotos(
        in snapshot: KotlinReference<SharedData.LedgerSnapshot>,
        check: PhotoCheck
    ) async throws(SharedLedgerError) -> [DamagedPhoto] {
        let result = try await SharedLedgerError.mapCall {
            try await inspector.object.checkPhotos(
                snapshot: snapshot.object,
                check: check.sharedCheck
            )
        }
        switch result.sealedType() {
        case .checked(let result):
            return result.value.damagedPhotos.map { photo in
                DamagedPhoto(orderID: LedgerDifference.Key(photo.orderId), sha256: photo.sha256)
            }

        case .failed(let result):
            throw SharedLedgerError(result.value.failure)
        }
    }
}
