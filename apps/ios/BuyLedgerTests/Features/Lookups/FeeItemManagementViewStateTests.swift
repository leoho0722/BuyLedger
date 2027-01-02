//
//  FeeItemManagementViewStateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCoreModel
import BuyLedgerSharedPresentation
import Foundation
import Testing

@testable import BuyLedger

/// `FeeItemManagementViewState` 的單元測試，涵蓋共用狀態的對映、呈現規則、焦點規則與清單文字
///
/// - Note: 表單沒有公開的建構式，從共用狀態對映的測試在 `FeeItemManagementStoreBridgeTests`
struct FeeItemManagementViewStateTests {

    // MARK: - Properties

    /// 收下讀不懂的欄位紀錄
    private let faults = EventLog()

    /// 測試使用的數值讀取器，紀錄寫進 `faults`
    private let reader: SharedFieldReader

    // MARK: - Init

    /// 建立把紀錄寫進 `faults` 的讀取器
    @MainActor
    init() {
        let faults = faults
        reader = SharedFieldReader(screenName: "費用項目管理頁", record: { faults.append($0) })
    }

    /// 驗證清單、載入失敗與刪除確認逐欄對映，列的順序不變
    @Test("清單與其他欄位逐一對映成畫面值")
    @MainActor
    func init_有費用項目與刪除確認_欄位逐一對映() {
        // Given
        let state = makeState(
            content: SharedContent.Loaded(
                items: [
                    SharedPresentation.lookups.feeitems.FeeItemRow(
                        name: "包材費",
                        calculation: .FIXED_AMOUNT,
                        defaultValue: "30"
                    ),
                    SharedPresentation.lookups.feeitems.FeeItemRow(
                        name: "平台手續費",
                        calculation: .RATE,
                        defaultValue: "0.05"
                    ),
                ],
                isRefreshFailed: true
            ),
            deletionCandidate: "包材費"
        )

        // When
        let viewState = FeeItemManagementViewState(state, reader: reader)

        // Then
        #expect(
            viewState == FeeItemManagementViewState(
                form: nil,
                items: [
                    FeeItemListRow(name: "包材費", calculation: .fixedAmount, defaultValue: 30),
                    FeeItemListRow(
                        name: "平台手續費",
                        calculation: .rate,
                        defaultValue: Decimal(literal: "0.05")
                    ),
                ],
                hasLoaded: true,
                hasLoadFailed: true,
                deletionCandidate: "包材費",
                notice: nil
            )
        )
        #expect(viewState.itemNames == ["包材費", "平台手續費"])
        #expect(viewState.item(named: "平台手續費")?.calculation == .rate)
        #expect(viewState.item(named: "代購費") == nil)
        #expect(faults.events == [])
    }

    // spectra-scenario: lookup-management / The initial load failure stays above the list
    // spectra-scenario: lookup-management / Items have not been read yet
    /// 驗證載入中與第一次讀取失敗時還沒讀到主檔，和讀到空的主檔不同；之後的失敗保留讀過的項目
    @Test("還沒讀到、讀取失敗與讀到空的主檔各自分開")
    @MainActor
    func init_各種清單內容_決定項目與讀取結果() {
        // Given
        let item = SharedPresentation.lookups.feeitems.FeeItemRow(
            name: "包材費",
            calculation: .FIXED_AMOUNT,
            defaultValue: "30"
        )
        let contents: [any SharedContent] = [
            SharedContent.Loading.shared,
            SharedContent.Failed.shared,
            SharedContent.Loaded(items: [item], isRefreshFailed: true),
            SharedContent.Loaded(items: [], isRefreshFailed: false),
        ]

        // When
        let viewStates = contents.map {
            FeeItemManagementViewState(makeState(content: $0), reader: reader)
        }

        // Then
        #expect(viewStates.map(\.itemNames) == [[], [], ["包材費"], []])
        #expect(viewStates.map(\.hasLoaded) == [false, false, true, true])
        #expect(viewStates.map(\.hasLoadFailed) == [false, true, true, false])
    }

    /// 驗證預設值字串格式錯誤時沒有數值而不是 0，並記一筆只有欄位名稱的紀錄
    @Test("預設值格式錯誤時沒有數值，紀錄只寫欄位名稱")
    @MainActor
    func init_預設值格式錯誤_沒有數值並只記欄位名稱() {
        // Given
        let item = SharedPresentation.lookups.feeitems.FeeItemRow(
            name: "包材費",
            calculation: .FIXED_AMOUNT,
            defaultValue: "1,5"
        )
        let state = makeState(
            content: SharedContent.Loaded(items: [item], isRefreshFailed: false)
        )

        // When
        let viewState = FeeItemManagementViewState(state, reader: reader)

        // Then
        #expect(viewState.items.map(\.defaultValue) == [nil])
        #expect(faults.events == ["費用項目管理頁的欄位讀不懂：items.defaultValue"])
    }

    // spectra-scenario: lookup-management / A failed operation leaves the list unchanged and states which operation failed
    /// 驗證共用模組的三種通知各對映成自己的文字
    @Test("三種通知各自顯示對應的文字")
    @MainActor
    func init_三種通知_顯示對應文字() {
        // Given
        let states = [
            makeState(notice: .DELETE_FAILED),
            makeState(notice: .OPEN_FAILED),
            makeState(notice: .REMOVED_ELSEWHERE),
            makeState(notice: nil),
        ]

        // When
        let notices = states.map { FeeItemManagementViewState($0, reader: reader).notice }

        // Then
        #expect(notices == [.deleteFailed, .openFailed, .removedElsewhere, nil])
        #expect(
            notices.map { $0.map { AppLanguage.traditionalChinese.resolve($0.message) } } == [
                "刪除失敗，請稍後再試。",
                "無法讀取這項內容，請再試一次。",
                "這個項目已經刪除。",
                nil,
            ]
        )
    }

    // spectra-scenario: lookup-management / A referenced fee item keeps its calculation
    /// 驗證共用模組擋下表單的每個原因都對映成 App 既有的原因，被引用時帶出訂單來源名稱
    @Test("擋下表單的原因逐一對映")
    func init_擋下表單的每個原因_對映成既有原因() {
        // Given
        typealias SharedRejection = SharedPresentation.lookups.feeitems.FeeItemFormRejection
        let rejections: [any SharedRejection] = [
            SharedRejection.EmptyName.shared,
            SharedRejection.RateOutOfRange.shared,
            SharedRejection.NegativeFixedAmount.shared,
            SharedRejection.NameAlreadyUsed.shared,
            SharedRejection.CalculationLocked(referencingOrderSources: ["蝦皮", "賣貨便"]),
        ]

        // When
        let mapped = rejections.map { FeeItemRejection($0) }

        // Then
        #expect(
            mapped == [
                .invalidValue(.emptyName),
                .invalidValue(.rateOutOfRange),
                .invalidValue(.negativeFixedAmount),
                .nameAlreadyUsed,
                .calculationLocked(referencingOrderSources: ["蝦皮", "賣貨便"]),
            ]
        )
    }

    /// 驗證表單、刪除確認與通知任一個呈現時都算正在呈現，讓其他提示等它們關閉
    @Test("表單、刪除確認或通知任一個都算正在呈現")
    func isPresentingModal_各種呈現_只有都沒有時為否() {
        // Given
        let viewStates: [FeeItemManagementViewState] = [
            .makeSample(form: .makeSample()),
            .makeSample(deletionCandidate: "包材費"),
            .makeSample(notice: .deleteFailed),
            .sample,
        ]

        // When
        let results = viewStates.map(\.isPresentingModal)

        // Then
        #expect(results == [true, true, true, false])
    }

    /// 驗證存檔中與詢問合併時焦點不變，讓確認框關閉後能繼續輸入
    ///
    /// - Parameter field: 正在輸入的欄位
    @Test("表單還開著時焦點不變", arguments: [
        FeeItemManagementViewState.FocusedField.name,
        .value,
    ])
    func resolvedFocus_表單還開著_焦點不變(field: FeeItemManagementViewState.FocusedField) {
        // Given
        let previous = FeeItemManagementViewState.makeSample(form: .makeSample())
        let current = FeeItemManagementViewState.makeSample(
            form: .makeSample(name: "平台手續費", isMergeConfirmationPresented: true)
        )

        // When
        let focus = current.resolvedFocus(from: previous, current: field)

        // Then
        #expect(focus == field)
    }

    /// 驗證表單關閉時收起鍵盤；預設值讀不懂而沒有輸入欄時只收起該欄的鍵盤
    @Test("表單關閉或輸入欄消失時收起鍵盤")
    func resolvedFocus_表單關閉或輸入欄消失_收起鍵盤() {
        // Given
        let opened = FeeItemManagementViewState.makeSample(form: .makeSample())
        let closed = FeeItemManagementViewState.makeSample()
        let unreadable = FeeItemManagementViewState.makeSample(form: .makeSample(value: nil))

        // When
        let focuses = [
            closed.resolvedFocus(from: opened, current: .name),
            closed.resolvedFocus(from: opened, current: .value),
            unreadable.resolvedFocus(from: opened, current: .value),
            unreadable.resolvedFocus(from: opened, current: .name),
            opened.resolvedFocus(from: closed, current: nil),
        ]

        // Then
        #expect(focuses == [nil, nil, nil, .name, nil])
    }

    /// 驗證清單副標題依算法顯示百分比或金額，讀不懂時顯示「—」
    ///
    /// - Parameter scenario: 清單的一列與預期文字
    @Test("清單副標題依算法顯示百分比或金額", arguments: [
        SubtitleScenario(calculation: .rate, value: Decimal(literal: "0.05"), expected: "比例 5%"),
        SubtitleScenario(
            calculation: .rate,
            value: Decimal(literal: "0.0256"),
            expected: "比例 2.56%"
        ),
        SubtitleScenario(calculation: .rate, value: nil, expected: "比例 —"),
        SubtitleScenario(calculation: .fixedAmount, value: 30, expected: "固定金額 $30"),
        SubtitleScenario(calculation: .fixedAmount, value: nil, expected: "固定金額 —"),
    ])
    func subtitle_各種算法與數值_顯示對應文字(scenario: SubtitleScenario) {
        // Given
        let row = FeeItemListRow(
            name: "費用",
            calculation: scenario.calculation,
            defaultValue: scenario.value
        )

        // When
        let subtitle = row.subtitle(locale: Locale(identifier: "zh_TW"))

        // Then
        #expect(AppLanguage.traditionalChinese.resolve(subtitle) == scenario.expected)
    }

    /// 驗證新增與編輯使用各自的標題、送出文字與寫入失敗說明
    @Test("新增與編輯使用各自的文字")
    func form_新增與編輯_使用各自的文字() {
        // Given
        let forms = [
            FeeItemEditForm.makeSample(),
            FeeItemEditForm.makeSample(originalName: "平台手續費", name: "金流手續費"),
        ]

        // When
        let texts = forms.map {
            [$0.title, $0.submitTitle, $0.saveFailedMessage].map {
                AppLanguage.traditionalChinese.resolve($0)
            }
        }

        // Then
        #expect(
            texts == [
                ["新增費用項目", "新增", "新增失敗，請稍後再試。"],
                ["編輯費用項目", "儲存", "無法儲存費用項目的變更，請再試一次。"],
            ]
        )
    }

    /// 驗證有未儲存的變更或正在存檔時不能下滑關閉
    @Test("有未儲存的變更或正在存檔時不能下滑關閉")
    func isDismissDisabled_未儲存或存檔中_阻擋下滑關閉() {
        // Given
        let forms = [
            FeeItemEditForm.makeSample(),
            FeeItemEditForm.makeSample(hasUnsavedChanges: true),
            FeeItemEditForm.makeSample(isSaving: true),
        ]

        // When
        let results = forms.map(\.isDismissDisabled)

        // Then
        #expect(results == [false, true, true])
    }
}

