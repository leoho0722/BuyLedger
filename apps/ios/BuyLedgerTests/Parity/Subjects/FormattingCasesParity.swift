//
//  FormattingCasesParity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

@testable import BuyLedger

/// 顯示格式的案例表：金額、百分比、數字、日期與名稱在正體中文與英文顯示的文字
///
/// - Note: 直接寫在 View 或 `ViewState` 內的樣式沒有可以呼叫的函式，在這裡以相同的欄位組出；修改那些樣式時要一起改
struct FormattingCasesParity {

    // MARK: - Properties

    /// 主題名稱
    let name = "formatting-cases"

    /// 輸入含超過公式位數上限的金額，所以不檢查公式的輸入規則
    let appliesInputRules = false
}

// MARK: - Nested Types

extension FormattingCasesParity {

    /// 顯示樣式，每一種都有畫面使用
    enum Style: String, Codable {

        /// 新台幣金額
        case twd

        /// 正數與零都有 `+` 的新台幣金額，用在訂單獲利與無卡補款
        case twdAlwaysSigned

        /// 零沒有正負號的新台幣金額，用在總覽的本月獲利
        case twdSignedExceptZero

        /// 固定加上 `-` 的新台幣金額，用在無卡折抵
        case twdDeduction

        /// 由浮點數轉換的新台幣金額，用在走勢圖的說明
        case twdFromDouble

        /// 任意幣別的金額，用在訂單明細的小計
        case currency

        /// 收款與獲利的朗讀文字
        case revenueAndProfit

        /// 月目標的進度與金額
        case goalProgress

        /// 百分比，小數位數由案例指定
        case percent

        /// 由浮點數轉換的百分比，用在開團的收款進度
        case percentFromDouble

        /// 說明文字裡最多一位小數的百分比
        case percentUpToOneFractionDigit

        /// 以百分數提供的百分比，小數位數由案例指定，用在報價的預估毛利率
        case percentPoints

        /// 不能編輯的費用比例，先取到百分比的兩位小數
        case feePercent

        /// 帶箭頭的百分比，用在分析的成長率
        case trendPercent

        /// 和上個月比較，箭頭與百分比
        case monthOverMonthArrow

        /// 和上個月比較，帶正負號的百分比
        case monthOverMonthPercent

        /// 和上個月比較，帶正負號的百分點
        case monthOverMonthPoints

        /// 有千分位的數字，小數位數由案例指定
        case number

        /// 固定四位小數的匯率
        case rate

        /// 有千分位的數字，小數位數是系統的預設，用在衝突畫面
        case defaultNumber

        /// 輸入欄的數字，沒有千分位，小數位數由案例指定
        case inputNumber

        /// 說明文字裡最多一位小數的數字
        case numberUpToOneFractionDigit

        /// 有千分位的筆數
        case count

        /// 字串資源裡的筆數，只取數字的部分
        case countInText

        /// 已完成與全部的筆數
        case progressCount

        /// 月與日
        case monthDay

        /// 縮寫的月與日，用在開團的日期
        case shortDate

        /// 縮寫的月、日與時間，用在開團提醒
        case shortDateTime

        /// 縮寫的月、日與星期，用在開團清單
        case shortDateWeekday

        /// 匯率的更新時間，二十四小時制的月日與時分
        case rateTime

        /// 同一年的日期標題
        case dayTitle

        /// 其他年份的日期標題
        case dayTitleWithYear

        /// 開團清單的月份標題
        case yearMonthTitle

        /// 開團清單的年份標題
        case yearTitle

        /// 開團清單年份之下的月份標題
        case monthTitle

        /// 總覽標題上方的日期
        case overviewDate

        /// 完整的日期與時間
        case fullTimestamp

        /// 以頓號連接的名稱
        case names

        /// 以頓號連接並略過空白的名稱
        case namesOmittingBlank

        /// 以「和」連接的項目，用在付款方式的分類
        case conjunction

        /// 幣別的名稱或代碼
        case currencyName

        /// 幣別選擇器搜尋用的完整名稱
        case currencySearchName

        /// 熱度圖由週一到週日的星期縮寫，以空格連接
        case weekdayInitials
    }

