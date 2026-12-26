//
//  DependencyConventionSystemValueCases.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

/// 系統值規則的違規與合規案例
enum DependencyConventionSystemValueCases {}

// MARK: - Computed Properties

extension DependencyConventionSystemValueCases {

    /// 系統值規則應拒絕的案例，由 `DependencyConventionScanScenario` 彙總
    static var systemValueViolationCases: [DependencyScanViolationCase] {
        [
            DependencyScanViolationCase(
                name: "App 建立目前時間",
                source: """
                struct Example {
                    let createdAt = Date()
                }
                """,
                relativePath: "Features/Insights/Presentation/Root/InsightsView.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 2,
                expectedReference: "Date()",
                expectedReason: "不得讀取系統時間，時間由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "App 讀取 Date.now",
                source: "let now = Date.now",
                relativePath: "Features/Insights/Presentation/Root/InsightsView.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "Date.now",
                expectedReason: "不得讀取系統時間，時間由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "App 以相對於現在的秒數建立時間",
                source: "let tomorrow = Date(timeIntervalSinceNow: 86_400)",
                relativePath: "Core/Domain/Example.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "Date(timeIntervalSinceNow",
                expectedReason: "不得讀取系統時間，時間由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "組裝根旁邊的檔案也不能讀取時間",
                source: "let now = Date()",
                relativePath: "App/AppCoordinator.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "Date()",
                expectedReason: "不得讀取系統時間，時間由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "同名的檔案放在別的目錄不是組裝根",
                source: "let now = Date()",
                relativePath: "Features/App/AppPlatform.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "Date()",
                expectedReason: "不得讀取系統時間，時間由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "非 View 型別內讀取 Calendar.current",
                source: """
                enum InsightsCalendar {
                    static let calendar = Calendar.current
                }
                """,
                relativePath: "Features/Insights/InsightsCalendar.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 2,
                expectedReference: "Calendar.current",
                expectedReason: "不得讀取系統的曆法、時區或語系，由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "非 View 型別內讀取 Calendar.autoupdatingCurrent",
                source: """
                enum InsightsCalendar {
                    static let calendar = Calendar.autoupdatingCurrent
                }
                """,
                relativePath: "Features/Insights/InsightsCalendar.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 2,
                expectedReference: "Calendar.autoupdatingCurrent",
                expectedReason: "不得讀取系統的曆法、時區或語系，由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "畫面本體內讀取 Calendar.current",
                source: """
                struct InsightsView: View {
                    var body: some View {
                        Text(date, format: .dateTime(calendar: Calendar.current))
                    }
                }
                """,
                relativePath: "Features/Insights/Presentation/Root/InsightsView.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 3,
                expectedReference: "Calendar.current",
                expectedReason: "不得讀取系統的曆法、時區或語系，由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "參數預設值使用系統曆法",
                source: "init(calendar: Calendar = .current) {}",
                relativePath: "Features/Insights/Presentation/Root/InsightsView.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "Calendar = .current",
                expectedReason: "不得讀取系統的曆法、時區或語系，由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "省略型別讀取自動更新的系統值",
                source: "makeSource(calendar: .autoupdatingCurrent)",
                relativePath: "App/PlatformBindingsAssembly.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: ".autoupdatingCurrent",
                expectedReason: "不得讀取系統的曆法、時區或語系，由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "App 讀取系統時區",
                source: "let timeZone = TimeZone.current",
                relativePath: "Features/Insights/Presentation/Root/InsightsView.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "TimeZone.current",
                expectedReason: "不得讀取系統的曆法、時區或語系，由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "App 讀取系統語系",
                source: "let locale = Locale.current",
                relativePath: "Features/Insights/Presentation/Root/InsightsView.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "Locale.current",
                expectedReason: "不得讀取系統的曆法、時區或語系，由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "App 讀取偏好語言",
                source: "let language = Locale.preferredLanguages.first",
                relativePath: "Features/Insights/Presentation/Root/InsightsView.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "Locale.preferredLanguages",
                expectedReason: "不得讀取系統的曆法、時區或語系，由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "App 建立系統時鐘",
                source: "let clock = ContinuousClock()",
                relativePath: "Features/App/Presentation/AppSession/AppSession.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "ContinuousClock()",
                expectedReason: "不得建立系統時鐘，時鐘由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "App 產生隨機識別碼",
                source: "let id = UUID()",
                relativePath: "Core/Domain/Example.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "UUID()",
                expectedReason: "不得產生隨機的識別碼或數值，由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "App 產生隨機數值",
                source: "let delay = Double.random(in: 0...1)",
                relativePath: "Core/Domain/Example.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: ".random(",
                expectedReason: "不得產生隨機的識別碼或數值，由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "單元測試讀取目前時間",
                source: "let now = Date()",
                relativePath: "Features/Orders/OrdersTests.swift",
                sourceTree: .unitTests,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "Date()",
                expectedReason: "不得讀取系統時間，時間由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "單元測試讀取系統曆法",
                source: "let calendar = Calendar.current",
                relativePath: "Features/Orders/OrdersTests.swift",
                sourceTree: .unitTests,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "Calendar.current",
                expectedReason: "不得讀取系統的曆法、時區或語系，由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "時間參數的預設值省略型別",
                source: "init(now: Date = .now) {}",
                relativePath: "Features/Insights/Presentation/Root/InsightsView.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "= .now",
                expectedReason: "不得讀取系統時間，時間由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "時間的引數省略型別",
                source: "let day = calendar.startOfDay(for: .now)",
                relativePath: "Features/Insights/Presentation/Root/InsightsView.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: ": .now",
                expectedReason: "不得讀取系統時間，時間由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "時間運算省略型別",
                source: "let isPast = date < .now",
                relativePath: "Features/Insights/Presentation/Root/InsightsView.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "< .now",
                expectedReason: "不得讀取系統時間，時間由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "唯讀屬性以省略型別的寫法回傳時間",
                source: """
                var createdAt: Date {
                    return .now
                }
                """,
                relativePath: "Core/Domain/Example.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 2,
                expectedReference: "return .now",
                expectedReason: "不得讀取系統時間，時間由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "以省略型別的 init 建立目前時間",
                source: "let createdAt: Date = .init()",
                relativePath: "Core/Domain/Example.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "Date = .init()",
                expectedReason: "不得讀取系統時間，時間由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "設定屬性為系統時區",
                source: "calendar.timeZone = .current",
                relativePath: "Features/Insights/Presentation/Root/InsightsView.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "timeZone = .current",
                expectedReason: "不得讀取系統的曆法、時區或語系，由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "曆法的引數省略型別",
                source: "let style = Date.FormatStyle(calendar: .current)",
                relativePath: "Features/Insights/Presentation/Root/InsightsView.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "calendar: .current",
                expectedReason: "不得讀取系統的曆法、時區或語系，由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "語系的引數省略型別",
                source: #"let title = String(localized: "title", locale: .current)"#,
                relativePath: "Features/Insights/Presentation/Root/InsightsView.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "locale: .current",
                expectedReason: "不得讀取系統的曆法、時區或語系，由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "格式樣式的語系省略型別",
                source: "Text(date, format: .dateTime.locale(.current))",
                relativePath: "Features/Insights/Presentation/Root/InsightsView.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "locale(.current",
                expectedReason: "不得讀取系統的曆法、時區或語系，由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "環境值寫入系統語系",
                source: #"content.environment(\.locale, .current)"#,
                relativePath: "Features/Insights/Presentation/Root/InsightsView.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: #"\.locale, .current"#,
                expectedReason: "不得讀取系統的曆法、時區或語系，由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "以語系結尾的參數名稱",
                source: "makeTitle(displayLocale: .current)",
                relativePath: "Features/Insights/Presentation/Root/InsightsView.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "displayLocale: .current",
                expectedReason: "不得讀取系統的曆法、時區或語系，由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "唯讀屬性以省略型別的寫法回傳時區",
                source: "var ledgerZone: TimeZone { .current }",
                relativePath: "Core/Domain/Example.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "TimeZone { .current",
                expectedReason: "不得讀取系統的曆法、時區或語系，由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "以系統曆法作為後備",
                source: "self.calendar = calendar ?? .current",
                relativePath: "Features/Insights/Presentation/Root/InsightsView.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "calendar = calendar ?? .current",
                expectedReason: "不得讀取系統的曆法、時區或語系，由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "三元運算式的一邊是系統時區",
                source: "let days = makeDays(timeZone: isUTC ? .gmt : .current)",
                relativePath: "Features/Insights/Presentation/Root/InsightsView.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "timeZone: isUTC ? .gmt : .current",
                expectedReason: "不得讀取系統的曆法、時區或語系，由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "標籤看不出時區的系統方法",
                source: "let parts = calendar.dateComponents(in: .current, from: date)",
                relativePath: "Features/Insights/Presentation/Root/InsightsView.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "dateComponents(in: .current",
                expectedReason: "不得讀取系統的曆法、時區或語系，由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "以系統語系轉換大小寫",
                source: "let key = name.lowercased(with: .current)",
                relativePath: "Features/Insights/Presentation/Root/InsightsView.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "lowercased(with: .current",
                expectedReason: "不得讀取系統的曆法、時區或語系，由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "時鐘參數的預設值省略型別",
                source: "init(clock: any Clock<Duration> = .continuous) {}",
                relativePath: "Features/App/Presentation/AppSession/AppSession.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "Clock<Duration> = .continuous",
                expectedReason: "不得建立系統時鐘，時鐘由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "時鐘的引數省略型別",
                source: "let session = AppSession(clock: .suspending)",
                relativePath: "App/AppLaunchConfigurator.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "clock: .suspending",
                expectedReason: "不得建立系統時鐘，時鐘由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "系統時鐘的時刻省略型別",
                source: "let start: ContinuousClock.Instant = .now",
                relativePath: "Core/Domain/Example.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "Instant = .now",
                expectedReason: "不得建立系統時鐘，時鐘由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "以省略型別的 init 產生識別碼",
                source: "let id: UUID = .init()",
                relativePath: "Core/Domain/Example.swift",
                sourceTree: .production,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "UUID = .init()",
                expectedReason: "不得產生隨機的識別碼或數值，由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "單元測試省略型別讀取目前時間",
                source: "let now: Date = .now",
                relativePath: "Features/Orders/OrdersTests.swift",
                sourceTree: .unitTests,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "= .now",
                expectedReason: "不得讀取系統時間，時間由 init 傳入"
            ),
            DependencyScanViolationCase(
                name: "單元測試省略型別讀取系統時區",
                source: "let style = makeStyle(timeZone: .current)",
                relativePath: "Features/Orders/OrdersTests.swift",
                sourceTree: .unitTests,
                rules: [.systemValue],
                expectedLine: 1,
                expectedReference: "timeZone: .current",
                expectedReason: "不得讀取系統的曆法、時區或語系，由 init 傳入"
            ),
        ]
    }

    /// 系統值規則應接受的案例，由 `DependencyConventionScanScenario` 彙總
    static var systemValuePassingCases: [DependencyScanPassingCase] {
        [
            DependencyScanPassingCase(
                name: "組裝根讀取系統值",
                source: """
                let now = Date()
                let calendar = Calendar.autoupdatingCurrent
                let clock = ContinuousClock()
                let id = UUID()
                """,
                relativePath: "App/AppPlatform.swift",
                sourceTree: .production,
                rules: [.systemValue]
            ),
            DependencyScanPassingCase(
                name: "以固定的數值建立時間與識別碼",
                source: """
                let start = Date(timeIntervalSince1970: 0)
                let id = UUID(uuidString: text)
                let calendar = Calendar(identifier: .gregorian)
                """,
                relativePath: "Core/Domain/Example.swift",
                sourceTree: .production,
                rules: [.systemValue]
            ),
            DependencyScanPassingCase(
                name: "使用傳入的時間",
                source: "let interval = now().timeIntervalSince(start)",
                relativePath: "Core/Domain/Example.swift",
                sourceTree: .production,
                rules: [.systemValue]
            ),
            DependencyScanPassingCase(
                name: "畫面由環境讀取顯示的語系",
                source: "@Environment(\\.locale) private var locale",
                relativePath: "Features/Insights/Presentation/Root/InsightsView.swift",
                sourceTree: .production,
                rules: [.systemValue]
            ),
            DependencyScanPassingCase(
                name: "與曆法無關的 current",
                source: "let configuration = BLUITestConfiguration.current",
                relativePath: "App/AppLaunchConfigurator.swift",
                sourceTree: .production,
                rules: [.systemValue]
            ),
            DependencyScanPassingCase(
                name: "型別或標籤與系統值無關的 current",
                source: """
                func reset(configuration: BLUITestConfiguration = .current) {}
                let bundle = makeBundle(configuration: .current)
                let title = makeLocale(configuration: .current)
                let model = UIDevice.current.model
                let isCancelled = Task.isCancelled
                """,
                relativePath: "App/Testing/BLUITestHarness.swift",
                sourceTree: .production,
                rules: [.systemValue]
            ),
            DependencyScanPassingCase(
                name: "圓角樣式的 continuous",
                source: """
                let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
                let style: RoundedCornerStyle = .continuous
                let face = makeClock(style: .continuous)
                """,
                relativePath: "Features/Insights/Presentation/Root/InsightsView.swift",
                sourceTree: .production,
                rules: [.systemValue]
            ),
            DependencyScanPassingCase(
                name: "讀取傳入的物件",
                source: """
                let start = clock.now
                let end = clock
                    .now
                let elapsed = clock?.now
                let today = dateContext.now
                let value = localeConflict.current
                """,
                relativePath: "Features/Insights/Presentation/Root/InsightsView.swift",
                sourceTree: .production,
                rules: [.systemValue]
            ),
            DependencyScanPassingCase(
                name: "省略型別的固定值",
                source: #"""
                content.environment(\.locale, locale)
                calendar.timeZone = .gmt
                let start: Date = .distantPast
                let deadline: DispatchTime = .now()
                """#,
                relativePath: "Features/Insights/Presentation/Root/InsightsView.swift",
                sourceTree: .production,
                rules: [.systemValue]
            ),
            DependencyScanPassingCase(
                name: "單元測試的暫存目錄與效能量測",
                source: """
                let directory = UUID().uuidString
                let clock = ContinuousClock()
                let timer: any Clock<Duration> = .continuous
                let start: ContinuousClock.Instant = .now
                let elapsed = start.duration(to: .now)
                """,
                relativePath: "Support/TemporaryLedgerDirectory.swift",
                sourceTree: .unitTests,
                rules: [.systemValue]
            ),
            DependencyScanPassingCase(
                name: "UI 測試等待真實的時間",
                source: "let deadline = Date()",
                relativePath: "Support/WaitSupport.swift",
                sourceTree: .uiTests,
                rules: [.systemValue]
            ),
            DependencyScanPassingCase(
                name: "註解與字串提到系統值",
                source: """
                // Date()
                let note = "Calendar.current"
                """,
                relativePath: "Core/Domain/Example.swift",
                sourceTree: .production,
                rules: [.systemValue]
            ),
        ]
    }
}
