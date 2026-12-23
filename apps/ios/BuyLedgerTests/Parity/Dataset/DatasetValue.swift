//
//  DatasetValue.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation

@testable import BuyLedger

/// 資料集內的一個值，寫成沒有多餘空白的 JSON
///
/// - Note: 不用 `JSONEncoder`：它跳脫的字元和共用模組不同，兩邊的 checksum 會不一致
enum DatasetValue {

    /// 布林值
    ///
    /// - Parameter value: 布林值
    case bool(Bool)

    /// 依固定順序寫出的欄位
    ///
    /// - Parameter fields: 欄位
    case fields(KeyValuePairs<String, DatasetValue>)

    /// 整數
    ///
    /// - Parameter value: 整數
    case integer(Int64)

    /// 清單，保留原本的順序
    ///
    /// - Parameter elements: 清單的元素
    case list([DatasetValue])

    /// 沒有值
    case null

    /// 字串
    ///
    /// - Parameter text: 字串內容
    case string(String)

    // MARK: - Init

    /// 訂單的一個商品；不含識別碼，因為 SwiftData 沒有保存它，每次讀出都不同
    ///
    /// - Parameter item: 商品
    init(_ item: LedgerOrderItem) {
        self = .fields([
            "name": .string(item.name),
            "quantity": .integer(Int64(item.quantity)),
            "unitPrice": .decimal(item.unitPrice),
        ])
    }

    /// 訂單的一筆費用
    ///
    /// - Parameter entry: 費用
    init(_ entry: PersistedFeeEntry) {
        self = .fields([
            "name": .string(entry.name),
            "calculation": .string(entry.calculation),
            "rateBase": .string(entry.rateBase),
            "rounding": .string(entry.rounding),
            "value": .decimal(entry.value),
            "origin": .string(entry.origin),
        ])
    }

    /// 訂單來源或付款方式組合的一筆費用
    ///
    /// - Parameter fee: 費用
    init(_ fee: PersistedFeeItemValue) {
        self = .fields([
            "feeItemName": .string(fee.feeItemName),
            "value": .decimal(fee.value),
        ])
    }

    /// 訂單來源接受的一個付款方式
    ///
    /// - Parameter method: 付款方式與它的費用
    init(_ method: PersistedAcceptedPaymentMethod) {
        self = .fields([
            "paymentMethodName": .string(method.paymentMethodName),
            "fees": .list(method.fees.map { DatasetValue($0) }),
        ])
    }
}

// MARK: - Computed Properties

extension DatasetValue {

    /// JSON 內容
    var json: String {
        switch self {
        case .bool(let value):
            return value ? "true" : "false"

        case .fields(let fields):
            let members = fields.map { "\(quoted($0.key)):\($0.value.json)" }
            return "{\(members.joined(separator: ","))}"

        case .integer(let value):
            return String(value)

        case .list(let elements):
            return "[\(elements.map(\.json).joined(separator: ","))]"

        case .null:
            return "null"

        case .string(let text):
            return quoted(text)
        }
    }
}

// MARK: - Internal Method

extension DatasetValue {

    /// 金額、費率或比例，寫成正規化十進位字串
    ///
    /// - Parameter value: 數值
    /// - Returns: 字串值
    static func decimal(_ value: Decimal) -> DatasetValue {
        .string(CanonicalDecimal(value).text)
    }

    /// 時間，寫成整數毫秒，不滿一毫秒的部分向下捨去
    ///
    /// - Parameter date: 時間；沒有值時寫 `null`
    /// - Returns: 整數值
    static func instant(_ date: Date?) -> DatasetValue {
        date.map { .integer(EpochMilliseconds($0).value) } ?? .null
    }

    /// 字串的清單
    ///
    /// - Parameter texts: 字串
    /// - Returns: 清單值
    static func strings(_ texts: [String]) -> DatasetValue {
        .list(texts.map(DatasetValue.string))
    }
}

// MARK: - Private Method

private extension DatasetValue {

    /// 加上引號，只跳脫引號、反斜線與 U+0000 到 U+001F，其餘照原樣
    ///
    /// - Parameter text: 字串內容
    /// - Returns: JSON 字串
    func quoted(_ text: String) -> String {
        var result = "\""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\"", "\\":
                result += "\\"
                result.unicodeScalars.append(scalar)

            case "\u{0}"..."\u{1F}":
                result += String(format: "\\u%04x", scalar.value)

            default:
                result.unicodeScalars.append(scalar)
            }
        }
        return result + "\""
    }
}