    /// Android 顯示的文字和 iOS 不同的語言；只有日期可以有差異，而且只能差在空白與標點
    struct AndroidDifference: Codable {

        /// 有差異的語言，寫法和 `Expected` 的欄位名稱相同
        var language: String

        /// Android 顯示的文字
        var text: String

        /// 不和 iOS 相同的理由
        var reason: String
    }

    /// 案例輸入；只寫出樣式需要的欄位，金額、比值、筆數與時間沒有值時代表讀不懂或沒有資料
    struct Input: Codable {

        /// 顯示樣式
        var style: Style

        /// 金額、比值或數字
        var decimal: CanonicalDecimal?

        /// 收款與獲利的獲利
        var profit: CanonicalDecimal?

        /// 浮點數，寫成能讀回同一個值的字串
        var double: String?

        /// 筆數、已完成的筆數，或月目標的整數百分比
        var count: Int?

        /// 全部的筆數
        var total: Int?

        /// 最少的小數位數
        var minimumFractionDigits: Int?

        /// 最多的小數位數
        var maximumFractionDigits: Int?

        /// 幣別代碼
        var currencyCode: String?

        /// 要連接的名稱
        var names: [String]?

        /// 時間
        var epochMillis: EpochMilliseconds?

        /// 判定日期採用的時區；可以是系統不認得的時區
        var timeZone: String?

        /// Android 的差異；沒有差異時不寫
        var androidDifferences: [AndroidDifference]?
    }

    /// 案例結果
    struct Expected: Codable {

        /// 正體中文顯示的文字
        var traditionalChinese: String

        /// 英文顯示的文字
        var english: String

        /// 以語言代碼當欄位名稱
        enum CodingKeys: String, CodingKey {

            /// 正體中文
            case traditionalChinese = "zh-Hant"

            /// 英文
            case english = "en"
        }
    }
}

// MARK: - ParitySubjectProtocol

extension FormattingCasesParity: ParitySubjectProtocol {

    /// 依金額、百分比、數字、日期與名稱的順序
    var cases: [ParityCase<Input>] {
        amountCases + percentCases + numberCases + dateCases + nameCases
    }

    /// 以現行的顯示格式產生兩種語言的文字
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 兩種語言的文字
    /// - Throws: 缺少樣式需要的欄位或內容無法轉換時拋出 `ParityFixtureError.invalidInput`
    func evaluate(_ input: Input) throws(ParityFixtureError) -> Expected {
        Expected(
            traditionalChinese: try text(
                of: input,
                locale: AppLanguage.traditionalChinese.locale
            ),
            english: try text(of: input, locale: AppLanguage.english.locale)
        )
    }
}

// MARK: - Private Method

private extension FormattingCasesParity {

    /// 新台幣與其他幣別的金額案例
    var amountCases: [ParityCase<Input>] {
        let amounts: [(name: String, value: CanonicalDecimal?)] = [
            ("zero", "0"),
            ("hundreds", "999"),
            ("thousands", "1234"),
            ("millions", "1234567"),
            ("negative", "-1234"),
            ("fraction below half", "1234.49"),
            ("half to even down", "1234.5"),
            ("half to even up", "1235.5"),
            ("negative half to even up", "-1235.5"),
            ("rounds to zero", "0.4"),
            ("half rounds to zero", "0.5"),
            ("negative rounds to zero", "-0.4"),
            ("largest", "99999999999999999999999999999999999999"),
            ("smallest", "-99999999999999999999999999999999999999"),
            ("missing", nil),
        ]
        let styles: [Style] = [.twd, .twdAlwaysSigned, .twdSignedExceptZero, .twdDeduction]
        let twdCases: [ParityCase<Input>] = styles.flatMap { style in
            amounts.map { makeCase($0.name, Input(style: style, decimal: $0.value)) }
        }
        let doubles = ["0", "1234.5", "1235.5", "12345.678", "-850.25", "-0.4", "99999.5", "1e15"]
        let doubleCases: [ParityCase<Input>] = doubles.map {
            makeCase($0, Input(style: .twdFromDouble, double: $0))
        }
        return twdCases + doubleCases + currencyCases + combinedAmountCases
    }

