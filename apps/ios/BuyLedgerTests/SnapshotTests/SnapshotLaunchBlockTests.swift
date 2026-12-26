//
//  SnapshotLaunchBlockTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import SnapshotTesting
import SwiftUI
import Testing

@testable import BuyLedger

/// `LaunchBlockView` 與 `LaunchPreparingView` 的快照測試，涵蓋每一種阻擋原因的淺色與深色外觀
@MainActor
struct SnapshotLaunchBlockTests {

    /// 驗證每一種阻擋原因在淺色與深色外觀下的標題、說明、筆數與按鈕，畫面符合基準圖
    ///
    /// - Parameters:
    ///   - example: 要拍攝的原因
    ///   - style: 淺色或深色外觀
    @Test(arguments: Example.allCases, [UIUserInterfaceStyle.light, .dark])
    func launchBlockView_各種原因_顯示對應說明與動作(
        example: Example,
        style: UIUserInterfaceStyle
    ) {
        // Given
        let block = LaunchBlock(
            reason: example.reason,
            legacyOrderCount: example.legacyOrderCount,
            sharedOrderCount: example.sharedOrderCount
        )

        // When
        let view = makeView(block, language: .traditionalChinese)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: style)),
            named: "\(example.rawValue)-\(name(of: style))"
        )
    }

    /// 驗證動作沒有做完時多一行說明，在英文與最大輔助字級下仍完整換行
    @Test
    func launchBlockView_英文最大字級且動作沒有做完_文字完整換行() {
        // Given
        let block = LaunchBlock(
            reason: Example.photosMissing.reason,
            legacyOrderCount: 1_239,
            sharedOrderCount: 1_240,
            hasFailedResolution: true
        )

        // When
        let view = makeView(block, language: .english)
            .dynamicTypeSize(.accessibility5)
            .frame(width: 393, height: 3_200)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: .light))
        )
    }

    /// 驗證沒有切換時在英文與最大輔助字級下，說明、筆數與兩個按鈕仍完整換行
    @Test("切換沒有完成的畫面在最大字級下完整換行")
    func launchBlockView_切換沒有完成且最大字級_文字完整換行() {
        // Given
        let block = LaunchBlock(
            reason: .switchAborted(.repeatedInterruptions),
            legacyOrderCount: 1_239,
            sharedOrderCount: 1_240,
            hasFailedResolution: true
        )

        // When
        let view = makeView(block, language: .english)
            .dynamicTypeSize(.accessibility5)
            .frame(width: 393, height: 3_200)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: .light))
        )
    }

    // spectra-scenario: primary-store-switch / Neither store can be opened
    /// 驗證兩個資料庫都打不開時，說明兩份資料都無法開啟，並提供改用空白資料庫的按鈕
    ///
    /// - Parameter style: 淺色或深色外觀
    @Test(arguments: [UIUserInterfaceStyle.light, .dark])
    func launchBlockView_兩個資料庫都打不開_提供復原(style: UIUserInterfaceStyle) {
        // Given
        let block = LaunchBlock(
            reason: Example.unreadable.reason,
            isLegacyStoreAvailable: false
        )

        // When
        let view = makeView(block, language: .traditionalChinese)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: style)),
            named: name(of: style)
        )
    }

    /// 驗證選擇動作後沒有通過裝置驗證時，多一行說明
    @Test
    func launchBlockView_沒有通過裝置驗證_說明需要驗證() {
        // Given
        let block = LaunchBlock(
            reason: Example.damaged.reason,
            legacyOrderCount: 1_239,
            sharedOrderCount: 1_240
        )

        // When
        let view = makeView(block, hasFailedUnlock: true, language: .traditionalChinese)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: .light))
        )
    }

    // spectra-scenario: persistence-failure-recovery / Degraded launch shows only the failure screen
    // spectra-scenario: honest-state-feedback / Volatile fallback is never presented as normal operation
    // spectra-scenario: honest-state-feedback / Recovery instruction is actionable
    /// 驗證 SwiftData 要先復原時，根畫面只顯示持久層失敗畫面，不顯示主內容
    @Test
    func rootView_SwiftData打不開_只顯示失敗畫面() {
        // Given
        let phase = AppSessionViewState.Phase.storeUnavailable(PersistenceFailureViewState())

        // When
        let view = makePhaseView(phase)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: .light))
        )
    }

    /// 驗證深色外觀與最大字級時，持久層失敗畫面的說明與按鈕都看得到，畫面符合基準圖
    ///
    /// - Note: 復原按鈕的 prominent 樣式在離屏渲染會整張變黑，改於 key window 渲染
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    @Test("持久層失敗畫面的深色外觀與最大字級", arguments: AppearanceVariant.allCases)
    func rootView_SwiftData打不開_不同外觀與字級都看得到(variant: AppearanceVariant) {
        // Given
        let phase = AppSessionViewState.Phase.storeUnavailable(PersistenceFailureViewState())

        // When
        let view = makePhaseView(phase)
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
            .frame(width: 393, height: variant.height(regular: 852, largest: 2_000))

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

    /// 驗證主內容出現之前，根畫面只顯示關卡對應的空白、準備中或阻擋畫面
    ///
    /// - Parameter example: 要拍攝的關卡
    @Test(arguments: GateExample.allCases)
    func rootView_主內容出現之前_只顯示關卡的畫面(example: GateExample) {
        // Given
        let phase = example.phase

        // When
        let view = makePhaseView(phase)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: .light)),
            named: example.rawValue
        )
    }

    /// 驗證準備畫面在淺色與深色外觀下的內容，畫面符合基準圖
    ///
    /// - Parameter style: 淺色或深色外觀
    @Test(arguments: [UIUserInterfaceStyle.light, .dark])
    func launchPreparingView_正在更新資料_顯示進度與說明(style: UIUserInterfaceStyle) {
        // Given

        // When
        let view = LaunchPreparingView()
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: style)),
            named: name(of: style)
        )
    }

    /// 驗證準備畫面在最大輔助字級下顯示全部文字，不截斷；高度放得下全部內容，不驗證捲動
    @Test
    func launchPreparingView_最大字級_文字不截斷() {
        // Given

        // When
        let view = LaunchPreparingView()
            .environment(\.locale, AppLanguage.english.locale)
            .dynamicTypeSize(.accessibility5)
            .frame(width: 874, height: 900)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: .light))
        )
    }
}

