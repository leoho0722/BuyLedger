//
//  XCUIApplication+PickerInteraction.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/11/18.
//

import XCTest

// MARK: - Internal Method

@MainActor
extension XCUIApplication {

    /// 展開選單式 Picker，依可見標籤點選一個選項
    ///
    /// - Parameters:
    ///   - picker: 掛有 identifier 的 Picker 元素
    ///   - label: 要選取的選項的可見標籤
    ///   - timeout: 等待選項出現的秒數
    ///   - file: 失敗時回報的檔案位置
    ///   - line: 失敗時回報的行號
    /// - Throws: Picker 無法點擊或選項未出現時丟出測試錯誤
    /// - Note: 選項帶不出 identifier，只在展開的選單內以標籤比對，避免點到表單裡同名的文字
    /// - Note: iOS 26 的選單式 Picker 展開後是視窗層級、沒有 identifier 的 `CollectionView`，
    ///   選項是其中 `Cell` 內的 `Button`，不在 `menus` 或 `popovers` 之下
    /// - Note: 選取後 Picker 的 `value` 為空，選取值併在 `label` (「標題、選取值」)
    func selectPickerOption(
        of picker: XCUIElement,
        label: String,
        timeout: TimeInterval = 10,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws(UITestError) {
        try picker.tapAfterWaiting(
            in: self,
            elementName: "選單式 Picker",
            file: file,
            line: line
        )
        var option: XCUIElement?
        let didFindOption = Polling.wait(timeout: timeout, interval: 0.1) {
            option = hittablePickerOption(labeled: label)
            return option != nil
        }
        guard didFindOption, let option else {
            try stopWithDiagnostics("展開 Picker 後找不到選項「\(label)」", file: file, line: line)
        }
        // 選單展開後框線可能移動，逾時不穩時仍照常點擊
        _ = option.waitUntilStableAndHittable(
            timeout: 2,
            sampleInterval: 0.2,
            requiredSamples: 3
        ) // 選項框線逾時仍照常點擊
        option.tap()
        _ = Polling.wait(timeout: 3) {
            !option.exists
        } // 選項收回逾時由後續動作自行判斷
    }
}

// MARK: - Private Method

@MainActor
private extension XCUIApplication {

    /// 在目前展開的選單內找出第一個可點且標籤相符的選項
    ///
    /// - Parameter label: 選項的可見標籤
    /// - Returns: 可點的選項；沒有展開的選單或找不到時為 `nil`
    /// - Note: 先找 `menus` 與 `popovers`，再找沒有 identifier 的 `CollectionView`；
    ///   畫面上的清單與表單都掛有自己的 identifier，不會落入最後一種查詢
    func hittablePickerOption(labeled label: String) -> XCUIElement? {
        let predicate = NSPredicate(format: "label == %@", label)
        var queries: [XCUIElementQuery] = []
        let containers = menus.allElementsBoundByIndex + popovers.allElementsBoundByIndex
        for container in containers where container.exists {
            queries.append(container.menuItems.matching(predicate))
            queries.append(container.buttons.matching(predicate))
        }
        queries.append(
            collectionViews
                .matching(NSPredicate(format: "identifier == ''"))
                .descendants(matching: .button)
                .matching(predicate)
        )
        for query in queries {
            for element in query.allElementsBoundByIndex where element.isHittableOnScreen {
                return element
            }
        }
        return nil
    }
}