    /// 任意幣別的案例：每一種符號各一筆，沒有符號的幣別顯示代碼
    var currencyCases: [ParityCase<Input>] {
        let codes = [
            "AUD", "BRL", "CAD", "CHF", "CNY", "EUR", "GBP", "HKD", "ILS", "INR", "JPY", "KRW",
            "MXN", "MYR", "NZD", "PHP", "SAR", "SGD", "THB", "TWD", "USD", "VND", "XAF", "XCD",
            "XCG", "XOF", "XPF", "XYZ",
        ]
        let amounts: [(name: String, value: CanonicalDecimal?)] = [
            ("zero", "0"),
            ("negative", "-1234"),
            ("negative rounds to zero", "-0.4"),
            ("missing", nil),
        ]
        let codeCases: [ParityCase<Input>] = codes.map {
            makeCase($0, Input(style: .currency, decimal: "1234.5", currencyCode: $0))
        }
        let boundaryCodes = ["CHF", "JPY"]
        let boundaryCases: [ParityCase<Input>] = boundaryCodes.flatMap { code in
            amounts.map { amount in
                makeCase(
                    "\(code) \(amount.name)",
                    Input(style: .currency, decimal: amount.value, currencyCode: code)
                )
            }
        }
        return codeCases + boundaryCases
    }

    /// 由兩個值組成的金額案例
    var combinedAmountCases: [ParityCase<Input>] {
        [
            makeCase("gain", Input(style: .revenueAndProfit, decimal: "1000", profit: "200")),
            makeCase("loss", Input(style: .revenueAndProfit, decimal: "1000", profit: "-200")),
            makeCase("zero", Input(style: .revenueAndProfit, decimal: "0", profit: "0")),
            makeCase("missing revenue", Input(style: .revenueAndProfit, profit: "200")),
            makeCase("missing profit", Input(style: .revenueAndProfit, decimal: "1000")),
            makeCase("missing both", Input(style: .revenueAndProfit)),
            makeCase("half", Input(style: .goalProgress, decimal: "80000", count: 50)),
            makeCase("zero", Input(style: .goalProgress, decimal: "0", count: 0)),
            makeCase("fraction goal", Input(style: .goalProgress, decimal: "12345.67", count: 100)),
            makeCase("missing goal", Input(style: .goalProgress, count: 0)),
        ]
    }

    /// 百分比與變化的案例
    var percentCases: [ParityCase<Input>] {
        let wholeRatios: [CanonicalDecimal?] = ["0", "0.005", "0.015", "0.565", "-0.004", "1", nil]
        let oneDigitRatios: [CanonicalDecimal?] = [
            "0", "0.123", "-0.123", "0.1225", "0.1235", "0.0005", "-0.0001", "1", "12.3456",
            "123456.789", nil,
        ]
        let twoDigitRatios: [CanonicalDecimal?] = [
            "0", "0.03", "0.015", "0.0125", "0.01245", "0.01255", "1", nil,
        ]
        let ratioCases: [ParityCase<Input>] =
            makeCases(wholeRatios, style: .percent, fractionDigits: 0...0)
            + makeCases(oneDigitRatios, style: .percent, fractionDigits: 1...1)
            + makeCases(twoDigitRatios, style: .percent, fractionDigits: 0...2)

        let doubles = [
            "0", "0.005", "0.015", "0.125", "0.235", "0.265", "0.3333333333333333", "0.565", "1",
            "1.5",
        ]
        let doubleCases: [ParityCase<Input>] = doubles.map {
            var input = Input(style: .percentFromDouble, double: $0)
            input.minimumFractionDigits = 0
            input.maximumFractionDigits = 0
            return makeCase($0, input)
        }

        let changes: [CanonicalDecimal?] = [
            "0", "0.1234", "-0.1234", "0.1225", "-0.0001", "1.5", "12.345", nil,
        ]
        let changeStyles: [Style] = [
            .trendPercent, .monthOverMonthArrow, .monthOverMonthPercent, .monthOverMonthPoints,
        ]
        let changeCases: [ParityCase<Input>] = changeStyles.flatMap {
            makeCases(changes, style: $0)
        }
        return ratioCases
            + doubleCases
            + makeCases(["0", "0.015", "1"], style: .percentUpToOneFractionDigit)
            + percentPointCases
            + changeCases
    }

