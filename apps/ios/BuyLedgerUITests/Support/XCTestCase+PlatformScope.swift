//
//  XCTestCase+PlatformScope.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/10/18.
//

import XCTest

// MARK: - Nested Types

extension XCTestCase {

    /// 清單與詳情欄的前景呈現類別
    enum ListDetailLayout: Equatable {

        /// 清單與詳情同時可見且水平分離
        case regular

        /// 只有一個可辨識的前景內容區域
        case compact
    }
}

// MARK: - Internal Method

@MainActor
extension XCTestCase {

    /// 判定 Orders 前景清單與詳情的欄位呈現
    ///
    /// - Parameters:
    ///   - app: 受測 App
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: Orders 前景欄位的呈現類別
    /// - Throws: 必要錨點缺失或版面無法判定時丟出測試錯誤
    func ordersLayout(
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> ListDetailLayout {
        guard let layout = listDetailLayout(
            in: app,
            list: {
                foregroundListFrame(
                    in: $0,
                    rowPrefix: BLAccessibilityID.Orders.row(orderID: ""),
                    emptyStateIdentifier: BLAccessibilityID.Orders.listEmptyState
                )
            },
            detail: { foregroundOrdersDetailFrame(in: $0) },
            detailRootExists: {
                $0.descendants(matching: .any)[
                    BLAccessibilityID.Orders.detailRoot
                ].firstMatch.exists
            }
        ) else {
            let listRoot = app.descendants(matching: .any)[
                BLAccessibilityID.Orders.listRoot
            ].firstMatch
            let detailRootID = BLAccessibilityID.Orders.detailRoot
            let detailRoot = app.descendants(matching: .any)[detailRootID].firstMatch
            let firstRow = app.descendants(matching: .any).matching(
                NSPredicate(
                    format: "identifier BEGINSWITH %@",
                    BLAccessibilityID.Orders.row(orderID: "")
                )
            )
                .firstMatch
            let summaryID = BLAccessibilityID.Orders.detailSummaryTile(.revenue)
            let summary = app.descendants(matching: .any)[summaryID].firstMatch
            let emptyStateID = BLAccessibilityID.Orders.detailEmptyState
            let detailEmptyState = app.descendants(matching: .any)[emptyStateID].firstMatch
            let emptyPrompt = emptyStatePrompt(in: app, containerIdentifier: emptyStateID)
            let diagnostics = """
                listRoot exists=\(listRoot.exists), \
                frame=\(String(describing: listRoot.snapshotFrame)); \
                row hittable=\(firstRow.isHittableOnScreen), \
                frame=\(String(describing: firstRow.snapshotFrame)); \
                detailRoot exists=\(detailRoot.exists), \
                frame=\(String(describing: detailRoot.snapshotFrame)); \
                summary hittable=\(summary.isHittableOnScreen), \
                frame=\(String(describing: summary.snapshotFrame)); \
                detailEmpty exists=\(detailEmptyState.exists), \
                frame=\(String(describing: detailEmptyState.snapshotFrame)); \
                emptyPrompt exists=\(emptyPrompt.exists), \
                frame=\(String(describing: emptyPrompt.snapshotFrame))
                """
            try app.stopWithDiagnostics("無法辨識 Orders 前景欄位：\(diagnostics)", file: file, line: line)
        }
        return layout
    }

    /// 判定 More 前景入口清單與目前工具的欄位呈現
    ///
    /// - Parameters:
    ///   - app: 受測 App
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: More 前景欄位的呈現類別
    /// - Throws: 必要錨點缺失或版面無法判定時丟出測試錯誤
    func moreLayout(
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> ListDetailLayout {
        guard let layout = listDetailLayout(
            in: app,
            list: {
                foregroundAnchorFrame(
                    for: [
                        BLAccessibilityID.More.row(.fx),
                        BLAccessibilityID.More.row(.customers),
                        BLAccessibilityID.More.row(.settings),
                    ],
                    in: $0
                )
            },
            detail: { app in
                let prompt = emptyStatePrompt(
                    in: app,
                    containerIdentifier: BLAccessibilityID.Common.detailEmptyState
                )
                if prompt.isHittableOnScreen, let frame = visibleFrame(of: prompt, in: app) {
                    return frame
                }

                for root in moreDetailRoots(in: app) {
                    let probe = firstVisibleMoreDetailAnchor(in: root.element, app: app)
                    if let frame = probe.frame {
                        return frame
                    }
                }
                return nil
            },
            detailRootExists: { moreDetailRoots(in: $0).contains { $0.element.exists } }
        ) else {
            let rootDetails = moreDetailRoots(in: app).map { root in
                guard root.element.exists else {
                    return "\(root.identifier) exists=false, sampled=0"
                }
                let probe = firstVisibleMoreDetailAnchor(in: root.element, app: app)
                return """
                \(root.identifier) exists=true, sampled=\(probe.sampledElementCount), \
                frame=\(String(describing: probe.frame))
                """
            }
            let diagnostics = rootDetails.joined(separator: "; ")
            try app.stopWithDiagnostics("無法辨識 More 前景欄位：\(diagnostics)", file: file, line: line)
        }
        return layout
    }

    /// 判定開團前景清單與詳情的欄位呈現
    ///
    /// - Parameters:
    ///   - app: 受測 App
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 開團前景欄位的呈現類別
    /// - Throws: 必要錨點缺失或版面無法判定時丟出測試錯誤
    func campaignLayout(
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> ListDetailLayout {
        guard let layout = listDetailLayout(
            in: app,
            list: {
                foregroundListFrame(
                    in: $0,
                    rowPrefix: BLAccessibilityID.Campaigns.row(campaignID: ""),
                    emptyStateIdentifier: BLAccessibilityID.Campaigns.listEmptyState
                )
            },
            detail: { app in
                let identifiers = [
                    BLAccessibilityID.Campaigns.detailSummary(.receivables),
                    BLAccessibilityID.Campaigns.detailMoreButton,
                ]
                if let frame = foregroundAnchorFrame(for: identifiers, in: app) {
                    return frame
                }

                let prompt = emptyStatePrompt(
                    in: app,
                    containerIdentifier: BLAccessibilityID.Common.detailEmptyState
                )
                if prompt.isHittableOnScreen, let frame = visibleFrame(of: prompt, in: app) {
                    return frame
                }
                return nil
            }
        ) else {
            try app.stopWithDiagnostics("無法辨識開團前景欄位", file: file, line: line)
        }
        return layout
    }

    /// 取得位於視窗前景的 Orders 詳情錨點框線
    ///
    /// - Parameter app: 受測 App
    /// - Returns: 詳情錨點與視窗的交集；皆不可見時為 `nil`
    /// - Note: 依摘要、導覽列更多按鈕、空狀態提示文字的順序取第一個可見者
    ///   橫向時摘要可能落在視窗外
    func foregroundOrdersDetailFrame(in app: XCUIApplication) -> CGRect? {
        let identifiers = [
            BLAccessibilityID.Orders.detailSummaryTile(.revenue),
            BLAccessibilityID.Orders.detailSummaryTile(.cost),
            BLAccessibilityID.Orders.detailSummaryTile(.profit),
            BLAccessibilityID.Orders.detailMoreButton,
        ]
        if let frame = foregroundAnchorFrame(for: identifiers, in: app) {
            return frame
        }

        let prompt = emptyStatePrompt(
            in: app,
            containerIdentifier: BLAccessibilityID.Orders.detailEmptyState
        )
        return visibleFrame(of: prompt, in: app)
    }
}

// MARK: - Private Method

@MainActor
private extension XCTestCase {

    /// 以同一組前景錨點等待版面穩定
    ///
    /// - Parameters:
    ///   - app: 受測 App
    ///   - timeout: 等待前景版面穩定的秒數
    ///   - list: 取得前景清單框線的方法
    ///   - detail: 取得前景詳情框線的方法
    ///   - detailRootExists: 判斷詳情根是否存在
    /// - Returns: 穩定的版面類別；必要錨點缺失或重疊時為 `nil`
    func listDetailLayout(
        in app: XCUIApplication,
        timeout: TimeInterval = 10,
        list: (XCUIApplication) -> CGRect?,
        detail: (XCUIApplication) -> CGRect?,
        detailRootExists: (XCUIApplication) -> Bool = { _ in false }
    ) -> ListDetailLayout? {
        var previousMode: ListDetailLayout?
        var previousListFrame: CGRect?
        var previousDetailFrame: CGRect?
        var stableMode: ListDetailLayout?
        let isStable = Polling().wait(timeout: timeout, interval: 0.1) {
            let listFrame = list(app)
            let detailFrame = detail(app)
            let currentMode: ListDetailLayout?

            if detailRootExists(app), detailFrame == nil {
                currentMode = nil
            } else if let listFrame, let detailFrame {
                if listFrame.maxX <= detailFrame.minX || detailFrame.maxX <= listFrame.minX {
                    currentMode = .regular
                } else {
                    currentMode = nil
                }
            } else if listFrame != nil || detailFrame != nil {
                currentMode = .compact
            } else {
                currentMode = nil
            }

            let hasStableFrames = currentMode == previousMode
                && listFrame == previousListFrame
                && detailFrame == previousDetailFrame
            previousMode = currentMode
            previousListFrame = listFrame
            previousDetailFrame = detailFrame
            if hasStableFrames, let currentMode {
                stableMode = currentMode
                return true
            }
            return false
        }
        return isStable ? stableMode : nil
    }

    /// 取得位於視窗前景的清單列或清單空狀態框線
    ///
    /// - Parameters:
    ///   - app: 受測 App
    ///   - rowPrefix: 清單列 identifier 前綴
    ///   - emptyStateIdentifier: 清單空狀態 identifier
    /// - Returns: 可互動清單列或可見清單空狀態與視窗的交集
    func foregroundListFrame(
        in app: XCUIApplication,
        rowPrefix: String,
        emptyStateIdentifier: String
    ) -> CGRect? {
        let rows = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH %@", rowPrefix)
        )
        for row in rows.allElementsBoundByIndex where row.isHittableOnScreen {
            if let frame = visibleFrame(of: row, in: app) {
                return frame
            }
        }

        let emptyState = app.descendants(matching: .any)[emptyStateIdentifier].firstMatch
        return visibleFrame(of: emptyState, in: app)
    }

    /// 取得元素框線與 App 視窗相交後的有效框線
    ///
    /// - Parameters:
    ///   - element: 要檢查的前景元素
    ///   - app: 受測 App
    /// - Returns: 有效可見框線；元素或視窗不存在時回傳 `nil`
    func visibleFrame(of element: XCUIElement, in app: XCUIApplication) -> CGRect? {
        guard element.exists,
              let elementFrame = element.snapshotFrame,
              let windowFrame = app.windows.firstMatch.snapshotFrame else {
            return nil
        }

        let clippedFrame = elementFrame.intersection(windowFrame)
        guard clippedFrame.isUsableFrame else {
            return nil
        }
        return clippedFrame
    }

    /// 取得空狀態容器內第一個 StaticText (提示文字)，容器或提示文字缺席時回傳不存在的元素
    ///
    /// - Parameters:
    ///   - app: 受測 App
    ///   - containerIdentifier: 空狀態容器的 identifier
    /// - Returns: 提示文字元素，缺席時 `exists` 為 `false`
    /// - Note: 不退回容器本身；空狀態容器在 iPadOS 27 會延伸到清單欄底下，其框線不代表詳情欄
    func emptyStatePrompt(in app: XCUIApplication, containerIdentifier: String) -> XCUIElement {
        app.descendants(matching: .any)[containerIdentifier].firstMatch.staticTexts.firstMatch
    }

    /// 依序尋找第一個可互動且位於視窗內的錨點
    ///
    /// - Parameters:
    ///   - identifiers: 錨點的 accessibility identifiers
    ///   - app: 受測 App
    /// - Returns: 第一個可見錨點與視窗的交集；皆不可見時為 `nil`
    func foregroundAnchorFrame(for identifiers: [String], in app: XCUIApplication) -> CGRect? {
        for identifier in identifiers {
            let element = app.descendants(matching: .any)[identifier].firstMatch
            if element.isHittableOnScreen, let frame = visibleFrame(of: element, in: app) {
                return frame
            }
        }
        return nil
    }

    /// 取得 More 可呈現的工具根與識別碼
    ///
    /// - Parameter app: 受測 App
    /// - Returns: 依工具順序排列的根識別碼與元素
    func moreDetailRoots(in app: XCUIApplication) -> [(identifier: String, element: XCUIElement)] {
        // 「更多」工具詳情欄的根 identifier，依工具順序排列
        let detailRoots: [String] = [
            BLAccessibilityID.FX.root,
            BLAccessibilityID.Quote.root,
            BLAccessibilityID.Settings.root,
            BLAccessibilityID.Customers.listRoot,
            BLAccessibilityID.LookupManagement.root,
        ]
        return detailRoots.map {
            (
                identifier: $0,
                element: app.descendants(matching: .any).matching(identifier: $0).firstMatch
            )
        }
    }

    /// 從工具根的前 10 個文字與前 10 個 cell 取第一個可互動且位於視窗內的框線
    ///
    /// - Parameters:
    ///   - container: More 工具的詳情根容器
    ///   - app: 受測 App
    /// - Returns: 可見錨點框線與取樣元素數；找不到時框線為 `nil`
    func firstVisibleMoreDetailAnchor(
        in container: XCUIElement,
        app: XCUIApplication
    ) -> (frame: CGRect?, sampledElementCount: Int) {
        guard container.exists else {
            return (nil, 0)
        }

        var sampledElementCount = 0
        let queries = [container.staticTexts, container.cells]
        for query in queries {
            for index in 0..<10 {
                let element = query.element(boundBy: index)
                guard element.exists else {
                    break
                }
                sampledElementCount += 1
                guard element.isHittableOnScreen,
                      let frame = visibleFrame(of: element, in: app) else {
                    continue
                }
                return (frame, sampledElementCount)
            }
        }
        return (nil, sampledElementCount)
    }
}
