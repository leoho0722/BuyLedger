//
//  SnapshotLookupsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/24.
//

import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import BuyLedger

/// 主檔管理畫面 (`LookupManagementView`、`FeeItemManagementView`)、`LookupNameEditorSheet`、
/// `FeeItemEditFormSheet` 與 `OrderSourceEditFormSheet` 的快照測試
///
/// - Note: 只有淺色一般字級的案例指定 `testName` 沿用既有基準圖的檔名，改名後仍對應原基準圖
@MainActor
struct SnapshotLookupsTests {

    // spectra-scenario: lookup-management / Count is displayed
    /// 驗證商品類別主檔已載入服飾、美妝與精品三個類別時，管理頁顯示固定目錄與導覽列，畫面符合基準圖
    @Test
    func lookupManagementView_商品類別已載入_顯示目錄與導覽列() {
        // Given
        let viewState = LookupManagementViewState.makeSample(names: ["服飾", "美妝", "精品"])

        // When
        let view = NavigationStack {
            LookupManagementView(kind: .category, viewState: viewState, send: { _ in })
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(
            of: view,
            as: .image(drawHierarchyInKeyWindow: true),
            testName: "lookupManagementCategoryBaseline()"
        )
    }

    /// 驗證商品類別主檔為空時，管理頁顯示空狀態，畫面符合基準圖
    @Test
    func lookupManagementView_商品類別為空_顯示空狀態() {
        // Given
        let viewState = LookupManagementViewState.makeSample()

        // When
        let view = NavigationStack {
            LookupManagementView(kind: .category, viewState: viewState, send: { _ in })
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(
            of: view,
            as: .image(drawHierarchyInKeyWindow: true),
            testName: "lookupManagementEmptyBaseline()"
        )
    }

    // spectra-scenario: lookup-management / Empty fee item list
    /// 驗證費用項目主檔為空時，費用項目管理頁顯示空狀態，畫面符合基準圖
    @Test
    func feeItemManagementView_費用項目為空_顯示空狀態() {
        // Given
        let viewState = FeeItemManagementViewState.makeSample()

        // When
        let view = NavigationStack {
            FeeItemManagementView(viewState: viewState, send: { _ in })
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(
            of: view,
            as: .image(drawHierarchyInKeyWindow: true),
            testName: "feeItemManagementEmptyBaseline()"
        )
    }

    // spectra-scenario: lookup-management / Items have not been read yet
    /// 驗證商品類別主檔還在讀取時，管理頁不顯示空狀態與筆數，畫面符合基準圖
    ///
    /// - Note: 進度指示延遲一秒才出現，基準圖沒有它
    @Test
    func lookupManagementView_商品類別讀取中_不顯示空狀態與筆數() {
        // Given
        let viewState = LookupManagementViewState.makeSample(hasLoaded: false)

        // When
        let view = NavigationStack {
            LookupManagementView(kind: .category, viewState: viewState, send: { _ in })
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(
            of: view,
            as: .image(drawHierarchyInKeyWindow: true),
            testName: "lookupManagementLoadingBaseline()"
        )
    }

    // spectra-scenario: lookup-management / The initial load failure stays above the list
    // spectra-scenario: lookup-management / Items have not been read yet
    // spectra-scenario: lookup-management / Items have not been read yet / the first read fails
    /// 驗證商品類別主檔第一次讀取就失敗時，管理頁只顯示錯誤文字，沒有空狀態與筆數，畫面符合基準圖
    @Test
    func lookupManagementView_商品類別載入失敗_只顯示錯誤文字() {
        // Given
        let viewState = LookupManagementViewState.makeSample(
            hasLoaded: false,
            hasLoadFailed: true
        )

        // When
        let view = NavigationStack {
            LookupManagementView(kind: .category, viewState: viewState, send: { _ in })
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(
            of: view,
            as: .image(drawHierarchyInKeyWindow: true),
            testName: "lookupManagementLoadFailureBaseline()"
        )
    }

    /// 驗證重新命名商品類別時，改名表單顯示原名稱與儲存按鈕，畫面符合基準圖
    @Test
    func lookupNameEditorSheet_重新命名商品類別_顯示原名稱與儲存按鈕() {
        // Given

        // When
        let view = LookupNameEditorSheet(
            title: "orders.lookup.label.renameProductCategory",
            message: "orders.lookup.message.ordersReferencingName",
            namePlaceholder: "orders.edit.label.categoryName",
            submitTitle: "orders.edit.button.save",
            initialName: "服飾"
        ) { _ in
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(
            of: view,
            as: .image(drawHierarchyInKeyWindow: true),
            testName: "lookupNameEditorSheetRenameBaseline()"
        )
    }

    /// 驗證深色外觀與最大字級時，商品類別清單的項目與筆數都看得到，畫面符合基準圖
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    @Test("商品類別清單的深色外觀與最大字級", arguments: AppearanceVariant.allCases)
    func lookupManagementView_不同外觀與字級_清單文字都看得到(variant: AppearanceVariant) {
        // Given
        let viewState = LookupManagementViewState.makeSample(names: ["服飾", "美妝", "精品"])

        // When
        let view = NavigationStack {
            LookupManagementView(kind: .category, viewState: viewState, send: { _ in })
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
            .frame(width: 393, height: variant.height(regular: 852, largest: 1_200))

        // Then
        assertSnapshot(
            of: view,
            as: .image(
                drawHierarchyInKeyWindow: true,
                traits: UITraitCollection(userInterfaceStyle: variant.interfaceStyle)
            ),
            named: variant.rawValue
        )
    }

    /// 驗證深色外觀與最大字級時，費用項目的名稱、比例與固定金額副標題都看得到，畫面符合基準圖
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    @Test("費用項目清單的深色外觀與最大字級", arguments: AppearanceVariant.allCases)
    func feeItemManagementView_不同外觀與字級_副標題看得到(variant: AppearanceVariant) {
        // Given
        let viewState = FeeItemManagementViewState.sample

        // When
        let view = NavigationStack {
            FeeItemManagementView(viewState: viewState, send: { _ in })
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
            .frame(width: 393, height: variant.height(regular: 852, largest: 1_600))

        // Then
        assertSnapshot(
            of: view,
            as: .image(
                drawHierarchyInKeyWindow: true,
                traits: UITraitCollection(userInterfaceStyle: variant.interfaceStyle)
            ),
            named: variant.rawValue
        )
    }

    /// 驗證深色外觀與最大字級時，改名表單的說明與沒有存成功的原因都看得到，畫面符合基準圖
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    @Test("改名表單的深色外觀與最大字級", arguments: AppearanceVariant.allCases)
    func lookupNameEditorSheet_不同外觀與字級_說明與原因看得到(variant: AppearanceVariant) {
        // Given
        let draftName = "服飾配件"

        // When
        let view = LookupNameEditorSheet(
            title: "orders.lookup.label.renameProductCategory",
            message: "orders.lookup.message.ordersReferencingName",
            namePlaceholder: "orders.edit.label.categoryName",
            submitTitle: "orders.edit.button.save",
            draftName: .constant(draftName),
            isNameFieldFocused: .constant(false),
            isDiscardConfirmationPresented: .constant(false),
            isDirty: true,
            canSubmit: true,
            closing: .byCaller(isSaving: false),
            problemNotice: nil,
            problem: {
                LookupFormProblemSection(
                    problem: .saveFailed,
                    saveFailedMessage: "orders.lookup.message.itemRenamedTry",
                    onLoadLatest: nil
                )
            },
            onSubmit: {}
        )
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
            .frame(width: 393, height: variant.height(regular: 852, largest: 1_800))

        // Then
        assertSnapshot(
            of: view,
            as: .image(
                drawHierarchyInKeyWindow: true,
                traits: UITraitCollection(userInterfaceStyle: variant.interfaceStyle)
            ),
            named: variant.rawValue
        )
    }

    /// 驗證深色外觀與最大字級時，費用項目表單的欄位、說明與被擋下的原因都看得到，畫面符合基準圖
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    /// - Throws: 找不到主視窗時丟出，測試以失敗結束
    @Test("費用項目表單的深色外觀與最大字級", arguments: AppearanceVariant.allCases)
    func feeItemEditFormSheet_不同外觀與字級_欄位與原因看得到(variant: AppearanceVariant) throws {
        // Given
        let form = FeeItemEditForm.makeSample(
            name: "平台手續費",
            calculation: .rate,
            value: 5,
            hasUnsavedChanges: true,
            rejection: .nameAlreadyUsed
        )

        // When
        let view = FeeItemEditFormSheet(
            host: FeeItemManagementStoreFactory.Handle(fixed: .makeSample(form: form)).host,
            presentedForm: form,
            send: { _ in }
        )
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
            .frame(width: 393, height: variant.height(regular: 852, largest: 3_000))
        let image = try TallViewImageRenderer().image(
            of: view,
            interfaceStyle: variant.interfaceStyle
        )

        // Then
        assertSnapshot(of: image, as: .image, named: variant.rawValue)
    }

    /// 驗證深色外觀與最大字級時，訂單來源表單的費用列、說明與沒有存成功的原因都看得到，畫面符合基準圖
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    /// - Throws: 找不到主視窗時丟出，測試以失敗結束
    @Test("訂單來源表單的深色外觀與最大字級", arguments: AppearanceVariant.allCases)
    func orderSourceEditFormSheet_不同外觀與字級_費用列看得到(variant: AppearanceVariant) throws {
        // Given
        let form = OrderSourceEditForm.makeSample(
            name: "蝦皮購物",
            fees: OrderSourceEditForm.sample.fees,
            acceptedPaymentMethods: OrderSourceEditForm.sample.acceptedPaymentMethods,
            hasUnsavedChanges: true,
            problem: .changedElsewhere
        )

        // When
        let view = OrderSourceEditFormSheet(
            host: OrderSourceManagementStoreFactory.Handle(
                fixed: .makeSample(form: .editing(form))
            ).host,
            presentedForm: form,
            send: { _ in }
        )
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
            .frame(width: 393, height: variant.height(regular: 1_200, largest: 4_000))
        let image = try TallViewImageRenderer().image(
            of: view,
            interfaceStyle: variant.interfaceStyle
        )

        // Then
        assertSnapshot(of: image, as: .image, named: variant.rawValue)
    }
}

// MARK: - Nested Types

extension SnapshotLookupsTests {

    /// 主檔管理畫面要驗證的外觀與字級
    enum AppearanceVariant: String, CaseIterable, Sendable {

        /// 深色外觀，字級不變
        case dark

        /// 支援範圍內最大的字級 (AX3)，淺色外觀
        case largestText

        /// 顏色的外觀
        var colorScheme: ColorScheme {
            self == .dark ? .dark : .light
        }

        /// 解析動態色彩時使用的外觀
        var interfaceStyle: UIUserInterfaceStyle {
            self == .dark ? .dark : .light
        }

        /// 文字大小
        var dynamicTypeSize: DynamicTypeSize {
            self == .largestText ? .accessibility3 : .large
        }

        /// 取得看得到整個畫面內容的高度
        ///
        /// - Parameters:
        ///   - regular: 一般字級的高度
        ///   - largest: 最大字級的高度
        /// - Returns: 這個字級使用的高度
        func height(regular: CGFloat, largest: CGFloat) -> CGFloat {
            self == .largestText ? largest : regular
        }
    }
}
