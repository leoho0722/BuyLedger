//
//  ActionGroupingScanTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/23.
//

import Foundation
import Testing

/// Action grouping 單元測試，以掃描正式原始碼守門 action 的發送者分組規則
struct ActionGroupingScanTests {

    // MARK: - Properties

    /// 共用 Store 宿主元素的 View；元素沒有自己的 reducer 邏輯，只有它可以送出 delegate action
    private let sharedStoreElementViewPath =
        "Shared/SharedStore/TCA/SharedStoreElementView.swift"

    /// 驗證已遷移 Feature 的 View 只以 `store.send` 送出 view action，未列在 allowlist 內的送出都算違規
    ///
    /// - Throws: 讀取已遷移 View 的原始碼失敗時丟出
    /// - Note: 掃描範圍是已遷移 View 清單與已遷移元件目錄內的所有 Swift 檔
    /// - Note: 未被任何送出點使用的 allowlist 條目也列為違規，由 `violations` 的斷言守住
    @Test
    func storeSend_已遷移View_只送出ViewAction() throws {
        // Given
        let allowlist: [AllowlistEntry] = []
        let migratedViewPaths = [
            "Features/FX/Presentation/Root/FxView.swift",
            "Features/Quote/Presentation/Root/QuoteView.swift",
            "Features/Settings/Presentation/Root/SettingsView.swift",
            "Features/AISummary/Presentation/Root/AISummaryView.swift",
            "Features/Lookups/Presentation/Root/Views/LookupManagementView.swift",
            "Features/Lookups/Presentation/OrderSourceManagement/OrderSourceManagementView.swift",
            "Features/Lookups/Presentation/PaymentMethodManagement/PaymentMethodManagementView.swift",
            "Features/Campaigns/Presentation/Root/CampaignView.swift",
            "Features/Campaigns/Presentation/CampaignList/Views/CampaignListView.swift",
            "Features/Campaigns/Presentation/CampaignDetail/CampaignDetailView.swift",
            "Features/Campaigns/Presentation/CampaignEdit/CampaignEditView.swift",
            "Features/Orders/Presentation/OrderEdit/Views/OrderEditView.swift",
            "Features/Orders/Presentation/OrderEditPhotos/OrderEditPhotosSection.swift",
            "Features/Orders/Presentation/OrderEdit/Views/OrderEditSelectionRow.swift",
            "Features/Orders/Presentation/OrderEdit/Views/Sections/OrderEditBasicSection.swift",
            "Features/Orders/Presentation/OrderEdit/Views/Sections/OrderEditStatusSection.swift",
            "Features/Orders/Presentation/OrderEdit/Views/OrderEditDecimalField.swift",
            "Features/Orders/Presentation/OrderEdit/Views/OrderEditFeeValueField.swift",
            "Features/Orders/Presentation/OrderEdit/Views/Sections/OrderEditPaymentSection.swift",
            "Features/Orders/Presentation/OrderEdit/Views/Sections/OrderEditCostSection.swift",
            "Features/Orders/Presentation/OrderEdit/Views/Sections/OrderEditFeesSection.swift",
            "Features/Orders/Presentation/OrderEdit/Views/Sections/OrderEditCampaignSection.swift",
            "Features/Orders/Presentation/OrderEdit/Views/Sections/OrderEditItemsSection.swift",
            "Features/Orders/Presentation/OrderEdit/Views/Sections/OrderEditNotesSection.swift",
            "Features/Orders/Presentation/OrderEdit/Views/Sections/OrderEditOriginalSection.swift",
            "Features/Orders/Presentation/OrderEdit/Views/OrderEditPickerDestination.swift",
            "Features/Orders/Presentation/Root/Views/OrdersView.swift",
            "Features/Orders/Presentation/Root/Views/OrdersCompactView.swift",
            "Features/Orders/Presentation/Root/Views/OrdersRegularListColumn.swift",
            "Features/Orders/Presentation/Root/Views/OrdersRegularDetailColumn.swift",
            "Features/Orders/Presentation/OrderDetail/Views/OrderDetailView.swift",
            "Features/Orders/Presentation/OrderDetail/Views/OrderDetailContentView.swift",
            "Features/Orders/Presentation/OrderDetail/Views/OrderDetailCostView.swift",
            "Features/Orders/Presentation/OrderDetail/Views/OrderDetailItemsView.swift",
            "Features/Orders/Presentation/OrderDetail/Views/OrderDetailMenu.swift",
            "Features/Orders/Presentation/OrderDetail/Views/OrderDetailNotesView.swift",
            "Features/Orders/Presentation/OrderDetail/Views/OrderDetailSummaryView.swift",
            "Features/Orders/Presentation/OrderMerge/OrderMergeCandidateSheet.swift",
            "Features/Orders/Presentation/OrderMerge/MergePhotoPickerSheet.swift",
            "Features/Orders/Presentation/Root/Views/OrdersToolbarContent.swift",
            "Features/Orders/Presentation/OrderList/Views/OrderSelectableRow.swift",
            "Features/Orders/Presentation/Components/OrderRowView.swift",
            "Features/Orders/Presentation/Components/OrderDetailRowMenu.swift",
            "Features/Orders/Presentation/OrderFilter/Views/OrderFilterSheet.swift",
            "Features/Orders/Presentation/OrderList/Views/OrdersCompactListView.swift",
            "Features/Orders/Presentation/OrderFilter/Views/OrderFilterDateSection.swift",
            "Features/Orders/Presentation/OrderFilter/Views/OrderFilterPaymentMethodSection.swift",
            "Features/Orders/Presentation/OrderFilter/Views/OrderFilterCategorySection.swift",
            "Features/App/Presentation/LaunchBlock/LaunchBlockView.swift",
            "Features/App/Presentation/Root/RootView.swift",
            "Features/App/Presentation/Root/RootNavigationLayout.swift",
            "Features/App/Presentation/AppLock/AppLockView.swift",
            "Features/App/Presentation/PersistenceFailure/PersistenceFailureView.swift",
            "Features/More/Presentation/Root/MoreView.swift",
            "Features/Dashboard/Presentation/Root/Views/DashboardView.swift",
            "Features/Dashboard/Presentation/Root/Views/DashboardOngoingCampaignsSection.swift",
            "Features/Dashboard/Presentation/Root/Views/DashboardRecentOrdersSection.swift",
            "Features/Insights/Presentation/Root/Views/InsightsView.swift",
        ]
        let migratedComponentDirectories = [
            "Features/FX/Presentation/Root",
            "Features/Quote/Presentation/Root",
            "Features/Lookups/Presentation/Root",
            "Features/Lookups/Presentation/Components",
            "Features/Lookups/Presentation/OrderSourceManagement",
            "Features/Lookups/Presentation/PaymentMethodManagement",
            "Features/Campaigns/Presentation/CampaignList",
            "Features/Campaigns/Presentation/CampaignDetail",
            "Features/Campaigns/Presentation/CampaignEdit",
            "Features/Orders/Presentation",
            "Shared/SharedStore",
        ]
        let productionRoot = TestPaths.iosRoot.appending(path: "BuyLedger")
        var files = migratedViewPaths.map { productionRoot.appending(path: $0) }
        for directory in migratedComponentDirectories {
            files.append(
                contentsOf: try SwiftSourceFiles.swiftFiles(
                    under: productionRoot.appending(path: directory)
                )
            )
        }

        // When
        var violations: [Violation] = []
        var usedAllowlistKeys = Set<String>()
        let sortedFiles = Set(files).sorted { lhs, rhs in lhs.path < rhs.path }
        for file in sortedFiles {
            let source = try String(contentsOf: file, encoding: .utf8)
            let result = scanStoreSendContents(
                source,
                relativePath: SwiftSourceFiles.relativePath(of: file, under: productionRoot),
                allowlist: allowlist
            )
            violations.append(contentsOf: result.violations)
            usedAllowlistKeys.formUnion(result.usedAllowlistKeys)
        }
        violations.append(
            contentsOf: unusedAllowlistViolations(allowlist: allowlist, usedKeys: usedAllowlistKeys)
        )
        // Then
        #expect(violations.isEmpty, "View action 分組違規：\(describe(violations))")
    }