    /// 數值已經是百分數的案例；費用比例剛好一半時的捨入和毛利率不同
    var percentPointCases: [ParityCase<Input>] {
        let margins: [CanonicalDecimal?] = [
            "0", "30.38", "30.35", "30.45", "-7.86", "-0.04", "100", "1234.56", nil,
        ]
        let fees: [CanonicalDecimal?] = [
            "0", "5", "2.5", "2.25", "3.664", "3.665", "3.675", "100", nil,
        ]
        return makeCases(margins, style: .percentPoints, fractionDigits: 1...1)
            + makeCases(fees, style: .feePercent)
    }

    /// 數字與筆數的案例
    var numberCases: [ParityCase<Input>] {
        let rates: [CanonicalDecimal?] = [
            "0", "1", "0.00005", "0.00015", "0.0316", "32.5", "1234.56789", nil,
        ]
        let numbers: [CanonicalDecimal?] = [
            "0", "1234.5", "-12.5", "1234567.891", "0.1234565", "0.1234575", nil,
        ]
        let decimalCases: [ParityCase<Input>] =
            makeCases(rates, style: .rate)
            + makeCases(["100", "1000", "10000"], style: .number, fractionDigits: 0...0)
            + makeCases(numbers, style: .defaultNumber)
            + makeCases(["1.5"], style: .numberUpToOneFractionDigit)
        let inputCases: [ParityCase<Input>] =
            makeCases(["0", "1234.5", "1234567"], style: .inputNumber, fractionDigits: 0...0)
            + makeCases(
                ["3", "1234.5", "12.345", "12.355"],
                style: .inputNumber,
                fractionDigits: 0...2
            )
            + makeCases(["3", "1.5", "1234.567"], style: .inputNumber, fractionDigits: 2...2)

        let counts = [0, 999, 1_234, 1_234_567]
        let countCases: [ParityCase<Input>] = counts.map {
            makeCase("\($0)", Input(style: .count, count: $0))
        }
        let progressCases = [
            makeCase("missing", Input(style: .count)),
            makeCase("thousands", Input(style: .countInText, count: 1_234)),
            makeCase("nothing", Input(style: .progressCount, count: 0, total: 0)),
            makeCase("partial", Input(style: .progressCount, count: 2, total: 5)),
            makeCase("thousands", Input(style: .progressCount, count: 1_234, total: 5_678)),
        ]
        return decimalCases + inputCases + countCases + progressCases
    }

    /// 日期與時間的案例：每一種樣式都有跨日的時區，再補上各月份、星期與時段
    var dateCases: [ParityCase<Input>] {
        let styles: [Style] = [
            .monthDay, .shortDate, .shortDateTime, .shortDateWeekday, .rateTime, .dayTitle,
            .dayTitleWithYear, .yearMonthTitle, .yearTitle, .monthTitle, .overviewDate,
            .fullTimestamp,
        ]
        let moments: [(time: EpochMilliseconds, timeZone: String)] = [
            ("2026-03-01T09:05:07.000+08:00", "Asia/Taipei"),
            ("2025-12-31T23:59:59.999+08:00", "Asia/Taipei"),
            // 同一個時刻在不同的時區是不同的年份
            ("2025-12-31T16:30:00.000+00:00", "Asia/Taipei"),
            ("2025-12-31T16:30:00.000+00:00", "UTC"),
            ("2025-12-31T10:30:00.000+00:00", "Pacific/Kiritimati"),
            ("2026-01-01T10:30:00.000+00:00", "Pacific/Pago_Pago"),
            // 日光節約時間
            ("2026-07-04T03:30:00.000+00:00", "America/New_York"),
        ]
        let momentCases: [ParityCase<Input>] = styles.flatMap { style in
            moments.map { makeCase($0.time, style: style, timeZone: $0.timeZone) }
        }

        // 從 1 月 15 日起每次加 31 天，剛好落在十二個月份
        let months = times(from: "2026-01-15T12:00:00.000+08:00", count: 12, hoursApart: 31 * 24)
        let weekdays = times(from: "2026-03-01T12:00:00.000+08:00", count: 7, hoursApart: 24)
        let hours = times(from: "2026-04-26T00:30:00.000+08:00", count: 24, hoursApart: 1)
        let seriesCases: [ParityCase<Input>] =
            months.map { makeCase($0, style: .shortDate) }
            + months.map { makeCase($0, style: .dayTitle) }
            + weekdays.map { makeCase($0, style: .shortDateWeekday) }
            + weekdays.map { makeCase($0, style: .overviewDate) }
            + hours.map { makeCase($0, style: .shortDateTime) }
        let unavailableCases: [ParityCase<Input>] = [
            makeCase("missing", Input(style: .rateTime, timeZone: "Asia/Taipei")),
            // 系統不認得的時區
            makeCase("2026-03-01T09:05:07.000+08:00", style: .dayTitle, timeZone: "Mars/Phobos"),
            makeCase(
                "2026-03-01T09:05:07.000+08:00",
                style: .dayTitleWithYear,
                timeZone: "Mars/Phobos"
            ),
        ]
        return momentCases + seriesCases + unavailableCases
    }

