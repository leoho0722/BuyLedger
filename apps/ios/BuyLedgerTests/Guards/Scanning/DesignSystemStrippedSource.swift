//
//  DesignSystemStrippedSource.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/5.
//

import Foundation

/// 逐行剝除註解與字串後的 Swift 原始碼，供設計系統與輸入欄位守門使用
struct DesignSystemStrippedSource: Sendable {

    // MARK: - Properties

    /// 移除註解與字串後的每一行，行號與原始碼相同
    let lines: [String]

    // MARK: - Init

    /// 逐行移除整份原始碼的註解與字串
    ///
    /// - Parameter source: 原始碼內容
    init(_ source: String) {
        var stripper = LineStripper()
        lines = source.components(separatedBy: "\n").map { stripper.strip($0) }
    }
}

// MARK: - Nested Types

extension DesignSystemStrippedSource {

    /// 依序剝除每一行，跨行保留註解或多行字串狀態
    private struct LineStripper {

        /// 跨行保留的註解或多行字串狀態
        private var mode = StripMode.normal

        /// 逐行掃描狀態
        private enum StripMode {

            /// 一般程式碼
            case normal

            /// 位於 `/* ... */` 區塊註解內
            case blockComment

            /// 位於 `"""..."""` 多行字串字面值內
            case tripleQuotedString
        }

        /// 逐個 Unicode 碼位剝除 `//` 行註解、非巢狀區塊註解與單行、多行一般字串
        ///
        /// - Parameter line: 待剝除的一行原始碼
        /// - Returns: 移除註解與字串後的內容
        /// - Note: 字串依反斜線跳脫狀態辨識結尾
        /// - Note: 區塊註解結束時補一個空格保留文字邊界
        /// - Note: 多行字串的跳脫狀態不跨行，行尾的反斜線不會跳脫下一行的開頭
        /// - Note: 未建模的詞法形式可能讓之後的程式碼被漏判或誤判
        mutating func strip(_ line: String) -> String {
            let scalars = Array(line.unicodeScalars)
            var result = String.UnicodeScalarView()
            var index = 0
            var isInSingleLineString = false
            var isEscaped = false

            while index < scalars.count {
                switch mode {
                case .blockComment:
                    if hasPrefix(scalars, at: index, marker: ["*", "/"]) {
                        mode = .normal
                        result.append(" ")
                        index += 2
                    } else {
                        index += 1
                    }
                    continue

                case .tripleQuotedString:
                    let scalar = scalars[index]
                    if isEscaped {
                        isEscaped = false
                        index += 1
                    } else if scalar == "\\" {
                        isEscaped = true
                        index += 1
                    } else if hasPrefix(scalars, at: index, marker: ["\"", "\"", "\""]) {
                        mode = .normal
                        index += 3
                    } else {
                        index += 1
                    }
                    continue

                case .normal:
                    break
                }

                if isInSingleLineString {
                    let scalar = scalars[index]
                    if isEscaped {
                        isEscaped = false
                    } else if scalar == "\\" {
                        isEscaped = true
                    } else if scalar == "\"" {
                        isInSingleLineString = false
                    }
                    index += 1
                    continue
                }

                if hasPrefix(scalars, at: index, marker: ["\"", "\"", "\""]) {
                    mode = .tripleQuotedString
                    isEscaped = false
                    index += 3
                    continue
                }

                let scalar = scalars[index]

                if scalar == "\"" {
                    isInSingleLineString = true
                    isEscaped = false
                    index += 1
                    continue
                }

                if hasPrefix(scalars, at: index, marker: ["/", "*"]) {
                    mode = .blockComment
                    index += 2
                    continue
                }

                if hasPrefix(scalars, at: index, marker: ["/", "/"]) {
                    break
                }

                result.append(scalar)
                index += 1
            }

            return String(result)
        }

        /// 判斷碼位陣列在指定索引處是否以給定樣式開頭
        ///
        /// - Parameters:
        ///   - scalars: 原始碼的 Unicode 碼位陣列
        ///   - index: 開始比對的索引
        ///   - marker: 分隔符號的 Unicode 碼位樣式
        /// - Returns: 是否符合指定前綴
        private func hasPrefix(
            _ scalars: [Unicode.Scalar],
            at index: Int,
            marker: [Unicode.Scalar]
        ) -> Bool {
            guard index + marker.count <= scalars.count else {
                return false
            }
            for offset in 0..<marker.count where scalars[index + offset] != marker[offset] {
                return false
            }
            return true
        }
    }
}

// MARK: - Computed Properties

extension DesignSystemStrippedSource {

    /// 以換行接回的完整內容
    var text: String {
        lines.joined(separator: "\n")
    }
}