    /// 驗證 Features 內的 reducer 不送出也不攔截子 Feature 的 view action
    ///
    /// - Throws: 列舉或讀取 Features 目錄的原始碼失敗時丟出
    /// - Note: 子 Feature 的 view action 只由自己的 reducer 處理
    /// - Note: 掃描範圍是 Features 目錄內所有正式 Swift 檔
    @Test
    func reducerChildViewViolations_Features原始碼_不包裝子層ViewAction() throws {
        // Given
        let productionRoot = TestPaths.iosRoot.appending(path: "BuyLedger")
        let featuresRoot = productionRoot.appending(path: "Features")
        let files = try SwiftSourceFiles.swiftFiles(under: featuresRoot)

        // When
        var violations: [Violation] = []
        for file in files {
            let source = try String(contentsOf: file, encoding: .utf8)
            violations.append(
                contentsOf: reducerChildViewViolations(
                    in: source,
                    relativePath: SwiftSourceFiles.relativePath(of: file, under: productionRoot)
                )
            )
        }

        // Then
        #expect(violations.isEmpty, "reducer 不得包裝子層 view action：\(describe(violations))")
    }

    /// 驗證掃描器對 View 送出點片段的判斷與案例一致：`shouldPass` 為真的片段無違規，為假的片段必有違規
    ///
    /// - Parameter scenario: 一筆掃描器自我測試案例，含原始碼片段、掃描規則與預期結果
    /// - Note: 案例涵蓋 design 列出的每個 View 送出點片段
    // spectra-scenario: app-layer-boundaries / The scan detects a view sending a non-interaction action
    @Test(arguments: ActionGroupingScenarios.ScanScenario.viewStoreSendCases)
    func scanStoreSendContents_送出點片段_判斷與預期一致(scenario: ActionGroupingScenarios.ScanScenario) {
        // Given
        let source = scenario.source

        // When
        let result = scanStoreSendContents(
            source,
            relativePath: scenario.relativePath,
            allowlist: []
        )

        // Then
        #expect(
            result.violations.isEmpty == scenario.shouldPass,
            "\(scenario.name) 掃描結果不符：\(describe(result.violations))"
        )
    }

    /// 驗證掃描器對 reducer 包裝子 Feature view action 片段的判斷與案例一致：`shouldPass` 為真的片段無違規，為假的片段必有違規
    ///
    /// - Parameter scenario: 一筆掃描器自我測試案例，含原始碼片段、掃描規則與預期結果
    /// - Note: 案例涵蓋 design 列出的每個 reducer 送出與攔截 action 片段
    @Test(arguments: ActionGroupingScenarios.ScanScenario.reducerChildViewCases)
    func reducerChildViewViolations_子層片段_判斷與預期一致(scenario: ActionGroupingScenarios.ScanScenario) {
        // Given
        let source = scenario.source

        // When
        let violations = reducerChildViewViolations(
            in: source,
            relativePath: "Synthetic/Reducer.swift"
        )

        // Then
        #expect(
            violations.isEmpty == scenario.shouldPass,
            "\(scenario.name) 掃描結果不符：\(describe(violations))"
        )
    }

    /// 驗證符合 allowlist 條目的送出點不產生違規，並把該條目標記為已使用
    ///
    /// - Note: 送出點由測試內合成，不來自正式原始碼
    @Test
    func scanStoreSendContents_符合allowlist的送出點_標記為已使用() {
        // Given
        let entry = AllowlistEntry(
            relativePath: "Synthetic/View.swift",
            prefix: ".legacy(",
            reason: "自我測試的合成子層送出點",
            removalStep: "只存在自我測試"
        )
        let source = "store.send(.legacy(.perform))"

        // When
        let scan = scanStoreSendContents(
            source,
            relativePath: entry.relativePath,
            allowlist: [entry]
        )
        let violations = scan.violations + unusedAllowlistViolations(
            allowlist: [entry],
            usedKeys: scan.usedAllowlistKeys
        )

        // Then
        #expect(violations.isEmpty)
        #expect(scan.usedAllowlistKeys == Set(["Synthetic/View.swift|.legacy("]))
    }

    /// 驗證沒有對應送出點的 allowlist 條目會使掃描回報違規，違規訊息指出該條目未使用
    ///
    /// - Note: 片段只送 view action，與條目的 `legacy` 前綴不符，條目因而未被使用
    @Test
    func unusedAllowlistViolations_allowlist沒有對應送出點_回報未使用條目() {
        // Given
        let entry = AllowlistEntry(
            relativePath: "Synthetic/View.swift",
            prefix: ".legacy(",
            reason: "自我測試的合成子層送出點",
            removalStep: "只存在自我測試"
        )
        let source = "store.send(.view(.task))"

        // When
        let scan = scanStoreSendContents(
            source,
            relativePath: entry.relativePath,
            allowlist: [entry]
        )
        let violations = scan.violations + unusedAllowlistViolations(
            allowlist: [entry],
            usedKeys: scan.usedAllowlistKeys
        )

        // Then
        #expect(!violations.isEmpty)
        #expect(describe(violations).contains("未使用 allowlist"))
    }
}

