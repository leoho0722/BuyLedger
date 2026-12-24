//
//  PersistedValueShapeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/15.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// 落盤記錄內嵌值型別的形狀測試，鎖住編碼鍵、儲存屬性、raw value 與幣別代碼，含費用快照的持久層 struct 與費用列舉
struct PersistedValueShapeTests {

    // MARK: - Properties

    /// 持久化形狀改變時附在失敗訊息上的指引
    private let shapeChangedComment: Comment = "持久化形狀改變，見 `.claude/rules/ios-data-layer.md`"

    /// 驗證訂單項目編碼後只含名稱、數量與單價三個鍵，不寫出識別碼
    ///
    /// - Throws: 編碼失敗時丟出錯誤
    @Test
    func encode_固定識別碼與整數單價_只輸出名稱數量與單價() throws {
        // Given
        let item = LedgerOrderItem(
            id: UUID(0),
            name: "Tote",
            quantity: 2,
            unitPrice: 1200
        )
        let expectedJSON = #"{"name":"Tote","quantity":2,"unitPrice":1200}"#
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys

        // When
        let data = try encoder.encode(item)
        let json = String(decoding: data, as: UTF8.self)

        // Then
        #expect(json == expectedJSON, shapeChangedComment)
    }

    /// 驗證缺少識別碼的 JSON 可解碼成訂單項目，且名稱、數量與單價相同
    ///
    /// - Throws: 資料缺少名稱、數量或單價而無法解碼時丟出錯誤
    @Test
    func decode_缺少識別碼的資料_還原名稱數量與單價() throws {
        // Given
        let data = Data(#"{"name":"Tote","quantity":2,"unitPrice":1200}"#.utf8)

        // When
        let item = try JSONDecoder().decode(LedgerOrderItem.self, from: data)

        // Then
        #expect(item.name == "Tote", shapeChangedComment)
        #expect(item.quantity == 2, shapeChangedComment)
        #expect(item.unitPrice == 1200, shapeChangedComment)
    }

    /// 驗證訂單項目的儲存屬性依宣告順序為識別碼、名稱、數量與單價，型別分別為 UUID、文字、整數與十進位數
    @Test
    func storedProperties_訂單項目_依宣告順序為識別碼名稱數量與單價() {
        // Given
        let item = LedgerOrderItem(
            id: UUID(0),
            name: "Tote",
            quantity: 2,
            unitPrice: 1200
        )
        // Apple 平台上 `Decimal` 的執行期型別名稱是 `NSDecimal`
        let expectedProperties = [
            "id: UUID",
            "name: String",
            "quantity: Int",
            "unitPrice: NSDecimal",
        ]

        // When
        let properties = Mirror(reflecting: item).children
            .map { "\($0.label ?? ""): \(type(of: $0.value))" }

        // Then
        #expect(properties == expectedProperties, shapeChangedComment)
    }

    /// 驗證客戶編碼後的鍵只有縮寫、名稱與分級
    ///
    /// - Throws: 編碼失敗或輸出不是 JSON 物件時丟出錯誤
    @Test
    func encode_客戶_只輸出縮寫名稱與分級三個鍵() throws {
        // Given
        let customer = LedgerCustomer(name: "Mika", initials: "MK", tier: .vip)

        // When
        let data = try JSONEncoder().encode(customer)
        let object = try JSONSerialization.jsonObject(with: data)
        let json = try #require(object as? [String: Any])

        // Then
        #expect(Set(json.keys) == ["initials", "name", "tier"], shapeChangedComment)
    }

    /// 驗證客戶的儲存屬性依宣告順序為名稱、縮寫與分級，型別分別為文字、文字與客戶分級
    @Test
    func storedProperties_客戶_依宣告順序為名稱縮寫與分級() {
        // Given
        let customer = LedgerCustomer(name: "Mika", initials: "MK", tier: .vip)
        let expectedProperties = ["name: String", "initials: String", "tier: CustomerTier"]

        // When
        let properties = Mirror(reflecting: customer).children
            .map { "\($0.label ?? ""): \(type(of: $0.value))" }

        // Then
        #expect(properties == expectedProperties, shapeChangedComment)
    }

    /// 驗證訂單狀態每個狀態值的 raw value 集合與落盤字面值相同
    @Test
    func rawValue_訂單狀態_等於落盤字面值集合() {
        // Given
        let expectedRawValues: Set<String> = [
            "quoting",
            "confirmed",
            "purchased",
            "shipping",
            "partiallyArrived",
            "arrived",
            "delivered",
            "pickedUp",
            "cancelled",
            "merged",
        ]

        // When
        let rawValues = Set(OrderStatus.allCases.map(\.rawValue))

        // Then
        #expect(rawValues == expectedRawValues, shapeChangedComment)
    }

    /// 驗證開團狀態每個狀態值的 raw value 集合與落盤字面值相同
    @Test
    func rawValue_開團狀態_等於落盤字面值集合() {
        // Given
        let expectedRawValues: Set<String> = ["ongoing", "closed"]

        // When
        let rawValues = Set(CampaignStatus.allCases.map(\.rawValue))

        // Then
        #expect(rawValues == expectedRawValues, shapeChangedComment)
    }

    /// 驗證收款狀態每個狀態值的 raw value 集合與落盤字面值相同
    @Test
    func rawValue_收款狀態_等於落盤字面值集合() {
        // Given
        let expectedRawValues: Set<String> = ["pending", "received"]

        // When
        let rawValues = Set(PaymentReceiptStatus.allCases.map(\.rawValue))

        // Then
        #expect(rawValues == expectedRawValues, shapeChangedComment)
    }

    /// 驗證客戶分級的 raw value 與落盤字面值相同
    ///
    /// - Parameter tier: 要驗證的客戶分級
    /// - Note: 分級無法列舉：新增分級時 `switch` 會無法編譯，補上後也要加進 `arguments` 清單才會被執行
    @Test(arguments: [CustomerTier.new, .regular, .vip])
    func rawValue_客戶分級_等於落盤字面值(tier: CustomerTier) {
        // Given
        let expectedRawValue: String
        switch tier {
        case .new:
            expectedRawValue = "new"

        case .regular:
            expectedRawValue = "regular"

        case .vip:
            expectedRawValue = "vip"
        }

        // When
        let rawValue = tier.rawValue

        // Then
        #expect(rawValue == expectedRawValue, shapeChangedComment)
    }

    // spectra-scenario: primary-store-switch / A new persisted enumeration case is proposed
    /// 驗證共用資料庫保存的比對結果與紀錄種類的 raw value 集合和 2.7.0 讀得懂的相同
    @Test
    func rawValue_比對結果與紀錄種類_等於落盤字面值集合() {
        // Given
        let expectedOutcomes: Set<String> = [
            "matched",
            "mismatched",
            "queueLost",
            "resultMismatched",
            "legacyStoreEmpty",
        ]
        let expectedEntities: Set<String> = [
            "category",
            "paymentMethod",
            "orderSource",
            "reconciliationStatus",
            "feeItem",
            "campaign",
            "campaignReminderLink",
            "order",
        ]

        // When
        let outcomes = Set(ComparisonOutcome.allCases.map(\.rawValue))
        let entities = Set(DatasetEntity.allCases.map(\.rawValue))

        // Then
        #expect(outcomes == expectedOutcomes, shapeChangedComment)
        #expect(entities == expectedEntities, shapeChangedComment)
    }

    // spectra-scenario: primary-store-switch / A new persisted enumeration case is proposed
    /// 驗證狀態檔保存的主要來源的 raw value 和 2.7.0 讀得懂的相同
    ///
    /// - Parameter store: 要驗證的主要來源
    /// - Note: 主要來源無法列舉：新增時 `switch` 會無法編譯，補上後也要加進 `arguments` 清單才會被執行
    @Test(arguments: [MigrationPrimaryStore.swiftData, .shared])
    func rawValue_主要來源_等於落盤字面值(store: MigrationPrimaryStore) {
        // Given
        let expectedRawValue = switch store {
        case .swiftData:
            "swiftData"

        case .shared:
            "shared"
        }

        // When
        let rawValue = store.rawValue

        // Then
        #expect(rawValue == expectedRawValue, shapeChangedComment)
    }

    /// 驗證費用快照編碼後只含名稱、計算方式、比例基準、尾數處理、數值與來源六個鍵，列舉以原始字串輸出
    ///
    /// - Throws: 編碼失敗時丟出錯誤
    @Test
    func encode_費用快照_只輸出六個鍵且列舉為原始字串() throws {
        // Given
        let entry = PersistedFeeEntry(
            name: "平台手續費",
            calculation: "rate",
            rateBase: "chargedAmount",
            rounding: "roundUp",
            value: 30,
            origin: "orderSource"
        )
        let expectedJSON = """
            {"calculation":"rate","name":"平台手續費","origin":"orderSource",\
            "rateBase":"chargedAmount","rounding":"roundUp","value":30}
            """
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys

        // When
        let data = try encoder.encode(entry)
        let json = String(decoding: data, as: UTF8.self)

        // Then
        #expect(json == expectedJSON, shapeChangedComment)
    }

    /// 驗證六個鍵的 JSON 可解碼成費用快照，各欄位與原始字串相同
    ///
    /// - Throws: 資料缺少欄位而無法解碼時丟出錯誤
    @Test
    func decode_六個鍵的資料_還原費用快照各欄位() throws {
        // Given
        let data = Data(
            """
            {"calculation":"fixedAmount","name":"運費","origin":"paymentMethod",\
            "rateBase":"foreignCardPayment","rounding":"roundDown","value":15}
            """.utf8
        )

        // When
        let entry = try JSONDecoder().decode(PersistedFeeEntry.self, from: data)

        // Then
        #expect(entry.name == "運費", shapeChangedComment)
        #expect(entry.calculation == "fixedAmount", shapeChangedComment)
        #expect(entry.rateBase == "foreignCardPayment", shapeChangedComment)
        #expect(entry.rounding == "roundDown", shapeChangedComment)
        #expect(entry.value == 15, shapeChangedComment)
        #expect(entry.origin == "paymentMethod", shapeChangedComment)
    }

    /// 驗證費用快照的儲存屬性依宣告順序為名稱、計算方式、比例基準、尾數處理、數值與來源
    @Test
    func storedProperties_費用快照_依宣告順序為名稱計算方式基準尾數數值與來源() {
        // Given
        let entry = PersistedFeeEntry(
            name: "平台手續費",
            calculation: "rate",
            rateBase: "chargedAmount",
            rounding: "roundUp",
            value: 30,
            origin: "orderSource"
        )
        let expectedProperties = [
            "name: String",
            "calculation: String",
            "rateBase: String",
            "rounding: String",
            "value: NSDecimal",
            "origin: String",
        ]

        // When
        let properties = Mirror(reflecting: entry).children
            .map { "\($0.label ?? ""): \(type(of: $0.value))" }

        // Then
        #expect(properties == expectedProperties, shapeChangedComment)
    }

    /// 驗證費用項目值編碼後只含費用項目名稱與數值兩個鍵
    ///
    /// - Throws: 編碼失敗時丟出錯誤
    @Test
    func encode_費用項目值_只輸出費用項目名稱與數值() throws {
        // Given
        let value = PersistedFeeItemValue(feeItemName: "金流手續費", value: 2)
        let expectedJSON = #"{"feeItemName":"金流手續費","value":2}"#
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys

        // When
        let data = try encoder.encode(value)
        let json = String(decoding: data, as: UTF8.self)

        // Then
        #expect(json == expectedJSON, shapeChangedComment)
    }

    /// 驗證兩個鍵的 JSON 可解碼成費用項目值，欄位與資料相同
    ///
    /// - Throws: 資料缺少欄位而無法解碼時丟出錯誤
    @Test
    func decode_兩個鍵的資料_還原費用項目值() throws {
        // Given
        let data = Data(#"{"feeItemName":"平台手續費","value":5}"#.utf8)

        // When
        let value = try JSONDecoder().decode(PersistedFeeItemValue.self, from: data)

        // Then
        #expect(value.feeItemName == "平台手續費", shapeChangedComment)
        #expect(value.value == 5, shapeChangedComment)
    }

    /// 驗證費用項目值的儲存屬性依宣告順序為費用項目名稱與數值
    @Test
    func storedProperties_費用項目值_依宣告順序為費用項目名稱與數值() {
        // Given
        let value = PersistedFeeItemValue(feeItemName: "金流手續費", value: 2)
        let expectedProperties = ["feeItemName: String", "value: NSDecimal"]

        // When
        let properties = Mirror(reflecting: value).children
            .map { "\($0.label ?? ""): \(type(of: $0.value))" }

        // Then
        #expect(properties == expectedProperties, shapeChangedComment)
    }

    /// 驗證接受的付款方式編碼後只含付款方式名稱與費用清單兩個鍵，費用清單內為費用項目值
    ///
    /// - Throws: 編碼失敗時丟出錯誤
    @Test
    func encode_接受的付款方式_只輸出付款方式名稱與費用清單() throws {
        // Given
        let method = PersistedAcceptedPaymentMethod(
            paymentMethodName: "信用卡",
            fees: [PersistedFeeItemValue(feeItemName: "金流手續費", value: 2)]
        )
        let expectedJSON = """
            {"fees":[{"feeItemName":"金流手續費","value":2}],"paymentMethodName":"信用卡"}
            """
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys

        // When
        let data = try encoder.encode(method)
        let json = String(decoding: data, as: UTF8.self)

        // Then
        #expect(json == expectedJSON, shapeChangedComment)
    }

    /// 驗證兩個鍵的 JSON 可解碼成接受的付款方式，費用清單還原成費用項目值
    ///
    /// - Throws: 資料缺少欄位而無法解碼時丟出錯誤
    @Test
    func decode_兩個鍵的資料_還原接受的付款方式與費用清單() throws {
        // Given
        let data = Data(
            """
            {"fees":[{"feeItemName":"金流手續費","value":2}],"paymentMethodName":"銀行轉帳"}
            """.utf8
        )

        // When
        let method = try JSONDecoder().decode(PersistedAcceptedPaymentMethod.self, from: data)

        // Then
        #expect(method.paymentMethodName == "銀行轉帳", shapeChangedComment)
        #expect(
            method.fees == [PersistedFeeItemValue(feeItemName: "金流手續費", value: 2)],
            shapeChangedComment
        )
    }

    /// 驗證接受的付款方式的儲存屬性依宣告順序為付款方式名稱與費用清單
    @Test
    func storedProperties_接受的付款方式_依宣告順序為付款方式名稱與費用清單() {
        // Given
        let method = PersistedAcceptedPaymentMethod(paymentMethodName: "信用卡", fees: [])
        let expectedProperties = [
            "paymentMethodName: String",
            "fees: Array<PersistedFeeItemValue>",
        ]

        // When
        let properties = Mirror(reflecting: method).children
            .map { "\($0.label ?? ""): \(type(of: $0.value))" }

        // Then
        #expect(properties == expectedProperties, shapeChangedComment)
    }

    /// 驗證費用計算方式每個值的 raw value 集合與落盤字面值相同
    @Test
    func rawValue_費用計算方式_等於落盤字面值集合() {
        // Given
        let expectedRawValues: Set<String> = ["fixedAmount", "rate"]

        // When
        let rawValues = Set(FeeCalculation.allCases.map(\.rawValue))

        // Then
        #expect(rawValues == expectedRawValues, shapeChangedComment)
    }

    /// 驗證費用比例基準每個值的 raw value 集合與落盤字面值相同
    @Test
    func rawValue_費用比例基準_等於落盤字面值集合() {
        // Given
        let expectedRawValues: Set<String> = ["foreignCardPayment", "chargedAmount"]

        // When
        let rawValues = Set(FeeRateBase.allCases.map(\.rawValue))

        // Then
        #expect(rawValues == expectedRawValues, shapeChangedComment)
    }

    /// 驗證費用尾數處理每個值的 raw value 集合與落盤字面值相同
    @Test
    func rawValue_費用尾數處理_等於落盤字面值集合() {
        // Given
        let expectedRawValues: Set<String> = ["unrounded", "roundUp", "roundHalfUp", "roundDown"]

        // When
        let rawValues = Set(FeeRounding.allCases.map(\.rawValue))

        // Then
        #expect(rawValues == expectedRawValues, shapeChangedComment)
    }

    /// 驗證費用來源每個值的 raw value 集合與落盤字面值相同
    @Test
    func rawValue_費用來源_等於落盤字面值集合() {
        // Given
        let expectedRawValues: Set<String> = ["orderSource", "paymentMethod", "other"]

        // When
        let rawValues = Set(FeeEntryOrigin.allCases.map(\.rawValue))

        // Then
        #expect(rawValues == expectedRawValues, shapeChangedComment)
    }

    /// 驗證內建幣別常數的代碼與落盤字面值相同
    @Test
    func rawValue_內建幣別常數_等於幣別代碼字面值() {
        // Given
        let currencies: [CurrencyCode] = [.twd, .krw, .jpy, .usd, .cny]
        let expectedRawValues = ["TWD", "KRW", "JPY", "USD", "CNY"]

        // When
        let rawValues = currencies.map(\.rawValue)

        // Then
        #expect(rawValues == expectedRawValues, shapeChangedComment)
    }

    /// 驗證幣別代碼編碼成單一字串，作為搬移 `Codable` 實作的安全網
    ///
    /// - Throws: 編碼失敗時丟出錯誤
    @Test
    func encode_幣別代碼_輸出單一字串() throws {
        // Given
        let currency = CurrencyCode(rawValue: "JPY")
        let expectedJSON = #""JPY""#

        // When
        let data = try JSONEncoder().encode(currency)
        let json = String(decoding: data, as: UTF8.self)

        // Then
        #expect(json == expectedJSON, "幣別代碼的單值字串編碼改變")
    }

    /// 驗證單一字串可解碼成幣別代碼，作為搬移 `Codable` 實作的安全網
    ///
    /// - Throws: 資料不是單一字串而無法解碼時丟出錯誤
    @Test
    func decode_單一字串_還原幣別代碼() throws {
        // Given
        let data = Data(#""JPY""#.utf8)

        // When
        let currency = try JSONDecoder().decode(CurrencyCode.self, from: data)

        // Then
        #expect(currency.rawValue == "JPY", "幣別代碼的單值字串解碼改變")
    }
}
