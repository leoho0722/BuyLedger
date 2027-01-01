//
//  ParityFixtureLibrary.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

import Foundation

/// 對照檔所在的目錄：平常以現行實作重算並逐欄比對，錄製時改為寫回檔案
struct ParityFixtureLibrary {

    // MARK: - Properties

    /// 目前的檔案格式版本
    private let formatVersion = 1

    /// 對照檔所在的目錄
    let directory: URL

    /// 是否先以現行實作重寫對照檔再比對
    let isRecording: Bool
}

// MARK: - Init

extension ParityFixtureLibrary {

    /// 使用 repo 內兩個平台共用的對照檔，設定環境變數 `BL_RECORD_PARITY_FIXTURES` 時先重寫再比對
    ///
    /// - Parameter name: `shared/fixtures` 內的目錄名稱
    init(sharedDirectory name: String) {
        self.init(
            directory: TestPaths().iosRoot
                .appending(path: "../../shared/fixtures/\(name)")
                .standardized,
            isRecording: ProcessInfo.processInfo.environment["BL_RECORD_PARITY_FIXTURES"] == "1"
        )
    }
}

// MARK: - Internal Method

extension ParityFixtureLibrary {

    /// 檢查一個主題：錄製模式先寫回檔案，之後一律比對
    ///
    /// - Parameter subject: 要檢查的主題
    /// - Throws: 輸入違反規則、檔案無法讀寫，或輸入與結果和對照檔不同時拋出錯誤
    func check(_ subject: some ParitySubjectProtocol) async throws(ParityFixtureError) {
        try validateRules(of: subject)
        if isRecording {
            try await record(subject)
        }
        try await verify(subject)
    }

    /// 取得一個主題的對照檔位置
    ///
    /// - Parameter subject: 主題
    /// - Returns: 對照檔的位置
    func fileURL(of subject: some ParitySubjectProtocol) -> URL {
        directory.appending(path: "\(subject.name).json")
    }
}

// MARK: - Private Method

private extension ParityFixtureLibrary {

    /// 檢查每個案例的輸入是否符合規則，以及案例名稱是否重複；主題不檢查輸入時只檢查名稱
    ///
    /// - Parameter subject: 要檢查的主題
    /// - Throws: 有任何一項違反時拋出 `ParityFixtureError.rulesViolated`
    func validateRules(of subject: some ParitySubjectProtocol) throws(ParityFixtureError) {
        var violations: [String] = []
        var seenNames: Set<String> = []
        for parityCase in subject.cases {
            if !seenNames.insert(parityCase.name).inserted {
                violations.append("\(parityCase.name)：案例名稱重複")
            }
            guard subject.appliesInputRules else {
                continue
            }
            let input = try json(of: parityCase.input, subject: subject)
            violations += ParityInputRules()
                .violations(in: input, allowsAnyText: subject.allowsAnyText)
                .map { "\(parityCase.name)：\($0)" }
        }
        guard violations.isEmpty else {
            throw .rulesViolated(subject: subject.name, violations: violations)
        }
    }