    /// 名稱的案例
    var nameCases: [ParityCase<Input>] {
        let lists: [(name: String, names: [String])] = [
            ("none", []),
            ("one", ["服飾"]),
            ("three", ["服飾", "Figure", "公仔"]),
            ("blank items", [" 服飾 ", "", "\u{3000}", "公仔\n"]),
        ]
        let styles: [Style] = [.names, .namesOmittingBlank]
        let listCases: [ParityCase<Input>] = styles.flatMap { style in
            lists.map { makeCase($0.name, Input(style: style, names: $0.names)) }
        }
        let conjunctionCases = [
            makeCase("one", Input(style: .conjunction, names: ["無卡"])),
            makeCase("two", Input(style: .conjunction, names: ["Cardless", "Bank Transfer"])),
        ]
        let codes = [
            "TWD", "JPY", "KRW", "USD", "EUR", "CNY", "HKD", "GBP", "AUD", "CAD", "SGD", "THB",
            "XYZ",
        ]
        let currencyStyles: [Style] = [.currencyName, .currencySearchName]
        let currencyNameCases: [ParityCase<Input>] = currencyStyles.flatMap { style in
            codes.map { makeCase($0, Input(style: style, currencyCode: $0)) }
        }
        let weekdayCase = makeCase("from Monday", Input(style: .weekdayInitials))
        return listCases + conjunctionCases + currencyNameCases + [weekdayCase]
    }

    /// 建立案例，名稱前面加上樣式
    ///
    /// - Parameters:
    ///   - name: 案例名稱，在同一種樣式內不重複
    ///   - input: 案例輸入
    /// - Returns: 案例
    func makeCase(_ name: String, _ input: Input) -> ParityCase<Input> {
        ParityCase(name: "\(input.style.rawValue) \(name)", input: input)
    }

    /// 建立日期案例，名稱是 UTC 時間與時區
    ///
    /// - Parameters:
    ///   - time: 要顯示的時間
    ///   - style: 顯示樣式
    ///   - timeZone: 判定日期採用的時區
    /// - Returns: 案例
    func makeCase(
        _ time: EpochMilliseconds,
        style: Style,
        timeZone: String = "Asia/Taipei"
    ) -> ParityCase<Input> {
        makeCase(
            "\(time.date.formatted(.iso8601)) in \(timeZone)",
            Input(style: style, epochMillis: time, timeZone: timeZone)
        )
    }

    /// 為每個數值建立案例，名稱是數值與小數位數
    ///
    /// - Parameters:
    ///   - values: 比值或數字；讀不懂時為 `nil`
    ///   - style: 顯示樣式
    ///   - fractionDigits: 最少與最多的小數位數；樣式已經固定位數時為 `nil`
    /// - Returns: 依 `values` 順序的案例
    func makeCases(
        _ values: [CanonicalDecimal?],
        style: Style,
        fractionDigits: ClosedRange<Int>? = nil
    ) -> [ParityCase<Input>] {
        values.map { value in
            var input = Input(style: style, decimal: value)
            var name = value?.text ?? "missing"
            if let fractionDigits {
                input.minimumFractionDigits = fractionDigits.lowerBound
                input.maximumFractionDigits = fractionDigits.upperBound
                name += " with \(fractionDigits.lowerBound) to \(fractionDigits.upperBound) digits"
            }
            return makeCase(name, input)
        }
    }

