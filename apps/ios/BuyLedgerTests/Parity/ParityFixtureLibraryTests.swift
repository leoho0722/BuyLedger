//
//  ParityFixtureLibraryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

import Foundation
import Testing

@testable import BuyLedger

/// `ParityFixtureLibrary` 的單元測試，以只有加倍運算的樣本主題驗證錄製與比對
struct ParityFixtureLibraryTests {

    // MARK: - Properties

    /// 每個測試各自使用的暫存目錄
    private let directory = FileManager.default.temporaryDirectory
        .appending(path: "parity-\(UUID().uuidString)")

    // spectra-scenario: financial-formula-parity / Recording the fixtures
    /// 驗證錄製模式寫出欄位依名稱排序的檔案，之後比對通過
    ///
    /// - Throws: 錄製、比對或讀取檔案失敗時拋出錯誤
    @Test
    func check_錄製後再比對_寫出排序過的內容並通過() async throws {
        // Given
        let subject = DoublingSubject()
        let url = library(isRecording: false).fileURL(of: subject)

        // When
        try await library(isRecording: true).check(subject)
        try await library(isRecording: false).check(subject)

        // Then
        #expect(
            try String(contentsOf: url, encoding: .utf8) == """
            {
              "cases" : [
                {
                  "expected" : {
                    "doubled" : "3",
                    "missing" : null
                  },
                  "input" : {
                    "amount" : "1.5",
                    "name" : "Tea"
                  },
                  "name" : "half"
                },
                {
                  "expected" : {
                    "doubled" : "4",
                    "missing" : null
                  },
                  "input" : {
                    "amount" : "2",
                    "name" : "Cup"
                  },
                  "name" : "whole"
                }
              ],
              "formatVersion" : 1,
              "subject" : "doubling"
            }

            """
        )
    }

    // spectra-scenario: financial-formula-parity / Continuous integration runs the parity tests
    /// 驗證比對模式不寫檔，檔案不存在時失敗
    @Test
    func check_比對模式且檔案不存在_失敗且不建立檔案() async {
        // Given
        let subject = DoublingSubject()
        let library = library(isRecording: false)
        var actualError: ParityFixtureError?

        // When
        do throws(ParityFixtureError) {
            try await library.check(subject)
        } catch {
            actualError = error
        }

        // Then
        #expect(actualError != nil)
        #expect(!FileManager.default.fileExists(atPath: library.fileURL(of: subject).path()))
    }

    // spectra-scenario: financial-formula-parity / A formula changes without re-recording
    /// 驗證公式改變而沒有重錄時失敗，指出主題、案例與第一個不同的欄位
    ///
    /// - Throws: 錄製對照檔失敗時拋出錯誤
    @Test
    func check_公式改變但沒有重錄_指出案例與欄位() async throws {
        // Given
        try await library(isRecording: true).check(DoublingSubject())
        let expectedError = ParityFixtureError.expectedDiffers(
            subject: "doubling",
            caseName: "half",
            difference: ParityJSON.Difference(
                path: "doubled",
                committed: .string("3"),
                current: .string("4.5")
            )
        )
        var actualError: ParityFixtureError?

        // When
        do throws(ParityFixtureError) {
            try await library(isRecording: false).check(DoublingSubject(multiplier: 3))
        } catch {
            actualError = error
        }

        // Then
        #expect(actualError == expectedError)
    }

    // spectra-scenario: financial-formula-parity / Only the JSON input is edited
    /// 驗證只手改檔案內的輸入時，在比對結果之前就失敗
    ///
    /// - Throws: 錄製、讀取或改寫對照檔失敗時拋出錯誤
    @Test
    func check_只改檔案內的輸入_比對結果前就失敗() async throws {
        // Given
        let subject = DoublingSubject()
        try await library(isRecording: true).check(subject)
        let url = library(isRecording: false).fileURL(of: subject)
        let edited = try String(contentsOf: url, encoding: .utf8)
            .replacing(#""amount" : "2""#, with: #""amount" : "5""#)
        try Data(edited.utf8).write(to: url)
        let expectedError = ParityFixtureError.inputDiffers(
            subject: "doubling",
            caseName: "whole",
            difference: ParityJSON.Difference(
                path: "amount",
                committed: .string("5"),
                current: .string("2")
            )
        )
        var actualError: ParityFixtureError?

        // When
        do throws(ParityFixtureError) {
            try await library(isRecording: false).check(subject)
        } catch {
            actualError = error
        }

        // Then
        #expect(actualError == expectedError)
    }

    /// 驗證對照檔少了案例時失敗，不會只比對剩下的案例
    ///
    /// - Throws: 錄製對照檔失敗時拋出錯誤
    @Test
    func check_測試多出一個案例_指出案例名稱不同() async throws {
        // Given
        try await library(isRecording: true).check(DoublingSubject(amounts: [("half", "1.5")]))
        let expectedError = ParityFixtureError.caseNamesDiffer(
            subject: "doubling",
            committed: ["half"],
            current: ["half", "whole"]
        )
        var actualError: ParityFixtureError?

        // When
        do throws(ParityFixtureError) {
            try await library(isRecording: false).check(DoublingSubject())
        } catch {
            actualError = error
        }

        // Then
        #expect(actualError == expectedError)
    }

    /// 驗證案例名稱重複或輸入超過位數上限時不寫檔
    @Test
    func check_案例違反規則_列出違反且不寫檔() async {
        // Given
        let subject = DoublingSubject(amounts: [("same", "1"), ("same", "0.000001")])
        let library = library(isRecording: true)
        let expectedError = ParityFixtureError.rulesViolated(
            subject: "doubling",
            violations: ["same：案例名稱重複", "same：amount「0.000001」超過位數上限"]
        )
        var actualError: ParityFixtureError?

        // When
        do throws(ParityFixtureError) {
            try await library.check(subject)
        } catch {
            actualError = error
        }

        // Then
        #expect(actualError == expectedError)
        #expect(!FileManager.default.fileExists(atPath: library.fileURL(of: subject).path()))
    }

    /// 驗證主題不檢查輸入規則時只檢查案例名稱，超過位數上限的輸入不算違反
    @Test
    func check_主題不檢查輸入規則_只列出重複的名稱() async {
        // Given
        let subject = DoublingSubject(
            amounts: [("same", "1"), ("same", "0.000001")],
            appliesInputRules: false
        )
        let library = library(isRecording: true)
        let expectedError = ParityFixtureError.rulesViolated(
            subject: "doubling",
            violations: ["same：案例名稱重複"]
        )
        var actualError: ParityFixtureError?

        // When
        do throws(ParityFixtureError) {
            try await library.check(subject)
        } catch {
            actualError = error
        }

        // Then
        #expect(actualError == expectedError)
    }

    /// 驗證錄製時把 ASCII 以外的字元與 U+007F 寫成小寫十六進位的跳脫，補充平面的字元寫成代理對
    ///
    /// - Throws: 錄製、比對或讀取檔案失敗時拋出錯誤
    @Test
    func check_備註與結果含非ASCII字元_檔案寫成跳脫且比對通過() async throws {
        // Given
        let subject = NotesSubject()
        let url = library(isRecording: false).fileURL(of: subject)

        // When
        try await library(isRecording: true).check(subject)
        try await library(isRecording: false).check(subject)

        // Then
        let text = try String(contentsOf: url, encoding: .utf8)
        let isASCII = text.allSatisfy(\.isASCII)
        #expect(isASCII)
        #expect(text.contains(#""echoed" : "a\u3000b""#))
        #expect(text.contains(#""symbol" : "\ud83d\ude00\u007f""#))
    }

    /// 驗證對照檔內是原字元而不是跳脫時，仍以解析後的內容比對通過
    ///
    /// - Throws: 錄製、讀取或改寫對照檔失敗時拋出錯誤
    @Test
    func check_對照檔內是原字元_以解析後的內容比對通過() async throws {
        // Given
        let subject = NotesSubject()
        try await library(isRecording: true).check(subject)
        let url = library(isRecording: false).fileURL(of: subject)
        let edited = try String(contentsOf: url, encoding: .utf8)
            .replacing(#"\u3000"#, with: "\u{3000}")
        try Data(edited.utf8).write(to: url)
        var actualError: ParityFixtureError?

        // When
        do throws(ParityFixtureError) {
            try await library(isRecording: false).check(subject)
        } catch {
            actualError = error
        }

        // Then
        #expect(edited.contains("\u{3000}"))
        #expect(actualError == nil)
    }
}

// MARK: - Nested Types

private extension ParityFixtureLibraryTests {

    /// 把數值乘上倍數的樣本主題
    struct DoublingSubject: ParitySubjectProtocol {

        /// 主題名稱
        let name = "doubling"

        /// 倍數；改成 2 以外的值代表公式改變
        var multiplier: Decimal = 2

        /// 案例名稱與數值
        var amounts: [(name: String, amount: CanonicalDecimal)] = [("half", "1.5"), ("whole", "2")]

        /// 是否檢查案例輸入的規則
        var appliesInputRules = true

        /// 樣本輸入
        struct Input: Codable {

            /// 要加倍的數值
            var amount: CanonicalDecimal

            /// 名稱
            var name: String
        }

        /// 樣本結果
        struct Expected: Codable {

            /// 加倍後的數值
            var doubled: CanonicalDecimal

            /// 固定缺值的欄位
            @ExplicitNull var missing: CanonicalDecimal?
        }

        /// 由 `amounts` 組成的案例
        var cases: [ParityCase<Input>] {
            amounts.enumerated().map { index, item in
                ParityCase(
                    name: item.name,
                    input: Input(amount: item.amount, name: index == 0 ? "Tea" : "Cup")
                )
            }
        }

        /// 計算乘上倍數的結果
        ///
        /// - Parameter input: 樣本輸入
        /// - Returns: 乘上倍數的數值
        func evaluate(_ input: Input) -> Expected {
            Expected(doubled: CanonicalDecimal(input.amount.value * multiplier), missing: nil)
        }
    }

    /// 備註含全形空白、結果含補充平面字元的樣本主題
    struct NotesSubject: ParitySubjectProtocol {

        /// 主題名稱
        let name = "notes"

        /// 樣本輸入
        struct Input: Codable {

            /// 含全形空白的備註
            var notes: String
        }

        /// 樣本結果
        struct Expected: Codable {

            /// 原樣回傳的備註
            var echoed: String

            /// 補充平面的字元與 U+007F，前者寫成兩個跳脫的代理對
            var symbol: String
        }

        /// 只有一個案例，備註的中間有全形空白
        var cases: [ParityCase<Input>] {
            [ParityCase(name: "ideographic space", input: Input(notes: "a\u{3000}b"))]
        }

        /// 原樣回傳備註，並附上一個補充平面的字元與 U+007F
        ///
        /// - Parameter input: 樣本輸入
        /// - Returns: 備註與附上的字元
        func evaluate(_ input: Input) -> Expected {
            Expected(echoed: input.notes, symbol: "\u{1F600}\u{7F}")
        }
    }
}

// MARK: - Private Method

private extension ParityFixtureLibraryTests {

    /// 建立讀寫暫存目錄的對照檔目錄
    ///
    /// - Parameter isRecording: 是否為錄製模式
    /// - Returns: 對照檔目錄
    func library(isRecording: Bool) -> ParityFixtureLibrary {
        ParityFixtureLibrary(directory: directory, isRecording: isRecording)
    }
}
