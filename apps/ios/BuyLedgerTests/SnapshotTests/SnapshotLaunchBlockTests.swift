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
        let block = example.block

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
        var block = Example.stateFileUnreadable.block
        block.hasFailedResolution = true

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

    /// 驗證復原失敗時在英文與最大輔助字級下，說明與系統提供的原因都完整換行，不擠掉按鈕
    @Test("復原失敗的原因在最大字級下完整換行")
    func launchBlockView_復原失敗且最大字級_文字完整換行() {
        // Given
        let reason = "“BuyLedger.store” couldn’t be moved because there isn’t enough space."

        // When
        let view = makeView(
            Example.switchBackupFailed.block,
            recoveryFailureReason: reason,
            language: .english
        )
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
            legacyStore: .pending(orderCount: 1_239),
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

    // spectra-scenario: primary-store-switch / Importing the legacy store again
    /// 驗證復原畫面在英文與最大輔助字級下，資料截止的日期與兩個按鈕仍完整換行
    @Test("復原畫面在最大字級下完整換行")
    func launchBlockView_復原畫面且最大字級_文字完整換行() {
        // Given
        let block = Example.legacyStoreRetired.block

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

    /// 驗證選擇動作後沒有通過裝置驗證時，多一行說明
    @Test
    func launchBlockView_沒有通過裝置驗證_說明需要驗證() {
        // Given
        let block = Example.damaged.block

        // When
        let view = makeView(block, hasFailedUnlock: true, language: .traditionalChinese)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: .light))
        )
    }

    /// 驗證選擇動作後因為裝置沒有設定密碼而沒有執行時，說明要先設定密碼
    @Test
    func launchBlockView_裝置沒有設定密碼_說明要先設定() {
        // Given
        let block = Example.damaged.block

        // When
        let view = makeView(
            block,
            hasFailedUnlock: true,
            isScreenLockMissing: true,
            language: .traditionalChinese
        )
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
        case stateFileUnreadable

        /// 判斷的結果寫不進狀態檔
        case stateFileUnwritable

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

        /// 開啟共用資料庫時連續終止
        case repeatedInterruptions

        /// 第一次安裝時建立不了共用資料庫
        case notCreated

        /// SwiftData 退役的紀錄寫不進狀態檔
        case retirementNotRecorded

        /// 移開共用資料庫沒有做完
        case moveAsideUnfinished

        /// 還沒匯入，連續開啟失敗之後先停下
        case openingInterrupted

        /// 還沒匯入，連續開啟失敗而 SwiftData 沒有訂單
        case openingInterruptedWithoutOrders

        /// SwiftData 沒有訂單，可以用共用資料庫還原
        case ordersRestorable

        /// SwiftData 沒有訂單，共用資料庫的內容不完整
        case ordersIncomplete

        /// SwiftData 已經退役，由使用者決定怎麼開始
        case legacyStoreRetired

        /// SwiftData 已經退役而且檔案不在
        case retiredStoreMissing

        /// 匯入或檢查沒有通過而沒有切換
        case switchAborted

        /// 空間不足而沒有切換，還沒有遷移後的資料
        case switchInsufficientSpace

        /// 匯入前備份不了 SwiftData，可以選擇復原它
        case switchBackupFailed

        /// 阻擋畫面的內容
        var block: LaunchBlock {
            LaunchBlock(
                reason: reason,
                legacyStore: legacyStore,
                sharedOrderCount: sharedOrderCount
            )
        }

        /// 阻擋的原因
        private var reason: LaunchBlockReason {
            switch self {
            case .newerState:
                .newerState

            case .stateFileUnreadable:
                .stateFileUnreadable(canRebuildFromLedger: true)

            case .stateFileUnwritable:
                .stateFileUnwritable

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

            case .repeatedInterruptions:
                .sharedUnavailable(.repeatedInterruptions)

            case .notCreated:
                .sharedUnavailable(.notCreated)

            case .retirementNotRecorded:
                .retirementNotRecorded

            case .moveAsideUnfinished:
                .moveAsideUnfinished

            case .openingInterrupted:
                .openingInterrupted(canMoveAside: false)

            case .openingInterruptedWithoutOrders:
                .openingInterrupted(canMoveAside: true)

            case .ordersRestorable:
                .legacyStoreEmpty(canRestore: true)

            case .ordersIncomplete:
                .legacyStoreEmpty(canRestore: false)

            case .legacyStoreRetired, .retiredStoreMissing:
                .legacyStoreRetired

            case .switchAborted:
                .switchAborted(.switchAborted)

            case .switchInsufficientSpace:
                .switchAborted(.insufficientSpace)

            case .switchBackupFailed:
                .switchAborted(.backupFailed)
            }
        }

        /// SwiftData 的狀況
        private var legacyStore: LegacyStoreSummary {
            switch self {
            case .notCreated:
                .missing

            case .fileMissing, .newerSchema, .unreadable, .damaged, .importNotCompleted,
                 .repeatedInterruptions, .legacyStoreRetired:
                .retired(dataThrough: Self.dataThrough, isStored: true)

            case .retiredStoreMissing:
                .retired(dataThrough: Self.dataThrough, isStored: false)

            case .openingInterruptedWithoutOrders, .ordersRestorable, .ordersIncomplete:
                .pending(orderCount: 0)

            case .newerState, .stateFileUnreadable, .stateFileUnwritable, .retirementNotRecorded,
                 .switchBackupFailed:
                .pending(orderCount: nil)

            case .insufficientSpace, .moveAsideUnfinished, .openingInterrupted, .switchAborted,
                 .switchInsufficientSpace:
                .pending(orderCount: 1_239)
            }
        }

        /// 共用資料庫的訂單筆數，讀不到時為 `nil`
        private var sharedOrderCount: Int? {
            switch self {
            case .newerState, .fileMissing, .newerSchema, .unreadable, .repeatedInterruptions,
                 .notCreated, .moveAsideUnfinished, .openingInterrupted,
                 .openingInterruptedWithoutOrders, .switchInsufficientSpace,
                 .switchBackupFailed:
                nil

            case .importNotCompleted, .legacyStoreRetired, .retiredStoreMissing:
                0

            case .stateFileUnreadable, .stateFileUnwritable, .insufficientSpace, .damaged,
                 .retirementNotRecorded, .ordersRestorable, .ordersIncomplete, .switchAborted:
                1_240
            }
        }

        /// 舊資料截止的時間，GMT 是 2027 年 3 月 1 日
        private static let dataThrough = EpochMilliseconds(1_803_924_000_000)
    }
}

