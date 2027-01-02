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

/// `LaunchBlockView`、`LaunchPreparingView` 與 `PersistenceFailureView` 的快照測試，涵蓋每一種阻擋原因的淺色與深色外觀
@MainActor
struct SnapshotLaunchBlockTests {

    /// 驗證每一種阻擋原因在淺色與深色外觀下的標題、說明、筆數與按鈕，畫面符合基準圖
    ///
    /// - Parameters:
    ///   - example: 要拍攝的原因
    ///   - style: 淺色或深色外觀
    @Test(arguments: Example.all, [UIUserInterfaceStyle.light, .dark])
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
            named: "\(example.name)-\(name(of: style))"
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
            reason: .switchNotCompleted(.repeatedInterruptions),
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
    func launchPhaseView_SwiftData打不開_只顯示失敗畫面() {
        // Given
        let phase = AppSessionViewState.Phase.legacyStoreUnavailable(PersistenceFailureViewState())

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
    @Test("持久層失敗畫面的深色外觀與最大字級", arguments: SnapshotAppearance.darkAndLargestText)
    func launchPhaseView_SwiftData打不開_不同外觀與字級都看得到(variant: SnapshotAppearance) {
        // Given
        let phase = AppSessionViewState.Phase.legacyStoreUnavailable(PersistenceFailureViewState())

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
            named: variant.name
        )
    }

    /// 驗證資料無法開啟時，阻斷畫面顯示說明文字與「改用空白資料庫繼續」按鈕，畫面符合基準圖
    ///
    /// - Note: 復原按鈕的 prominent 玻璃樣式在離屏渲染會整張變黑，改於 key window 渲染
    @Test
    func persistenceFailureView_持久化錯誤_符合基準圖() {
        // Given

        // When
        let view = PersistenceFailureView(
            viewState: PersistenceFailureViewState(),
            send: { _ in }
        )
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證主內容出現之前，根畫面只顯示關卡對應的空白、準備中或阻擋畫面
    ///
    /// - Parameter example: 要拍攝的關卡
    @Test(arguments: GateExample.all)
    func launchPhaseView_主內容出現之前_只顯示關卡的畫面(example: GateExample) {
        // Given
        let phase = example.phase

        // When
        let view = makePhaseView(phase)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: .light)),
            named: example.name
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

    /// 主內容出現之前的關卡
    struct GateExample: CustomTestStringConvertible, Sendable {

        /// 所有要拍攝的關卡
        static let all = [
            Self(name: "checking", phase: .checking),
            Self(name: "preparing", phase: .preparing),
            // 不能顯示主內容
            Self(
                name: "blocked",
                phase: .blocked(LaunchBlockViewState(block: LaunchBlock(reason: .newerState)))
            ),
        ]

        /// 基準圖檔名使用的名稱
        let name: String

        /// 根畫面收到的啟動階段
        let phase: AppSessionViewState.Phase

        /// 顯示在測試結果裡的關卡名稱
        var testDescription: String {
            name
        }
    }

    /// 要拍攝的阻擋原因
    struct Example: CustomTestStringConvertible, Sendable {

        /// 狀態檔讀不到
        static let stateFileUnreadable = Self(
            name: "stateFileUnreadable",
            block: LaunchBlock(
                reason: .stateFileUnreadable(canRebuildFromLedger: true),
                legacyStore: .pending(orderCount: nil),
                sharedOrderCount: 1_240
            )
        )

        /// 共用資料庫毀損
        static let damaged = Self(
            name: "damaged",
            block: LaunchBlock(
                reason: .sharedUnavailable(.damaged),
                legacyStore: retiredStore,
                sharedOrderCount: 1_240
            )
        )

        /// SwiftData 已經退役，由使用者決定怎麼開始
        static let legacyStoreRetired = Self(
            name: "legacyStoreRetired",
            block: LaunchBlock(
                reason: .legacyStoreRetired,
                legacyStore: retiredStore,
                sharedOrderCount: 0
            )
        )

        /// 匯入前備份不了 SwiftData，可以選擇復原它
        static let switchBackupFailed = Self(
            name: "switchBackupFailed",
            block: LaunchBlock(
                reason: .switchNotCompleted(.backupFailed),
                legacyStore: .pending(orderCount: nil)
            )
        )

