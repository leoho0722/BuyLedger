//
//  ParityJSON.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

/// 對照檔的 JSON 節點，用來逐欄比對與檢查輸入，不需要知道各主題的型別
enum ParityJSON: Equatable, Sendable {

    /// 陣列
    ///
    /// - Parameter elements: 依序排列的元素
    case array([ParityJSON])

    /// 布林值
    ///
    /// - Parameter value: 布林值
    case bool(Bool)

    /// `null`
    case null

    /// 數字
    ///
    /// - Parameter value: 數值；毫秒與筆數都在 `Double` 能精確表示的範圍內
    case number(Double)

    /// 物件
    ///
    /// - Parameter fields: 欄位名對應的節點
    case object([String: ParityJSON])

    /// 字串
    ///
    /// - Parameter text: 字串內容
    case string(String)
}

// MARK: - Nested Types

extension ParityJSON {

    /// 兩個節點第一個不同的位置與雙方的內容
    struct Difference: CustomStringConvertible, Equatable, Sendable {

        /// 欄位路徑，例如 `order.items[0].name`
        let path: String

        /// 對照檔內的內容；欄位不存在時為 `nil`
        let committed: ParityJSON?

        /// 測試算出的內容；欄位不存在時為 `nil`
        let current: ParityJSON?

        /// 失敗訊息內的一行說明
        var description: String {
            "欄位 \(path)：對照檔 \(text(of: committed))，目前 \(text(of: current))"
        }

        /// 把節點寫成失敗訊息內的文字
        ///
        /// - Parameter node: 要描述的節點；`nil` 代表欄位不存在
        /// - Returns: 節點內容的文字
        private func text(of node: ParityJSON?) -> String {
            node.map { "\($0)" } ?? "(沒有這個欄位)"
        }
    }
}

// MARK: - Internal Method

extension ParityJSON {

    /// 找出和另一個節點第一個不同的欄位，物件依欄位名排序後比較
    ///
    /// - Parameters:
    ///   - current: 測試算出的節點；`nil` 代表欄位不存在
    ///   - path: 目前節點的路徑
    /// - Returns: 第一個不同的位置；兩者相同時為 `nil`
    func firstDifference(from current: ParityJSON?, path: String = "") -> Difference? {
        switch (self, current) {
        case (.object(let committedFields), .object(let currentFields)):
            for key in Set(committedFields.keys).union(currentFields.keys).sorted() {
                let fieldPath = path.isEmpty ? key : "\(path).\(key)"
                guard let committedField = committedFields[key] else {
                    return Difference(path: fieldPath, committed: nil, current: currentFields[key])
                }
                let currentField = currentFields[key]
                if let difference = committedField.firstDifference(
                    from: currentField,
                    path: fieldPath
                ) {
                    return difference
                }
            }
            return nil

        case (.array(let committedElements), .array(let currentElements)):
            for (index, committedElement) in committedElements.enumerated() {
                let currentElement = index < currentElements.count ? currentElements[index] : nil
                if let difference = committedElement.firstDifference(
                    from: currentElement,
                    path: "\(path)[\(index)]"
                ) {
                    return difference
                }
            }
            guard currentElements.count > committedElements.count else {
                return nil
            }
            return Difference(
                path: "\(path)[\(committedElements.count)]",
                committed: nil,
                current: currentElements[committedElements.count]
            )

        case (.number(let committedNumber), .number(let currentNumber)):
            return isSameNumber(committedNumber, currentNumber)
                ? nil
                : Difference(path: path, committed: self, current: current)

        default:
            return self == current
                ? nil
                : Difference(path: path, committed: self, current: current)
        }
    }
}

// MARK: - Decodable

extension ParityJSON: Decodable {

    /// 由任意 JSON 節點讀出
    ///
    /// - Parameter decoder: 對照檔的 decoder
    /// - Throws: 節點不是有效的 JSON 時拋出錯誤
    init(from decoder: Decoder) throws(any Error) {
        let container = try decoder.singleValueContainer()
        // 依序試讀每一種節點，失敗可忽略，因為全部不符時最後一個分支會拋出錯誤
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let text = try? container.decode(String.self) {
            self = .string(text)
        } else if let elements = try? container.decode([ParityJSON].self) {
            self = .array(elements)
        } else {
            self = .object(try container.decode([String: ParityJSON].self))
        }
    }
}

// MARK: - Private Method

private extension ParityJSON {

    /// 判斷兩個數字是否相同：整數要完全相同，比例容許相對誤差 `1e-12`
    ///
    /// - Parameters:
    ///   - committed: 對照檔內的數字
    ///   - current: 測試算出的數字
    /// - Returns: 視為相同時為 `true`
    /// - Note: 比例由 `Decimal` 轉成浮點數，最後幾個位元可能隨系統版本或平台而不同
    func isSameNumber(_ committed: Double, _ current: Double) -> Bool {
        if committed == current {
            return true
        }
        let isRatio = committed.rounded() != committed || current.rounded() != current
        return isRatio && abs(committed - current) <= max(abs(committed), abs(current)) * 1e-12
    }
}