    /// 產生間隔固定的一串時間
    ///
    /// - Parameters:
    ///   - start: 第一個時間
    ///   - count: 數量
    ///   - hoursApart: 相鄰兩個時間相差的小時
    /// - Returns: 由早到晚的時間
    func times(
        from start: EpochMilliseconds,
        count: Int64,
        hoursApart: Int64
    ) -> [EpochMilliseconds] {
        (0..<count).map { EpochMilliseconds(start.value + $0 * hoursApart * 3_600_000) }
    }

    /// 以現行的顯示格式產生一種語言的文字
    ///
    /// - Parameters:
    ///   - input: 案例輸入
    ///   - locale: App 語言的 `locale`
    /// - Returns: 畫面顯示的文字
    /// - Throws: 缺少樣式需要的欄位或內容無法轉換時拋出 `ParityFixtureError.invalidInput`
    func text(of input: Input, locale: Locale) throws(ParityFixtureError) -> String {
        let decimal = input.decimal?.value
        switch input.style {
        case .twd:
            return OptionalPlaceholderFormatStyle(.twd(locale: locale)).format(decimal)

        case .twdAlwaysSigned:
            return OptionalPlaceholderFormatStyle(
                .twd(locale: locale).sign(strategy: .always(showZero: true))
            )
            .format(decimal)

        case .twdSignedExceptZero:
            return OptionalPlaceholderFormatStyle(
                .twd(locale: locale).sign(strategy: .always(showZero: false))
            )
            .format(decimal)

        case .twdDeduction:
            return OptionalPlaceholderFormatStyle(LeadingMinusFormatStyle(.twd(locale: locale)))
                .format(decimal)

        case .twdFromDouble:
            let amount = Decimal(try double(of: input))
            return amount.formatted(.twd(locale: locale))

        case .currency:
            let code = try required(input.currencyCode, "currencyCode")
            return OptionalPlaceholderFormatStyle(
                Decimal.FormatStyle.Currency(code: code, locale: locale)
                    .precision(.fractionLength(0))
            )
            .format(decimal)

        case .revenueAndProfit:
            return RevenueAndProfitFormatStyle(locale: locale)
                .format(.init(revenue: decimal, profit: input.profit?.value))

        case .goalProgress:
            let percent = try required(input.count, "count")
            return percent.formatted(.goalProgress(goal: decimal, locale: locale))

        case .percent:
            let digits = try fractionDigits(of: input)
            return OptionalPlaceholderFormatStyle(
                Decimal.FormatStyle.Percent(locale: locale).precision(.fractionLength(digits))
            )
            .format(decimal)

        case .percentFromDouble:
            let ratio = Decimal(try double(of: input))
            let digits = try fractionDigits(of: input)
            return ratio.formatted(.percent.precision(.fractionLength(digits)).locale(locale))

        case .percentUpToOneFractionDigit:
            let ratio = NSDecimalNumber(decimal: try required(decimal, "decimal")).doubleValue
            return ratio.formatted(.percentUpToOneFractionDigit(locale: locale))

        case .percentPoints:
            let digits = try fractionDigits(of: input)
            return OptionalPlaceholderFormatStyle(
                Decimal.FormatStyle.Percent(locale: locale).precision(.fractionLength(digits))
            )
            .format(decimal.map { $0 / 100 })

        case .feePercent:
            return OrderEditFee(name: "", calculation: .rate, value: decimal)
                .valueText(locale: locale)

        case .trendPercent:
            return OptionalPlaceholderFormatStyle(.trendArrowPercent(locale: locale))
                .format(decimal)

        case .monthOverMonthArrow:
            return MonthOverMonthFormatStyle(.arrowPercent, locale: locale).format(decimal)

        case .monthOverMonthPercent:
            return MonthOverMonthFormatStyle(.signedPercent, locale: locale).format(decimal)

        case .monthOverMonthPoints:
            return MonthOverMonthFormatStyle(.signedPoints, locale: locale).format(decimal)

        case .number:
            let digits = try fractionDigits(of: input)
            return OptionalPlaceholderFormatStyle(
                Decimal.FormatStyle(locale: locale).precision(.fractionLength(digits))
            )
            .format(decimal)

        case .rate:
            return OptionalPlaceholderFormatStyle(
                Decimal.FormatStyle(locale: locale).precision(.fractionLength(4))
            )
            .format(decimal)

        case .defaultNumber:
            return OptionalPlaceholderFormatStyle(Decimal.FormatStyle(locale: locale))
                .format(decimal)

        case .inputNumber:
            let digits = try fractionDigits(of: input)
            return OptionalPlaceholderFormatStyle(
                Decimal.FormatStyle(locale: locale)
                    .precision(.fractionLength(digits))
                    .grouping(.never)
            )
            .format(decimal)

        case .numberUpToOneFractionDigit:
            let value = NSDecimalNumber(decimal: try required(decimal, "decimal")).doubleValue
            return value.formatted(.number.precision(.fractionLength(0...1)).locale(locale))

        case .count:
            return OptionalPlaceholderFormatStyle(IntegerFormatStyle<Int>.number.locale(locale))
                .format(input.count)

        case .countInText:
            let count = try required(input.count, "count")
            let text = AppLanguage.resolve(
                LocalizedStringResource(
                    "customers.list.label.orderCount",
                    defaultValue: "\(count)"
                ),
                locale: locale
            )
            // 兩種語言都是數字在前，空格之後是單位
            return String(text.prefix { $0 != " " })

        case .progressCount:
            let done = try required(input.count, "count")
            let total = try required(input.total, "total")
            return done.formatted(.progressCount(total: total))

        case .monthDay:
            return try dateText(
                of: input,
                style: .dateTime.month(.defaultDigits).day(.defaultDigits).locale(locale)
            )

        case .shortDate:
            return try dateText(
                of: input,
                style: .dateTime.month(.abbreviated).day().locale(locale)
            )

        case .shortDateTime:
            return try dateText(
                of: input,
                style: .dateTime.month(.abbreviated).day().hour().minute().locale(locale)
            )

        case .shortDateWeekday:
            let calendar = try makeCalendar(for: input)
            return OptionalPlaceholderFormatStyle(
                .monthDayWeekday(calendar: calendar, locale: locale)
            )
            .format(input.epochMillis?.date)

        case .rateTime:
            let timeZone = try makeCalendar(for: input).timeZone
            return OptionalPlaceholderFormatStyle(
                .monthDayTime(timeZone: timeZone, locale: locale)
            )
            .format(input.epochMillis?.date)

        case .dayTitle:
            let date = try required(input.epochMillis?.date, "epochMillis")
            return OrderDateSectionTitleFormatStyle(
                timeZone: try timeZone(of: input),
                locale: locale
            )
            .format(.sameYear(date))

        case .dayTitleWithYear:
            let date = try required(input.epochMillis?.date, "epochMillis")
            return OrderDateSectionTitleFormatStyle(
                timeZone: try timeZone(of: input),
                locale: locale
            )
            .format(.otherYear(date))

        case .yearMonthTitle:
            let date = try required(input.epochMillis?.date, "epochMillis")
            let title = CampaignSectionTitle(kind: .yearMonth, date: date)
            return try campaignTitleText(title, of: input, locale: locale)

        case .yearTitle:
            let date = try required(input.epochMillis?.date, "epochMillis")
            let title = CampaignSectionTitle(kind: .year, date: date)
            return try campaignTitleText(title, of: input, locale: locale)

        case .monthTitle:
            let date = try required(input.epochMillis?.date, "epochMillis")
            let title = CampaignSectionTitle(kind: .month, date: date)
            return try campaignTitleText(title, of: input, locale: locale)

        case .overviewDate:
            return try dateText(
                of: input,
                style: .dateTime.locale(locale).month(.wide).day(.defaultDigits).weekday(.wide)
            )

        case .fullTimestamp:
            let timeZone = try makeCalendar(for: input).timeZone
            return OptionalPlaceholderFormatStyle(
                .fullTimestamp(timeZone: timeZone, locale: locale)
            )
            .format(input.epochMillis?.date)

        case .names:
            let names = try required(input.names, "names")
            return names.formatted(.ideographicCommaList(omitsBlank: false))

        case .namesOmittingBlank:
            let names = try required(input.names, "names")
            return names.formatted(.ideographicCommaList(omitsBlank: true))

        case .conjunction:
            let names = try required(input.names, "names")
            return names.formatted(.list(type: .and).locale(locale))

        case .currencyName:
            let code = try required(input.currencyCode, "currencyCode")
            return code.formatted(.currencyName(locale: locale))

        case .currencySearchName:
            let code = try required(input.currencyCode, "currencyCode")
            return CurrencyDisplayName.localizedName(code: code, locale: locale)

        case .weekdayInitials:
            return InsightsHeatmap(cells: [:], maxCount: 1)
                .weekdayLabels(locale: locale)
                .joined(separator: " ")
        }
    }