// MARK: - Nested Types

extension FeeItemManagementViewStateTests {

    /// 清單副標題的一種情況
    struct SubtitleScenario: Sendable {

        /// 計算方式
        let calculation: FeeCalculation

        /// 保存的預設值
        let value: Decimal?

        /// 預期的繁體中文文字
        let expected: String
    }
}

private extension FeeItemManagementViewStateTests {

    /// 共用模組的清單內容
    typealias SharedContent = SharedPresentation.lookups.feeitems.FeeItemManagementContent
}

// MARK: - Private Method

private extension FeeItemManagementViewStateTests {

    /// 建立共用模組的狀態，沒有指定的欄位和讀到空的主檔時相同
    ///
    /// - Parameters:
    ///   - content: 清單內容，沒有指定時是讀到空的主檔
    ///   - deletionCandidate: 正在確認刪除的名稱
    ///   - notice: 要告知的失敗
    /// - Returns: 共用模組的狀態
    func makeState(
        content: (any SharedContent)? = nil,
        deletionCandidate: String? = nil,
        notice: SharedPresentation.lookups.LookupNotice? = nil
    ) -> SharedPresentation.lookups.feeitems.FeeItemManagementState {
        SharedPresentation.lookups.feeitems.FeeItemManagementState(
            content: content ?? SharedContent.Loaded(items: [], isRefreshFailed: false),
            form: nil,
            deletionCandidate: deletionCandidate,
            notice: notice
        )
    }
}