// MARK: - Nested Types

extension SnapshotLaunchBlockTests {

    /// 持久層失敗畫面要驗證的外觀與字級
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

    /// 主內容出現之前的關卡
    enum GateExample: String, CaseIterable, Sendable {

        /// 正在判斷
        case checking

        /// 正在更新資料
        case preparing

        /// 不能顯示主內容
        case blocked

        /// 根畫面收到的啟動階段
        var phase: AppSessionViewState.Phase {
            switch self {
            case .checking:
                .checking

            case .preparing:
                .preparing

            case .blocked:
                .blocked(LaunchBlockViewState(block: LaunchBlock(reason: .newerState)))
            }
        }
    }

    /// 要拍攝的阻擋原因
    enum Example: String, CaseIterable, Sendable {

        /// 狀態檔由較新的版本寫入
        case newerState

        /// 狀態檔讀不到
        case stateFileUnavailable

        /// 空間不夠寫冷備份
        case insufficientSpace

        /// 找不到共用資料庫
        case fileMissing

        /// 共用資料庫由較新的版本寫入
        case newerSchema

        /// 共用資料庫打不開
        case unreadable

        /// 共用資料庫毀損
        case damaged

        /// 共用資料庫沒有匯入完成
        case importNotCompleted

        /// 共用資料庫沒有訂單
        case ordersMissing

        /// 開啟共用資料庫時連續終止
        case repeatedInterruptions

        /// 寫回第一次沒有完成，只能重試
        case firstLandingFailed

        /// 寫回時連續終止
        case interrupted

        /// 寫回之後仍然不同
        case notEqual

        /// 有照片在兩邊都找不到
        case photosMissing

        /// SwiftData 沒有訂單，可以用共用資料庫還原
        case ordersRestorable

        /// SwiftData 沒有訂單，共用資料庫的內容不完整
        case ordersIncomplete

        /// 匯入或檢查沒有通過而沒有切換
        case switchAborted