    /// 以案例的時區顯示直接寫在畫面內的日期樣式
    ///
    /// - Parameters:
    ///   - input: 案例輸入
    ///   - style: 日期的欄位與 `locale`
    /// - Returns: 日期的文字；沒有時間時為「—」
    /// - Throws: 時區不存在時拋出 `ParityFixtureError.invalidInput`
    func dateText(
        of input: Input,
        style: Date.FormatStyle
    ) throws(ParityFixtureError) -> String {
        var style = style
        style.calendar = try makeCalendar(for: input)
        style.timeZone = style.calendar.timeZone
        return OptionalPlaceholderFormatStyle(style).format(input.epochMillis?.date)
    }

    /// 顯示開團清單的月份或年份標題
    ///
    /// - Parameters:
    ///   - title: 標題的內容
    ///   - input: 案例輸入
    ///   - locale: App 語言的 `locale`
    /// - Returns: 標題的文字
    /// - Throws: 時區不存在時拋出 `ParityFixtureError.invalidInput`
    func campaignTitleText(
        _ title: CampaignSectionTitle,
        of input: Input,
        locale: Locale
    ) throws(ParityFixtureError) -> String {
        // 現在時間只決定日標題是不是今天或昨天，月份與年份標題用不到
        CampaignSectionTitleFormatStyle(
            now: .distantPast,
            calendar: try makeCalendar(for: input),
            locale: locale
        )
        .format(title)
    }