// MARK: - Private Method

private extension SnapshotLaunchBlockTests {

    /// 建立不會執行動作的阻擋畫面
    ///
    /// - Parameters:
    ///   - block: 不能顯示主內容的原因、筆數與動作
    ///   - recoveryFailureReason: 上一次復原 SwiftData 失敗的原因
    ///   - hasFailedUnlock: 上一次選的動作是否沒有通過驗證
    ///   - isScreenLockMissing: 沒有通過是不是因為裝置沒有設定密碼
    ///   - language: 顯示的語言
    /// - Returns: 阻擋畫面
    func makeView(
        _ block: LaunchBlock,
        recoveryFailureReason: String? = nil,
        hasFailedUnlock: Bool = false,
        isScreenLockMissing: Bool = false,
        language: AppLanguage
    ) -> some View {
        LaunchBlockView(
            viewState: LaunchBlockViewState(
                block: block,
                recoveryFailureReason: recoveryFailureReason,
                hasFailedUnlock: hasFailedUnlock,
                isScreenLockMissing: isScreenLockMissing
            ),
            makeMigrationStatusModel: { _ in
                MigrationStatusModel(fixed: MigrationStatusViewState())
            },
            send: { _ in }
        )
        .environment(\.locale, language.locale)
        .environment(\.timeZone, .gmt)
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
