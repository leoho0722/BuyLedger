//
//  OrderEditConflictValue.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel
import BuyLedgerSharedPresentation
import Foundation

/// 衝突畫面上一個欄位的內容
enum OrderEditConflictValue: Equatable, Sendable {

    /// 使用者輸入或選擇的文字
    ///
    /// - Parameter text: 原文
    case text(String)

    /// 幣別
    ///
    /// - Parameter code: 幣別代碼
    case currencyCode(String)

    /// 新台幣金額
    ///
    /// - Parameter amount: 金額；讀不懂時為 `nil`
    case amount(Decimal?)

    /// 類別或開團的名稱
    ///
    /// - Parameter names: 名稱，順序和訂單相同
    case names([String])

    /// 訂購日期
    ///
    /// - Parameter date: 日期與時間
    case date(Date)

    /// 訂單狀態
    ///
    /// - Parameter status: 訂單狀態
    case status(OrderStatus)

    /// 收款狀態
    ///
    /// - Parameter status: 收款狀態
    case receiptStatus(PaymentReceiptStatus)

    /// 商品明細
    ///
    /// - Parameter items: 全部明細
    case items([OrderEditItem])

    /// 費用
    ///
    /// - Parameter fees: 全部費用
    case fees([OrderEditFee])

    /// 照片
    ///
    /// - Parameter photos: 全部照片
    case photos([OrderEditPhoto])
}

// MARK: - Init

extension OrderEditConflictValue {

    /// 由共用模組的欄位內容建立
    ///
    /// - Parameters:
    ///   - value: 共用模組的欄位內容
    ///   - field: 內容所屬的欄位；幣別以文字交出，要靠它分辨
    ///   - reader: 讀取以字串交出的數值
    ///   - photoOrderID: 已存檔的照片所屬的訂單編號
    @MainActor
    init(
        _ value: any SharedPresentation.orderedit.OrderFieldValue,
        field: SharedPresentation.orderedit.OrderEditField,
        reader: SharedFieldReader,
        photoOrderID: String?
    ) {
        switch value.sealedType() {
        case .text(let text):
            self = field == .CURRENCY ? .currencyCode(text.value.text) : .text(text.value.text)

        case .amount(let amount):
            self = .amount(reader.decimal(amount.value.value, field: field.description))

        case .names(let names):
            self = .names(names.value.names)

        case .timestamp(let timestamp):
            self = .date(EpochMilliseconds(timestamp.value.epochMillis).date)

        case .status(let status):
            self = .status(OrderStatus(status.value.status))

        case .receipt(let receipt):
            self = .receiptStatus(PaymentReceiptStatus(receipt.value.status))

        case .items(let items):
            self = .items(items.value.items.map { OrderEditItem($0, reader: reader) })

        case .fees(let fees):
            self = .fees(fees.value.fees.map { OrderEditFee($0, reader: reader) })

        case .photos(let photos):
            self = .photos(photos.value.photos.map { OrderEditPhoto($0, orderID: photoOrderID) })
        }
    }
}