// MARK: - Nested Types

private extension ActionGroupingScanTests {

    /// 一筆暫時性 action allowlist 條目
    struct AllowlistEntry: Sendable {

        /// 相對於 App 正式原始碼根目錄的檔案路徑
        let relativePath: String

        /// 送出內容必須完全相符的開頭
        let prefix: String

        /// 保留豁免的原因
        let reason: String

        /// 應移除豁免的實作步驟
        let removalStep: String

        /// 由檔案與送出前綴組成的穩定 allowlist key
        var key: String {
            "\(relativePath)|\(prefix)"
        }
    }

    /// 一個檔案或片段的掃描結果
    struct ScanResult: Sendable {

        /// 掃描到的違規
        let violations: [Violation]

        /// 已命中的 allowlist key
        let usedAllowlistKeys: Set<String>
    }

    /// 掃描命中的違規位置
    struct Violation: Sendable {

        /// 相對於 App 正式原始碼根目錄的檔案路徑
        let file: String

        /// 命中的程式碼或 allowlist 說明
        let detail: String
    }
}

// MARK: - Private Method

private extension ActionGroupingScanTests {

    ///
    /// - Parameters:
    ///   - source: 要掃描的原始碼
    ///   - relativePath: 相對於 App 正式原始碼根目錄的路徑
    ///   - allowlist: 暫時性 action 豁免清單
    /// - Returns: 掃描結果，不含未使用 allowlist 的追加違規
    func scanStoreSendContents(
        _ source: String,
        relativePath: String,
        allowlist: [AllowlistEntry]
    ) -> ScanResult {
        let stripped = stripCommentsAndStrings(from: source)
        var violations: [Violation] = []
        var usedAllowlistKeys = Set<String>()
        let storeSendPattern = #/\b(?:store|\w+Store)\s*\.\s*send\s*\(\s*/#
        let viewActionPrefixPattern = #/^\.\s*view\s*\(/#
        let delegateActionPrefixPattern = #/^\.\s*delegate\s*\(/#

        for match in stripped.matches(of: storeSendPattern) {
            let suffix = String(stripped[match.range.upperBound...])
            let entry = allowlist.first {
                $0.relativePath == relativePath && suffix.hasPrefix($0.prefix)
            }
            if let entry {
                usedAllowlistKeys.insert(entry.key)
                continue
            }

            guard suffix.firstMatch(of: viewActionPrefixPattern) == nil else {
                continue
            }
            if relativePath == sharedStoreElementViewPath,
                suffix.firstMatch(of: delegateActionPrefixPattern) != nil {
                continue
            }
            violations.append(
                Violation(file: relativePath, detail: "View store.send 違規：\(snippet(suffix))")
            )
        }

        return ScanResult(violations: violations, usedAllowlistKeys: usedAllowlistKeys)
    }

