//
//  OrdersRegularColumnVerifier.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/30.
//

import CoreGraphics
import XCTest

/// 檢查 regular 訂單清單與詳情欄的控制項是否落在自己的欄位內
@MainActor
struct OrdersRegularColumnVerifier {

    // MARK: - Properties

    /// 受測 App
    private let app: XCUIApplication

    /// 目前的 UI 測試案例
    private let testCase: XCTestCase

    // MARK: - Init

    /// 指定受測的畫面
    ///
    /// - Parameters:
    ///   - app: 受測 App
    ///   - testCase: 目前的 UI 測試案例
    init(app: XCUIApplication, testCase: XCTestCase) {
        self.app = app
        self.testCase = testCase
    }
}

// MARK: - Internal Method

extension OrdersRegularColumnVerifier {

    /// 確認元素的左右緣都落在容器範圍內
    ///
    /// - Parameters:
    ///   - element: 要檢查的元素
    ///   - container: 提供水平範圍的容器
    ///   - context: 失敗訊息中的檢查情境
    ///   - tolerance: 允許的點數誤差
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 元素無法取得或左右緣越界時丟出測試錯誤
    func assertHorizontalBounds(
        of element: XCUIElement,
        within container: XCUIElement,
        context: String,
        tolerance: CGFloat = 1,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let elementFrame = try testCase.requireHittableFrame(
            of: element,
            in: app,
            context: "\(context) 的待驗元素",
            file: file,
            line: line
        )
        let containerFrame = try testCase.requireHittableFrame(
            of: container,
            in: app,
            context: "\(context) 的範圍容器",
            file: file,
            line: line
        )
        try testCase.requireCondition(
            elementFrame.minX >= containerFrame.minX - tolerance
                && elementFrame.maxX <= containerFrame.maxX + tolerance,
            in: app,
            "位置越界：\(context)，元素 frame = \(elementFrame)，"
                + "容器 frame = \(containerFrame)",
            file: file,
            line: line
        )
    }

    /// 確認可互動元素的左右緣都落在指定水平界線內
    ///
    /// - Parameters:
    ///   - element: 要檢查的可互動元素
    ///   - lowerBound: 水平範圍的左界
    ///   - upperBound: 水平範圍的右界
    ///   - context: 失敗訊息中的檢查情境
    ///   - tolerance: 允許的點數誤差
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 元素無法取得或左右緣越界時丟出測試錯誤
    func assertHorizontalBounds(
        of element: XCUIElement,
        between lowerBound: CGFloat,
        and upperBound: CGFloat,
        context: String,
        tolerance: CGFloat = 1,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let elementFrame = try testCase.requireHittableFrame(
            of: element,
            in: app,
            context: "\(context) 的待驗元素",
            file: file,
            line: line
        )
        try testCase.requireCondition(
            elementFrame.minX >= lowerBound - tolerance
                && elementFrame.maxX <= upperBound + tolerance,
            in: app,
            "位置越界：\(context)，元素 frame = \(elementFrame)，"
                + "水平範圍 = [\(lowerBound), \(upperBound)]",
            file: file,
            line: line
        )
    }

    /// 確認清單有自己的導覽列，搜尋、筆數與一般操作都位於清單欄內
    ///
    /// - Parameters:
    ///   - orders: 訂單清單的 Page Object
    ///   - context: 方向或分頁切換階段
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: 必要元素缺少或任一控制項越界時丟出測試錯誤
    func assertListControls(
        _ orders: OrdersScreen,
        context: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        let bounds = try listColumnBounds(
            orders: orders,
            context: context,
            file: file,
            line: line
        )
        let controls: [(XCUIElement, String)] = [
            (try app.hittableSearchField(), "搜尋欄"),
            (orders.orderCountLabel, "筆數"),
            (orders.addButton, "新增訂單"),
            (orders.moreButton, "清單更多選單"),
        ]
        for (element, name) in controls {
            try assertHorizontalBounds(
                of: element,
                between: bounds.lowerBound,
                and: bounds.upperBound,
                context: "\(context)，\(name)",
                file: file,
                line: line
            )
        }
        let hasListNavigationBar = app.navigationBars.allElementsBoundByIndex
            .filter(\.isHittableOnScreen)
            .contains {
                $0.frame.minX >= bounds.lowerBound - 1
                    && $0.frame.maxX <= bounds.upperBound + 1
            }
        try testCase.requireCondition(
            hasListNavigationBar,
            in: app,
            "位置越界：清單欄沒有自己的導覽列",
            file: file,
            line: line
        )
    }

    /// 依方向及實際欄位邊界取得清單欄的水平範圍
    ///
    /// - Parameters:
    ///   - orders: 訂單清單的 Page Object
    ///   - context: 方向或分頁切換階段
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Returns: 清單欄的左右界
    /// - Throws: 側邊欄欄界或清單根容器無法取得時丟出測試錯誤
    func listColumnBounds(
        orders: OrdersScreen,
        context: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) -> (lowerBound: CGFloat, upperBound: CGFloat) {
        let windowFrame = try testCase.requireValidFrame(
            of: app.windows.firstMatch,
            in: app,
            context: "\(context)，視窗左界",
            file: file,
            line: line
        )
        let sidebarNavigationBar = app.navigationBars
            .containing(.button, identifier: SystemAccessibilityID.sidebarToggleButton)
            .firstMatch
        var sidebarFrame: CGRect?
        if sidebarNavigationBar.exists {
            sidebarFrame = try testCase.requireValidFrame(
                of: sidebarNavigationBar,
                in: app,
                context: "\(context)，原生側邊欄導覽列",
                file: file,
                line: line
            )
        }
        let listFrame = try testCase.requireValidFrame(
            of: orders.rootElement,
            in: app,
            context: "\(context)，訂單清單根容器",
            file: file,
            line: line
        )
        let lowerBound: CGFloat
        if windowFrame.width > windowFrame.height {
            lowerBound = try testCase.requireValue(
                sidebarFrame?.maxX,
                in: app,
                "橫向找不到原生側邊欄欄位邊界",
                file: file,
                line: line
            )
        } else {
            lowerBound = sidebarFrame?.maxX ?? windowFrame.minX
        }
        try testCase.requireCondition(
            lowerBound < listFrame.maxX,
            in: app,
            "清單欄水平範圍無效：左界 \(lowerBound)，清單根容器 \(listFrame)",
            file: file,
            line: line
        )
        return (lowerBound, listFrame.maxX)
    }
}
