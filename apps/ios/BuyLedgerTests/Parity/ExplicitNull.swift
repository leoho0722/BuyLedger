//
//  ExplicitNull.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

/// 缺值時在 JSON 寫出 `null` 的選填欄位
///
/// - Note: 合成的 `Codable` 會省略缺值的欄位，對照檔要讓「沒有這個值」看得出來
@propertyWrapper
struct ExplicitNull<Value> {

    // MARK: - Properties

    /// 欄位的值；`nil` 寫成 JSON `null`
    var wrappedValue: Value?

    // MARK: - Init

    /// 以選填值建立，讓使用處的 memberwise init 直接接受選填值
    ///
    /// - Parameter wrappedValue: 欄位的值
    init(wrappedValue: Value?) {
        self.wrappedValue = wrappedValue
    }
}

// MARK: - Decodable

extension ExplicitNull: Decodable where Value: Decodable {

    /// 讀出值，`null` 讀成缺值；欄位不存在時失敗
    ///
    /// - Parameter decoder: 對照檔的 decoder
    /// - Throws: 值的格式不符時拋出錯誤
    init(from decoder: Decoder) throws(any Error) {
        let container = try decoder.singleValueContainer()
        wrappedValue = container.decodeNil() ? nil : try container.decode(Value.self)
    }
}

// MARK: - Encodable

extension ExplicitNull: Encodable where Value: Encodable {

    /// 寫出值，缺值時寫 `null`
    ///
    /// - Parameter encoder: 對照檔的 encoder
    /// - Throws: 寫入失敗時拋出錯誤
    func encode(to encoder: Encoder) throws(any Error) {
        var container = encoder.singleValueContainer()
        guard let wrappedValue else {
            try container.encodeNil()
            return
        }
        try container.encode(wrappedValue)
    }
}

// MARK: - Sendable

extension ExplicitNull: Sendable where Value: Sendable {}
