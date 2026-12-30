//
//  BlankedSwiftSource.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/28.
//

/// 註解、字串與 `#/…/#` 正規表示式內容已換成空格的 Swift 原始碼，供守門只比對程式碼本身
struct BlankedSwiftSource: Sendable {

    // MARK: - Properties

    /// 非程式碼文字換成空格並保留換行、字元位置仍可對應原文的內容
    let text: String

    // MARK: - Init

    /// 將原始碼中的非程式碼文字換成空格
    ///
    /// - Parameter source: 要處理的 Swift 原始碼
    init(_ source: String) {
        var blanker = Blanker(source: source)
        blanker.run()
        text = String(blanker.characters)
    }
}

// MARK: - Nested Types

extension BlankedSwiftSource {

    /// Swift 字串起始或結尾分隔符的組成
    private struct StringDelimiter: Sendable {

        /// 以井字號包住、不處理跳脫字元的字串分隔符中的井字號數量
        let hashCount: Int

        /// 單行或多行分隔符的引號數量
        let quoteCount: Int

        /// 起始分隔符包含的字元數
        var length: Int {
            hashCount + quoteCount
        }
    }

    /// 字串插值結束後要恢復的外層字串狀態
    private struct StringParent: Sendable {

        /// 外層字串使用的分隔符
        let delimiter: StringDelimiter

        /// 外層插值原本的括號深度；外層不在插值內時為 `nil`
        let interpolationDepth: Int?
    }

    /// 逐字元掃描原始碼並保存掃描狀態
    private struct Blanker {

        /// 掃描中的字元，非程式碼文字會換成空格
        private(set) var characters: [Character]

        /// 目前掃描位置
        private var index = 0

        /// 是否位於行註解內
        private var isInLineComment = false

        /// 區塊註解的巢狀深度
        private var blockCommentDepth = 0

        /// 區塊註解開始前的插值括號深度
        private var blockCommentInterpolationDepth: Int?

        /// 目前字串使用的分隔符；不在字串內時為 `nil`
        private var stringDelimiter: StringDelimiter?

        /// 目前字串開始前的插值括號深度
        private var stringParentInterpolationDepth: Int?

        /// 插值結束後要恢復的外層字串
        private var stringParents: [StringParent] = []

        /// 目前插值的括號深度；不在插值內時為 `nil`
        private var interpolationDepth: Int?

        /// 行註解開始前的插值括號深度
        private var lineCommentInterpolationDepth: Int?

        /// 建立尚未開始掃描的狀態
        ///
        /// - Parameter source: 要處理的 Swift 原始碼
        init(source: String) {
            characters = Array(source)
        }

        /// 掃描到原始碼結尾
        mutating func run() {
            while index < characters.count {
                if isInLineComment {
                    consumeLineComment()
                } else if blockCommentDepth > 0 {
                    consumeBlockComment()
                } else if let delimiter = stringDelimiter {
                    consumeStringContent(delimiter: delimiter)
                } else if !consumeExtendedRegex() {
                    consumeCode()
                }
            }
        }

        /// 處理行註解內的一個字元
        private mutating func consumeLineComment() {
            if characters[index].isNewline {
                isInLineComment = false
                interpolationDepth = lineCommentInterpolationDepth
            } else {
                blank(index..<(index + 1))
            }
            index += 1
        }

        /// 處理區塊註解內的下一段內容
        private mutating func consumeBlockComment() {
            if index + 1 < characters.count,
               characters[index] == "/",
               characters[index + 1] == "*" {
                blank(index..<(index + 2))
                blockCommentDepth += 1
                index += 2
                return
            }
            if index + 1 < characters.count,
               characters[index] == "*",
               characters[index + 1] == "/" {
                blank(index..<(index + 2))
                blockCommentDepth -= 1
                index += 2
                if blockCommentDepth == 0 {
                    interpolationDepth = blockCommentInterpolationDepth
                }
                return
            }
            if !characters[index].isNewline {
                blank(index..<(index + 1))
            }
            index += 1
        }

        /// 處理字串內的下一段內容
        ///
        /// - Parameter delimiter: 目前字串使用的分隔符組成
        private mutating func consumeStringContent(delimiter: StringDelimiter) {
            if characters[index].isNewline && delimiter.quoteCount == 1 {
                stringDelimiter = nil
                interpolationDepth = stringParentInterpolationDepth
                index += 1
                return
            }
            if characters[index] == "\\" {
                if let escapedIndex = escapedCharacterIndex(at: index, delimiter: delimiter) {
                    let isInterpolation = characters[escapedIndex] == "("
                    blank(index..<(escapedIndex + 1))
                    index = escapedIndex + 1
                    if isInterpolation {
                        stringParents.append(
                            StringParent(
                                delimiter: delimiter,
                                interpolationDepth: stringParentInterpolationDepth
                            )
                        )
                        stringDelimiter = nil
                        interpolationDepth = 1
                    }
                    return
                }
                blank(index..<(index + 1))
                index += 1
                return
            }

            if let length = closingLength(at: index, delimiter: delimiter) {
                blank(index..<(index + length))
                index += length
                stringDelimiter = nil
                interpolationDepth = stringParentInterpolationDepth
                return
            }

            if !characters[index].isNewline {
                blank(index..<(index + 1))
            }
            index += 1
        }