    /// 移除註解與字串字面值，保留程式碼空白與換行
    ///
    /// - Parameter source: 原始碼文字
    /// - Returns: 移除註解與字串後的程式碼文字
    func stripCommentsAndStrings(from source: String) -> String {
        let stringPattern = #/"""[\s\S]*?"""|"([^"\\]|\\.)*"/#
        let commentPattern = #/\/\/[^\r\n]*|\/\*[\s\S]*?\*\//#
        return source
            .replacing(stringPattern, with: "")
            .replacing(commentPattern, with: "")
    }

    /// 把命中內容壓成適合錯誤訊息的一行
    ///
    /// - Parameter text: 命中後的原始文字
    /// - Returns: 可讀的短片段
    func snippet(_ text: String) -> String {
        let normalized = text
            .replacingOccurrences(of: "\n", with: "\\n")
            .replacingOccurrences(of: "\r", with: "\\r")
        return String(normalized.prefix(96))
    }

    /// 找出未被任何送出點使用的 allowlist 條目
    ///
    /// - Parameters:
    ///   - allowlist: 暫時性 action 豁免清單
    ///   - usedKeys: 已命中的 allowlist key
    /// - Returns: 未使用條目的違規清單
    func unusedAllowlistViolations(
        allowlist: [AllowlistEntry],
        usedKeys: Set<String>
    ) -> [Violation] {
        allowlist.compactMap { entry in
            guard !usedKeys.contains(entry.key) else {
                return nil
            }
            return Violation(
                file: entry.relativePath,
                detail: "未使用 allowlist：\(entry.prefix)，理由：\(entry.reason)，移除：\(entry.removalStep)"
            )
        }
    }

    /// 把掃描違規格式化為人可讀的條列訊息
    ///
    /// - Parameter violations: 違規清單
    /// - Returns: 違規說明
    func describe(_ violations: [Violation]) -> String {
        guard !violations.isEmpty else {
            return "無"
        }
        return violations.map { "\($0.file) (\($0.detail))" }.joined(separator: "、")
    }

    /// 找出指定檔案內容中子 Feature 的 view action 違規
    ///
    /// - Parameters:
    ///   - source: 要掃描的原始碼
    ///   - relativePath: 相對於 App 正式原始碼根目錄的路徑
    /// - Returns: 子 Feature view action 違規清單
    func reducerChildViewViolations(in source: String, relativePath: String) -> [Violation] {
        let stripped = stripCommentsAndStrings(from: source)
        let childViewPattern = #/\.\s*(?!send\b|view\b)[a-z]\w*\s*\(\s*\.\s*view\s*\(/#
        return stripped.matches(of: childViewPattern).map { match in
            let detail = "reducer 子層 view action 違規：\(snippet(String(stripped[match.range])))"
            return Violation(file: relativePath, detail: detail)
        }
    }
}