        /// 空間不足而沒有切換，還沒有遷移後的資料
        case switchInsufficientSpace

        /// 阻擋的原因
        var reason: LaunchBlockReason {
            switch self {
            case .newerState:
                .newerState

            case .stateFileUnavailable:
                .stateFileUnavailable

            case .insufficientSpace:
                .insufficientSpace(requiredByteCount: 48_000_000)

            case .fileMissing:
                .sharedUnavailable(.fileMissing)

            case .newerSchema:
                .sharedUnavailable(.newerSchema)

            case .unreadable:
                .sharedUnavailable(.unreadable)

            case .damaged:
                .sharedUnavailable(.damaged)

            case .importNotCompleted:
                .sharedUnavailable(.importNotCompleted)

            case .ordersMissing:
                .sharedUnavailable(.ordersMissing)

            case .repeatedInterruptions:
                .sharedUnavailable(.repeatedInterruptions)

            case .firstLandingFailed:
                .landingFailed(.failed, attemptCount: 1)

            case .interrupted:
                .landingFailed(.interrupted, attemptCount: 2)

            case .notEqual:
                .landingFailed(.notEqual, attemptCount: 2)

            case .photosMissing:
                .landingFailed(
                    .photosMissing(orderIDs: ["A0005", "A0012", "A0107"]),
                    attemptCount: 1
                )

            case .ordersRestorable:
                .legacyStoreEmpty(canRestore: true)

            case .ordersIncomplete:
                .legacyStoreEmpty(canRestore: false)

            case .switchAborted:
                .switchAborted(.switchAborted)

            case .switchInsufficientSpace:
                .switchAborted(.insufficientSpace)
            }
        }

        /// SwiftData 的訂單筆數
        var legacyOrderCount: Int {
            switch self {
            case .ordersRestorable, .ordersIncomplete:
                0

            default:
                1_239
            }
        }

        /// 共用資料庫的訂單筆數，讀不到時為 `nil`
        var sharedOrderCount: Int? {
            switch self {
            case .newerState, .stateFileUnavailable, .fileMissing, .newerSchema, .unreadable,
                 .repeatedInterruptions, .switchInsufficientSpace:
                nil

            case .importNotCompleted, .ordersMissing:
                0

            case .insufficientSpace, .damaged, .firstLandingFailed, .interrupted, .notEqual,
                 .photosMissing, .ordersRestorable, .ordersIncomplete, .switchAborted:
                1_240
            }
        }
    }
}

// MARK: - Private Method

private extension SnapshotLaunchBlockTests {

    /// 建立不會執行動作的阻擋畫面
    ///
    /// - Parameters:
    ///   - block: 不能顯示主內容的原因、筆數與動作
    ///   - hasFailedUnlock: 上一次選的動作是否沒有通過驗證
    ///   - language: 顯示的語言
    /// - Returns: 阻擋畫面
    func makeView(
        _ block: LaunchBlock,
        hasFailedUnlock: Bool = false,
        language: AppLanguage
    ) -> some View {
        LaunchBlockView(
            viewState: LaunchBlockViewState(block: block, hasFailedUnlock: hasFailedUnlock),
            makeMigrationStatusModel: { _ in
                MigrationStatusModel(fixed: MigrationStatusViewState())
            },
            send: { _ in }
        )
        .environment(\.locale, language.locale)
    }

    /// 建立根畫面依啟動階段切換的部分，主內容以紅色代替，出現時會和基準圖不同
    ///
    /// - Parameter phase: 啟動的階段
    /// - Returns: 使用預設語言的畫面
    func makePhaseView(_ phase: AppSessionViewState.Phase) -> some View {
        LaunchPhaseView(
            phase: phase,
            makeMigrationStatusModel: { _ in
                MigrationStatusModel(fixed: MigrationStatusViewState())
            },
            send: { _ in },
            mainContent: { Color.red }
        )
        .environment(\.locale, AppLanguage.traditionalChinese.locale)
    }

    /// 取得基準圖檔名使用的外觀名稱
    ///
    /// - Parameter style: 淺色或深色外觀
    /// - Returns: 外觀名稱
    func name(of style: UIUserInterfaceStyle) -> String {
        style == .dark ? "dark" : "light"
    }
}
