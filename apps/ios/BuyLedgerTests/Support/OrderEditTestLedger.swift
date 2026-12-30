//
//  OrderEditTestLedger.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/30.
//

import BuyLedgerShared
import BuyLedgerSharedData
import BuyLedgerSharedPresentation
import Foundation

@testable import BuyLedger

/// 使用訂單表單共用 Store 的測試讀寫的共用資料庫
///
/// - Note: 等不到結果時不會返回，使用的 suite 要設時間上限
struct OrderEditTestLedger {

    // MARK: - Properties

    /// 共用物件
    private let environment: KotlinReference<SharedEnvironment>

    // MARK: - Init

    /// 指定讀寫的對象
    ///
    /// - Parameter environment: 共用物件
    init(environment: KotlinReference<SharedEnvironment>) {
        self.environment = environment
    }
}

// MARK: - Computed Properties

extension OrderEditTestLedger {

    /// 共用模組放照片暫存檔的目錄，資料庫開啟後就存在
    var photoStagingDirectory: URL {
        URL(
            filePath: environment.object.photoStagingDirectory(),
            directoryHint: .isDirectory
        )
    }

    /// 共用模組放已存檔照片的目錄，暫存目錄直接放在它底下
    var photosDirectory: URL {
        photoStagingDirectory.deletingLastPathComponent()
    }
}

// MARK: - Internal Method

extension OrderEditTestLedger {

    /// 建立同一個共用資料庫的訂單讀寫
    ///
    /// - Returns: 訂單的讀寫
    func makeOrderAccess() -> SharedOrderTestAccess {
        SharedOrderTestAccess(environment: environment, makeUUID: { UUID() })
    }

    /// 以真的共用 Store 開啟表單，等到可以編輯
    ///
    /// - Parameter seed: 開啟表單的方式
    /// - Returns: 可以編輯的表單
    @MainActor
    func openForm(
        _ seed: any SharedPresentation.orderedit.OrderEditSeed
    ) async -> OrderEditStoreFactory.Handle {
        let handle = OrderEditStoreFactory.live(environment: environment).make(seed)
        await handle.host.waitUntil { $0.phase == .editing }
        return handle
    }

    /// 在共用模組的暫存目錄寫好一張照片，和挑選照片的結果相同
    ///
    /// - Parameters:
    ///   - id: 照片在表單裡的識別碼
    ///   - content: 照片的內容
    /// - Returns: 寫好的暫存檔
    /// - Throws: 寫不進暫存目錄時丟出檔案系統的錯誤
    func makeStagedPhoto(id: String, content: Data) throws -> StagedPhoto {
        let fileName = StagedPhotoFileName(id: id, sha256: content.sha256)
        let url = photoStagingDirectory.appending(path: fileName.text)
        try content.write(to: url)
        return StagedPhoto(id: id, path: url.path)
    }
}
