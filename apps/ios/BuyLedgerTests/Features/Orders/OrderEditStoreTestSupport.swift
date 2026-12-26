//
//  OrderEditStoreTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedData
import BuyLedgerSharedPresentation
import Foundation

@testable import BuyLedger

/// 使用訂單表單共用 Store 的測試共用的資料準備與等待
///
/// - Note: 等不到結果時不會返回，使用的 suite 要設時間上限
@MainActor
enum OrderEditStoreTestSupport {

}

// MARK: - Internal Method

extension OrderEditStoreTestSupport {

    /// 建立讀寫同一個共用資料庫的訂單 Service
    ///
    /// - Parameter environment: 共用物件
    /// - Returns: 訂單 Service
    static func makeOrderService(
        _ environment: KotlinReference<SharedEnvironment>
    ) -> OrderService {
        SharedOrderTestAccess(environment: environment, makeUUID: { UUID() }).service
    }

    /// 以真的共用 Store 開啟表單，等到可以編輯
    ///
    /// - Parameters:
    ///   - seed: 開啟表單的方式
    ///   - environment: 共用物件
    /// - Returns: 可以編輯的表單
    static func openForm(
        _ seed: any SharedPresentation.orderedit.OrderEditSeed,
        in environment: KotlinReference<SharedEnvironment>
    ) async -> OrderEditStoreFactory.Handle {
        let handle = OrderEditStoreFactory.live(environment: environment.object).make(seed)
        await handle.host.waitUntil { $0.phase == .editing }
        return handle
    }

    /// 填好新訂單的必填欄位：客戶、訂單來源與類別
    ///
    /// - Parameter host: 可以編輯的表單
    static func fillRequiredFields(of host: OrderEditStoreFactory.Host) {
        host.send(SharedPresentation.orderedit.OrderEditIntent.CustomerNameChanged(name: "陳美惠"))
        host.send(SharedPresentation.orderedit.OrderEditIntent.OrderSourceSelected(name: "IG"))
        host.send(SharedPresentation.orderedit.OrderEditIntent.CategorySelected(name: "美妝"))
    }

    /// 在共用模組的暫存目錄寫好一張照片，和挑選照片的結果相同
    ///
    /// - Parameters:
    ///   - id: 照片在表單裡的識別碼
    ///   - content: 照片的內容
    ///   - environment: 共用物件
    /// - Returns: 寫好的暫存檔
    /// - Throws: 寫不進暫存目錄時丟出檔案系統的錯誤
    static func makeStagedPhoto(
        id: String,
        content: Data,
        in environment: KotlinReference<SharedEnvironment>
    ) throws -> StagedPhoto {
        let fileName = StagedPhotoFileName(id: id, sha256: content.sha256)
        let url = photoStagingDirectory(of: environment).appending(path: fileName.text)
        try content.write(to: url)
        return StagedPhoto(id: id, path: url.path)
    }

    /// 取得共用模組放照片暫存檔的目錄
    ///
    /// - Parameter environment: 共用物件
    /// - Returns: 暫存目錄，資料庫開啟後就存在
    static func photoStagingDirectory(of environment: KotlinReference<SharedEnvironment>) -> URL {
        URL(
            filePath: environment.object.orderLedger().photoStagingDirectory,
            directoryHint: .isDirectory
        )
    }

    /// 取得共用模組放已存檔照片的目錄
    ///
    /// - Parameter environment: 共用物件
    /// - Returns: 照片目錄，暫存目錄直接放在它底下
    static func photosDirectory(of environment: KotlinReference<SharedEnvironment>) -> URL {
        photoStagingDirectory(of: environment).deletingLastPathComponent()
    }

    /// 建立已填好必填欄位、備註空白的訂單 `A0001`
    ///
    /// - Parameters:
    ///   - customerName: 客戶名稱
    ///   - categories: 商品類別
    ///   - chargedAmount: 客戶實付
    ///   - notes: 備註
    ///   - photos: 照片的內容
    /// - Returns: 寫入資料庫的訂單
    static func makeOrder(
        customerName: String = "陳美惠",
        categories: [String] = ["美妝"],
        chargedAmount: Decimal = 1_000,
        notes: String = "",
        photos: [Data] = []
    ) -> LedgerOrder {
        .fixture(
            id: "A0001",
            customer: LedgerCustomer(name: customerName, initials: "MH", tier: .regular),
            chargedAmount: chargedAmount,
            orderSource: "IG",
            categories: categories,
            paymentMethod: "轉帳",
            notes: notes,
            photos: photos
        )
    }
}