        /// 若目前位置是 `#/…/#` 正規表示式的開頭，將整段換成空格
        ///
        /// - Returns: 是否處理了正規表示式
        private mutating func consumeExtendedRegex() -> Bool {
            var regexSlashIndex = index
            while regexSlashIndex < characters.count && characters[regexSlashIndex] == "#" {
                regexSlashIndex += 1
            }
            guard regexSlashIndex > index,
                  regexSlashIndex < characters.count,
                  characters[regexSlashIndex] == "/" else {
                return false
            }

            var regexIndex = regexSlashIndex + 1
            var isEscaped = false
            var isInCharacterClass = false
            var regexEnd: Int?
            while regexIndex < characters.count {
                let character = characters[regexIndex]
                if isEscaped {
                    isEscaped = false
                } else if character == "\\" {
                    isEscaped = true
                } else if character == "[" {
                    isInCharacterClass = true
                } else if character == "]" {
                    isInCharacterClass = false
                } else if character == "/" && !isInCharacterClass {
                    let hashEnd = regexIndex + 1 + (regexSlashIndex - index)
                    let expectedClosingHashes = String(
                        repeating: "#",
                        count: regexSlashIndex - index
                    )
                    let closingHashRange = (regexIndex + 1)..<hashEnd
                    let hasExpectedClosingHashes = hashEnd <= characters.count
                        && String(characters[closingHashRange]) == expectedClosingHashes
                    if hasExpectedClosingHashes {
                        regexEnd = hashEnd
                        break
                    }
                }
                regexIndex += 1
            }
            if let regexEnd {
                blank(index..<regexEnd)
                index = regexEnd
            } else {
                blank(index..<characters.count)
                index = characters.count
            }
            return true
        }

        /// 處理一般程式碼的下一段內容
        private mutating func consumeCode() {
            if index + 1 < characters.count,
               characters[index] == "/",
               characters[index + 1] == "/" {
                blank(index..<(index + 2))
                lineCommentInterpolationDepth = interpolationDepth
                isInLineComment = true
                index += 2
                return
            }
            if index + 1 < characters.count,
               characters[index] == "/",
               characters[index + 1] == "*" {
                blank(index..<(index + 2))
                blockCommentInterpolationDepth = interpolationDepth
                blockCommentDepth = 1
                index += 2
                return
            }

            if let delimiter = openingDelimiter(at: index) {
                blank(index..<(index + delimiter.length))
                stringDelimiter = delimiter
                stringParentInterpolationDepth = interpolationDepth
                index += delimiter.length
                return
            }

            if let depth = interpolationDepth, characters[index] == "(" {
                interpolationDepth = depth + 1
                index += 1
                return
            }
            if let depth = interpolationDepth, characters[index] == ")" {
                if depth == 1 {
                    blank(index..<(index + 1))
                    if let parent = stringParents.popLast() {
                        stringDelimiter = parent.delimiter
                        stringParentInterpolationDepth = parent.interpolationDepth
                    }
                    interpolationDepth = nil
                } else {
                    interpolationDepth = depth - 1
                }
                index += 1
                return
            }

            index += 1
        }

        /// 把非換行字元換成空格，讓命中位置仍對應原始碼
        ///
        /// - Parameter range: 要換成空格的字元位置
        private mutating func blank(_ range: Range<Int>) {
            for offset in range where !characters[offset].isNewline {
                characters[offset] = " "
            }
        }

        /// 找出 Swift 字串的起始分隔符組成
        ///
        /// - Parameter offset: 可能的字串起始位置
        /// - Returns: 字串起始分隔符；此處不是字串開頭時回傳 `nil`
        private func openingDelimiter(at offset: Int) -> StringDelimiter? {
            var quoteIndex = offset
            while quoteIndex < characters.count && characters[quoteIndex] == "#" {
                quoteIndex += 1
            }
            guard quoteIndex < characters.count, characters[quoteIndex] == "\"" else {
                return nil
            }

            let hashCount = quoteIndex - offset
            let isMultiline = quoteIndex + 2 < characters.count
                && characters[quoteIndex + 1] == "\""
                && characters[quoteIndex + 2] == "\""
            return StringDelimiter(hashCount: hashCount, quoteCount: isMultiline ? 3 : 1)
        }

        /// 找出目前字串結尾分隔符的長度
        ///
        /// - Parameters:
        ///   - offset: 可能的字串結尾位置
        ///   - delimiter: 目前字串使用的分隔符組成
        /// - Returns: 若此處不是目前字串的結尾分隔符則回傳 `nil`，否則回傳分隔符長度
        private func closingLength(at offset: Int, delimiter: StringDelimiter) -> Int? {
            let quoteEnd = offset + delimiter.quoteCount
            guard quoteEnd <= characters.count,
                  characters[offset..<quoteEnd].allSatisfy({ $0 == "\"" }) else {
                return nil
            }

            let hashEnd = quoteEnd + delimiter.hashCount
            guard hashEnd <= characters.count,
                  characters[quoteEnd..<hashEnd].allSatisfy({ $0 == "#" }) else {
                return nil
            }
            return delimiter.length
        }

        /// 找出字串跳脫符號後第一個不屬於井字號字串分隔符的字元
        ///
        /// - Parameters:
        ///   - offset: 反斜線所在位置
        ///   - delimiter: 目前字串使用的分隔符組成
        /// - Returns: 跳脫目標的位置；不是有效跳脫時回傳 `nil`
        private func escapedCharacterIndex(at offset: Int, delimiter: StringDelimiter) -> Int? {
            var targetIndex = offset + 1
            for _ in 0..<delimiter.hashCount {
                guard targetIndex < characters.count, characters[targetIndex] == "#" else {
                    return nil
                }
                targetIndex += 1
            }
            return targetIndex < characters.count ? targetIndex : nil
        }
    }
}
