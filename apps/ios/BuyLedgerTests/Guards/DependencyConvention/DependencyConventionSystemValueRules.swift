//
//  DependencyConventionSystemValueRules.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

/// 檢查組裝根以外的程式碼不讀取系統的時間、曆法、時區、語系、時鐘與隨機識別碼
///
/// 單元測試使用固定的時間、曆法、時區與語系；暫存目錄的名稱與效能量測可以使用隨機識別碼與系統時鐘
///
/// - Note: 省略型別的寫法 (如 `locale: .current`) 看不到型別，以前面的型別、參數標籤或屬性名稱判斷；
///   名稱與曆法、時區、語系或時鐘無關時不算，例如 `style: .continuous`
enum DependencyConventionSystemValueRules {}

// MARK: - Nested Types

private extension DependencyConventionSystemValueRules {

    /// 一種系統值的讀取寫法
    struct Pattern: Sendable {

        /// 比對讀取寫法的正規表示式，同一個位置只有一條會命中
        let expressions: [String]

        /// 命中時回報的規則句
        let reason: String

        /// 單元測試是否也不能讀取
        let appliesToUnitTests: Bool
    }
}

// MARK: - Computed Properties

private extension DependencyConventionSystemValueRules {

    /// 唯一可以讀取系統值的檔案，相對於 App 正式程式碼的根目錄
    static var compositionRootPath: String {
        "App/AppPlatform.swift"
    }

    /// 省略型別的 `.now`，前面是賦值、標籤、括號、運算子或 `return`；接在值後面的 `clock.now` 不算
    ///
    /// - Note: 系統時鐘的時刻 (`Instant = .now`、`duration(to: .now)`) 屬於時鐘的規則，單元測試可以使用
    static var implicitNowExpression: String {
        #"(?<!\bInstant )(?<!\bduration\(to)(?:[=:(,\[{&|+-]\s*|[?<>]\s+|\breturn\s+)\.now\b(?!\()"#
    }

    /// 名稱與省略型別的值之間的寫法：標籤、括號、賦值、比較或 `??`，
    /// 中間可以隔著同一個引數內的 `??` 或三元運算式
    ///
    /// - Note: 三元運算式的冒號前面有空格，和另一個參數標籤的冒號不同
    static var implicitMemberConnector: String {
        #"[?!]?\s*(?:[:({]|[!=]?=|\?\?)\s*\{?\s*(?:return\s+)?(?:[^,;(){}\n]*(?:\?|\s:)\s+)?\.\s*"#
    }

    /// 省略型別的 `.current`，前面是曆法、時區、語系的型別或以它們結尾的名稱
    static var implicitRegionalSettingExpression: String {
        #"\b(?:(?:[a-z]\w*)?(?:Calendar|TimeZone|Locale)|calendar|timeZone|locale)"#
            + implicitMemberConnector
            + #"current\b"#
    }

    /// 省略型別的 `.continuous` 與 `.suspending`，前面是時鐘的型別或以 `clock` 結尾的名稱
    static var implicitClockExpression: String {
        #"\b\w*[Cc]lock(?:<[^<>\n]*>)?"# + implicitMemberConnector + #"(?:continuous|suspending)\b"#
    }

    /// 要找出的讀取寫法
    static var patterns: [Pattern] {
        [
            Pattern(
                expressions: [
                    #"\bDate\s*(?:(?:[?!]?\s*=\s*)?\.init\s*)?\(\s*(?:\)|timeIntervalSinceNow\b)"#,
                    #"\bDate\s*\.\s*now\b"#,
                    implicitNowExpression,
                ],
                reason: "不得讀取系統時間，時間由 init 傳入",
                appliesToUnitTests: true
            ),
            Pattern(
                expressions: [
                    #"\b(?:Calendar|TimeZone|Locale)\s*\.\s*current\b"#,
                    #"(?:\b(?:Calendar|TimeZone|Locale)\s*)?\.\s*autoupdatingCurrent\b"#,
                    #"\bLocale\s*\.\s*preferredLanguages\b"#,
                    implicitRegionalSettingExpression,
                    // 環境值的 key path 與值以逗號分開
                    #"\\[\w.]*\.(?:calendar|timeZone|locale)\s*,\s*\.\s*current\b"#,
                    // 參數標籤看不出是時區或語系的系統方法
                    #"\bdateComponents\s*\(\s*in\s*:\s*\.\s*current\b"#,
                    #"\b(?:lowercased|uppercased|capitalized)\s*\(\s*with\s*:\s*\.\s*current\b"#,
                ],
                reason: "不得讀取系統的曆法、時區或語系，由 init 傳入",
                appliesToUnitTests: true
            ),
            Pattern(
                expressions: [
                    #"\b(?:Continuous|Suspending)Clock\s*(?:(?:=\s*)?\.init\s*)?\(\s*\)"#,
                    #"\b(?:Continuous|Suspending)Clock\s*\.\s*now\b"#,
                    #"\bInstant = \.now\b|\bduration\(to: \.now\b"#,
                    implicitClockExpression,
                ],
                reason: "不得建立系統時鐘，時鐘由 init 傳入",
                appliesToUnitTests: false
            ),
            Pattern(
                expressions: [
                    #"\bUUID\s*(?:(?:[?!]?\s*=\s*)?\.init\s*)?\(\s*\)"#,
                    #"\.\s*random\s*\(|\bSystemRandomNumberGenerator\b"#,
                ],
                reason: "不得產生隨機的識別碼或數值，由 init 傳入",
                appliesToUnitTests: false
            ),
        ]
    }
}

// MARK: - Internal Method

extension DependencyConventionSystemValueRules {

    /// 找出讀取系統值的位置，組裝根不檢查
    ///
    /// - Parameter file: 要檢查的 App 或單元測試原始碼
    /// - Returns: 讀取系統值的違規
    static func violations(in file: DependencyScanFile) -> [DependencyScanViolation] {
        if file.sourceTree == .production, file.relativePath == compositionRootPath {
            return []
        }
        let source = DependencyConventionLexing.blankedCommentsAndStrings(in: file.contents)
        let applicablePatterns = patterns.filter {
            file.sourceTree == .production || $0.appliesToUnitTests
        }
        return applicablePatterns.flatMap { pattern in
            pattern.expressions
                .flatMap { DependencyConventionMatching.matches($0, in: source) }
                .map {
                    DependencyConventionRules.violation(
                        in: file,
                        source: source,
                        range: $0.range,
                        reason: pattern.reason
                    )
                }
        }
    }
}