        /// 所有要拍攝的原因
        static let all: [Example] = [
            // 狀態檔由較新的版本寫入
            Self(
                name: "newerState",
                block: LaunchBlock(reason: .newerState, legacyStore: .pending(orderCount: nil))
            ),
            stateFileUnreadable,
            // 判斷的結果寫不進狀態檔
            Self(
                name: "stateFileUnwritable",
                block: LaunchBlock(
                    reason: .stateFileUnwritable,
                    legacyStore: .pending(orderCount: nil),
                    sharedOrderCount: 1_240
                )
            ),
            // 空間不夠寫冷備份
            Self(
                name: "insufficientSpace",
                block: LaunchBlock(
                    reason: .insufficientSpace(requiredByteCount: 48_000_000),
                    legacyStore: .pending(orderCount: 1_239),
                    sharedOrderCount: 1_240
                )
            ),
            // 找不到共用資料庫
            Self(
                name: "fileMissing",
                block: LaunchBlock(
                    reason: .sharedUnavailable(.fileMissing),
                    legacyStore: retiredStore
                )
            ),
            // 共用資料庫由較新的版本寫入
            Self(
                name: "newerSchema",
                block: LaunchBlock(
                    reason: .sharedUnavailable(.newerSchema),
                    legacyStore: retiredStore
                )
            ),
            // 共用資料庫打不開
            Self(
                name: "unreadable",
                block: LaunchBlock(
                    reason: .sharedUnavailable(.unreadable),
                    legacyStore: retiredStore
                )
            ),
            damaged,
            // 共用資料庫沒有匯入完成
            Self(
                name: "importNotCompleted",
                block: LaunchBlock(
                    reason: .sharedUnavailable(.importNotCompleted),
                    legacyStore: retiredStore,
                    sharedOrderCount: 0
                )
            ),
            // 開啟共用資料庫時連續終止
            Self(
                name: "repeatedInterruptions",
                block: LaunchBlock(
                    reason: .sharedUnavailable(.repeatedInterruptions),
                    legacyStore: retiredStore
                )
            ),
            // 第一次安裝時建立不了共用資料庫
            Self(
                name: "notCreated",
                block: LaunchBlock(reason: .sharedUnavailable(.notCreated))
            ),
            // SwiftData 退役的紀錄寫不進狀態檔
            Self(
                name: "retirementNotRecorded",
                block: LaunchBlock(
                    reason: .retirementNotRecorded,
                    legacyStore: .pending(orderCount: nil),
                    sharedOrderCount: 1_240
                )
            ),
            // 移開共用資料庫沒有做完
            Self(
                name: "moveAsideUnfinished",
                block: LaunchBlock(
                    reason: .moveAsideUnfinished,
                    legacyStore: .pending(orderCount: 1_239)
                )
            ),
            // 還沒匯入，連續開啟失敗之後先停下
            Self(
                name: "openingInterrupted",
                block: LaunchBlock(
                    reason: .openingInterrupted(canMoveAside: false),
                    legacyStore: .pending(orderCount: 1_239)
                )
            ),
            // 還沒匯入，連續開啟失敗而 SwiftData 沒有訂單
            Self(
                name: "openingInterruptedWithoutOrders",
                block: LaunchBlock(
                    reason: .openingInterrupted(canMoveAside: true),
                    legacyStore: .pending(orderCount: 0)
                )
            ),
            // SwiftData 沒有訂單，可以用共用資料庫還原
            Self(
                name: "ordersRestorable",
                block: LaunchBlock(
                    reason: .legacyStoreEmpty(canRestore: true),
                    legacyStore: .pending(orderCount: 0),
                    sharedOrderCount: 1_240
                )
            ),
            // SwiftData 沒有訂單，共用資料庫的內容不完整
            Self(
                name: "ordersIncomplete",
                block: LaunchBlock(
                    reason: .legacyStoreEmpty(canRestore: false),
                    legacyStore: .pending(orderCount: 0),
                    sharedOrderCount: 1_240
                )
            ),
            legacyStoreRetired,
            // SwiftData 已經退役而且檔案不在
            Self(
                name: "retiredStoreMissing",
                block: LaunchBlock(
                    reason: .legacyStoreRetired,
                    legacyStore: .retired(dataThrough: dataThrough, isStored: false),
                    sharedOrderCount: 0
                )
            ),
            // 匯入或檢查沒有通過而沒有切換
            Self(
                name: "switchAborted",
                block: LaunchBlock(
                    reason: .switchNotCompleted(.switchAborted),
                    legacyStore: .pending(orderCount: 1_239),
                    sharedOrderCount: 1_240
                )
            ),
            // 空間不足而沒有切換，還沒有遷移後的資料
            Self(
                name: "switchInsufficientSpace",
                block: LaunchBlock(
                    reason: .switchNotCompleted(.insufficientSpace),
                    legacyStore: .pending(orderCount: 1_239)
                )
            ),
            switchBackupFailed,
        ]

        /// 舊資料截止的時間，GMT 是 2027 年 3 月 1 日
        private static let dataThrough = EpochMilliseconds(1_803_924_000_000)

        /// 已經退役而檔案還在的 SwiftData
        private static let retiredStore = LegacyStoreSummary.retired(
            dataThrough: dataThrough,
            isStored: true
        )

        /// 基準圖檔名使用的名稱
        let name: String

        /// 阻擋畫面的內容
        let block: LaunchBlock

        /// 顯示在測試結果裡的原因名稱
        var testDescription: String {
            name
        }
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
