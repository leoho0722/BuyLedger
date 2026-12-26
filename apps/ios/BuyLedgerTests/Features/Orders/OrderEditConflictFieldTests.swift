//
//  OrderEditConflictFieldTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `OrderEditConflictField` 與 `OrderEditConflictValue` 的單元測試，涵蓋每個欄位的名稱與每一種內容
@MainActor
struct OrderEditConflictFieldTests {

    /// 驗證每個欄位各有不重複的識別碼，名稱和表單上的標題相同
    @Test("每個欄位都有自己的識別碼與名稱")
    func init_每個欄位_名稱和表單標題相同() {
        // Given
        let expectedTitles = [
            "客戶名稱",
            "訂單來源",
            "商品類別",
            "訂購日期",
            "狀態",
            "幣別",
            "付款方式",
            "對帳狀態",
            "客戶實付",
            "無卡折抵金額",
            "無卡補款金額",
            "開團",
            "收款狀態",
            "商品成本",
            "外國國內運費",
            "國際運費",
            "國內運費",
            "費用項目",
            "商品明細",
            "備註",
            "訂單照片",
        ]

        // When
        let fields = SharedPresentation.orderedit.OrderEditField.allCases.map {
            makeField($0, value: SharedPresentation.orderedit.OrderFieldValue.Text(text: "內容"))
        }

        // Then
        #expect(Set(fields.map(\.id)).count == expectedTitles.count)
        #expect(
            fields.map { AppLanguage.traditionalChinese.resolve($0.title) } == expectedTitles
        )
    }

    /// 驗證文字、金額、名稱、日期與狀態各自對映，幣別欄位的文字當成幣別代碼
    @Test("文字、金額、名稱、日期與狀態各自對映")
    func init_單一內容的欄位_逐一對映() {
        // Given
        let fields: [OrderEditConflictField] = [
            makeField(.NOTES, value: OrderFieldValue.Text(text: "備註")),
            makeField(.CURRENCY, value: OrderFieldValue.Text(text: "JPY")),
            makeField(.ITEM_COST, value: OrderFieldValue.Amount(value: "1234.5")),
            makeField(.CATEGORIES, value: OrderFieldValue.Names(names: ["美妝", "服飾"])),
            makeField(.DATE, value: OrderFieldValue.Timestamp(epochMillis: 1_700_000_000_500)),
            makeField(.STATUS, value: OrderFieldValue.Status(status: .SHIPPING)),
            makeField(.PAYMENT_RECEIPT_STATUS, value: OrderFieldValue.Receipt(status: .RECEIVED)),
        ]

        // When
        let values = fields.map(\.current)

        // Then
        #expect(
            values == [
                .text("備註"),
                .currencyCode("JPY"),
                .amount(.literal("1234.5")),
                .names(["美妝", "服飾"]),
                .date(Date(timeIntervalSince1970: 1_700_000_000.5)),
                .status(.shipping),
                .receiptStatus(.received),
            ]
        )
        #expect(fields.map(\.entered) == values)
    }

    /// 驗證商品、費用與照片整份對映，已存檔的照片帶訂單編號，新挑選的照片不帶
    @Test("商品、費用與照片整份對映")
    func init_整份清單的欄位_逐一對映() {
        // Given
        let number = SharedPresentation.orderedit.OrderEditNumber(text: "2.", value: "2")
        let items = OrderFieldValue.Items(items: [
            SharedPresentation.orderedit.OrderEditItem(
                id: "item-1",
                name: "面膜",
                quantity: number,
                unitPrice: number
            ),
        ])
        let fees = OrderFieldValue.Fees(fees: [
            SharedPresentation.orderedit.OrderEditFee(
                name: "平台手續費",
                calculation: .RATE,
                rateBase: .CHARGED_AMOUNT,
                value: number,
                origin: .ORDER_SOURCE
            ),
        ])
        let photos = OrderFieldValue.Photos(photos: [
            SharedPresentation.orderedit.OrderEditPhoto.Saved(
                id: "saved",
                sha256: "hash",
                byteCount: 10
            ),
            SharedPresentation.orderedit.OrderEditPhoto.Staged(id: "staged", path: "/tmp/new"),
        ])

        // When
        let values = [
            makeField(.ITEMS, value: items).current,
            makeField(.FEES, value: fees).current,
            makeField(.PHOTOS, value: photos).current,
        ]

        // Then
        #expect(
            values == [
                .items([OrderEditItem(id: "item-1", name: "面膜", quantity: 2, unitPrice: 2)]),
                .fees([OrderEditFee(name: "平台手續費", calculation: .rate, value: 2)]),
                .photos([
                    OrderEditPhoto(
                        id: "saved",
                        reference: OrderPhotoReference(savedPhotoHash: "hash", orderID: "A0001")
                    ),
                    OrderEditPhoto(
                        id: "staged",
                        reference: OrderPhotoReference(stagedPhotoPath: "/tmp/new")
                    ),
                ]),
            ]
        )
    }

    /// 驗證金額讀不懂時沒有值，紀錄帶欄位名稱
    @Test("金額讀不懂時沒有值並留下紀錄")
    func init_金額讀不懂_沒有值並留下紀錄() {
        // Given
        let faults = EventLog()
        let reader = SharedFieldReader(screenName: "測試", record: { faults.append($0) })

        // When
        let field = OrderEditConflictField(
            SharedPresentation.orderedit.OrderConflictField(
                field: .ITEM_COST,
                current: OrderFieldValue.Amount(value: "1,5"),
                entered: OrderFieldValue.Amount(value: "3")
            ),
            reader: reader,
            photoOrderID: nil
        )

        // Then
        #expect(field.current == .amount(nil))
        #expect(field.entered == .amount(3))
        #expect(faults.events.count == 1)
        #expect(faults.events.first?.contains("ITEM_COST") == true)
    }
}

// MARK: - Nested Types

private extension OrderEditConflictFieldTests {

    /// 共用模組的欄位內容
    typealias OrderFieldValue = SharedPresentation.orderedit.OrderFieldValue
}

// MARK: - Private Method

private extension OrderEditConflictFieldTests {

    /// 對映一個兩邊內容相同的衝突欄位
    ///
    /// - Parameters:
    ///   - field: 共用模組的欄位
    ///   - value: 目前的內容與輸入的內容
    /// - Returns: 對映後的欄位，照片屬於訂單 `A0001`
    func makeField(
        _ field: SharedPresentation.orderedit.OrderEditField,
        value: any SharedPresentation.orderedit.OrderFieldValue
    ) -> OrderEditConflictField {
        OrderEditConflictField(
            SharedPresentation.orderedit.OrderConflictField(
                field: field,
                current: value,
                entered: value
            ),
            reader: .failingOnUnreadable,
            photoOrderID: "A0001"
        )
    }
}