    /// 建立案例採用的行事曆，一律是西曆
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 使用案例時區的西曆
    /// - Throws: 時區不存在時拋出 `ParityFixtureError.invalidInput`
    func makeCalendar(for input: Input) throws(ParityFixtureError) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try required(try timeZone(of: input), "timeZone")
        return calendar
    }

    /// 讀出案例的時區
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 時區；系統不認得時為 `nil`
    /// - Throws: 沒有這個欄位時拋出 `ParityFixtureError.invalidInput`
    func timeZone(of input: Input) throws(ParityFixtureError) -> TimeZone? {
        TimeZone(identifier: try required(input.timeZone, "timeZone"))
    }

    /// 讀出案例的浮點數
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 浮點數
    /// - Throws: 沒有這個欄位或不是浮點數時拋出 `ParityFixtureError.invalidInput`
    func double(of input: Input) throws(ParityFixtureError) -> Double {
        try required(input.double.flatMap { Double($0) }, "double")
    }

    /// 讀出案例指定的小數位數
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 最少與最多的小數位數
    /// - Throws: 沒有指定位數時拋出 `ParityFixtureError.invalidInput`
    func fractionDigits(of input: Input) throws(ParityFixtureError) -> ClosedRange<Int> {
        let minimum = try required(input.minimumFractionDigits, "minimumFractionDigits")
        let maximum = try required(input.maximumFractionDigits, "maximumFractionDigits")
        return minimum...maximum
    }

    /// 取得樣式需要的欄位
    ///
    /// - Parameters:
    ///   - value: 欄位的值
    ///   - field: 欄位名稱，寫進錯誤
    /// - Returns: 欄位的值
    /// - Throws: 沒有值時拋出 `ParityFixtureError.invalidInput`
    func required<Value>(_ value: Value?, _ field: String) throws(ParityFixtureError) -> Value {
        guard let value else {
            throw .invalidInput(reason: "缺少可用的 \(field)")
        }
        return value
    }
}