    /// 以現行實作計算全部案例並寫回對照檔
    ///
    /// - Parameter subject: 要錄製的主題
    /// - Throws: 無法計算或寫入時拋出錯誤
    /// - Note: ASCII 以外的字元與 U+007F 寫成小寫十六進位的跳脫 (`\u3000`)，肉眼才看得出不可見的字元
    func record<Subject: ParitySubjectProtocol>(
        _ subject: Subject
    ) async throws(ParityFixtureError) {
        typealias Fixture = ParityFixture<Subject.Input, Subject.Expected>
        var cases: [Fixture.Case] = []
        for parityCase in subject.cases {
            cases.append(
                Fixture.Case(
                    name: parityCase.name,
                    input: parityCase.input,
                    expected: try await subject.evaluate(parityCase.input)
                )
            )
        }
        let fixture = Fixture(formatVersion: formatVersion, subject: subject.name, cases: cases)
        let encoded = try String(decoding: encode(fixture, subject: subject), as: UTF8.self)
        // 結構字元都是 ASCII，逐個 UTF-16 單元改寫不會動到結構；補充平面的字元自然成為代理對
        var text = ""
        for unit in encoded.utf16 {
            if let scalar = Unicode.Scalar(unit), scalar.isASCII, scalar != "\u{7F}" {
                text.unicodeScalars.append(scalar)
            } else {
                text += String(format: "\\u%04x", UInt32(unit))
            }
        }
        let data = Data((text + "\n").utf8)
        do {
            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )
            try data.write(to: fileURL(of: subject), options: .atomic)
        } catch {
            throw .unreadable(subject: subject.name, reason: error.localizedDescription)
        }
    }

    /// 比對對照檔：先比全部輸入，都相同才以檔案內的輸入重算並比對結果
    ///
    /// - Parameter subject: 要比對的主題
    /// - Throws: 檔案無法讀取，或任何一欄不同時拋出錯誤
    func verify<Subject: ParitySubjectProtocol>(
        _ subject: Subject
    ) async throws(ParityFixtureError) {
        let data: Data
        do {
            data = try Data(contentsOf: fileURL(of: subject))
        } catch {
            throw .unreadable(subject: subject.name, reason: error.localizedDescription)
        }
        let committed = try decode(
            ParityFixture<ParityJSON, ParityJSON>.self,
            from: data,
            subject: subject
        )
        try verifyHeader(of: committed, subject: subject)
        try verifyInputs(of: committed, subject: subject)

        let inputs = try decode(
            ParityFixture<Subject.Input, ParityJSON>.self,
            from: data,
            subject: subject
        )
        for parityCase in inputs.cases {
            let result = try await subject.evaluate(parityCase.input)
            let current = try json(of: result, subject: subject)
            if let difference = parityCase.expected.firstDifference(from: current) {
                throw .expectedDiffers(
                    subject: subject.name,
                    caseName: parityCase.name,
                    difference: difference
                )
            }
        }
    }

    /// 比對格式版本、主題名稱與案例名稱
    ///
    /// - Parameters:
    ///   - committed: 對照檔的內容
    ///   - subject: 要比對的主題
    /// - Throws: 任何一項不同時拋出錯誤
    func verifyHeader(
        of committed: ParityFixture<ParityJSON, ParityJSON>,
        subject: some ParitySubjectProtocol
    ) throws(ParityFixtureError) {
        guard committed.formatVersion == formatVersion,
              committed.subject == subject.name else {
            throw .headerDiffers(
                subject: subject.name,
                committedVersion: committed.formatVersion,
                committedSubject: committed.subject
            )
        }
        let committedNames = committed.cases.map(\.name)
        let currentNames = subject.cases.map(\.name)
        guard committedNames == currentNames else {
            throw .caseNamesDiffer(
                subject: subject.name,
                committed: committedNames,
                current: currentNames
            )
        }
    }

    /// 比對全部案例的輸入，避免只改對照檔而沒有改測試
    ///
    /// - Parameters:
    ///   - committed: 對照檔的內容，案例順序已和測試相同
    ///   - subject: 要比對的主題
    /// - Throws: 任何一個輸入不同時拋出 `ParityFixtureError.inputDiffers`
    func verifyInputs(
        of committed: ParityFixture<ParityJSON, ParityJSON>,
        subject: some ParitySubjectProtocol
    ) throws(ParityFixtureError) {
        for (committedCase, currentCase) in zip(committed.cases, subject.cases) {
            let current = try json(of: currentCase.input, subject: subject)
            if let difference = committedCase.input.firstDifference(from: current) {
                throw .inputDiffers(
                    subject: subject.name,
                    caseName: currentCase.name,
                    difference: difference
                )
            }
        }
    }

    /// 讀出 JSON 內容
    ///
    /// - Parameters:
    ///   - type: 要讀成的型別
    ///   - data: JSON 內容
    ///   - subject: 所屬主題，寫進錯誤
    /// - Returns: 讀出的值
    /// - Throws: 內容和型別不符時拋出 `ParityFixtureError.unreadable`
    func decode<Value: Decodable>(
        _ type: Value.Type,
        from data: Data,
        subject: some ParitySubjectProtocol
    ) throws(ParityFixtureError) -> Value {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw .unreadable(subject: subject.name, reason: "\(error)")
        }
    }

    /// 寫成 JSON 內容，欄位依名稱排序，重錄才不會產生無意義的差異
    ///
    /// - Parameters:
    ///   - value: 要寫出的值
    ///   - subject: 所屬主題，寫進錯誤
    /// - Returns: JSON 內容
    /// - Throws: 無法寫出時拋出 `ParityFixtureError.unreadable`
    func encode(
        _ value: some Encodable,
        subject: some ParitySubjectProtocol
    ) throws(ParityFixtureError) -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        do {
            return try encoder.encode(value)
        } catch {
            throw .unreadable(subject: subject.name, reason: "\(error)")
        }
    }

    /// 轉成可以逐欄比對的節點，經過和對照檔相同的寫出與讀入
    ///
    /// - Parameters:
    ///   - value: 要轉換的值
    ///   - subject: 所屬主題，寫進錯誤
    /// - Returns: JSON 節點
    /// - Throws: 無法轉換時拋出 `ParityFixtureError.unreadable`
    func json(
        of value: some Encodable,
        subject: some ParitySubjectProtocol
    ) throws(ParityFixtureError) -> ParityJSON {
        try decode(ParityJSON.self, from: encode(value, subject: subject), subject: subject)
    }
}
