//
//  MigrationService.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Dependencies

/// 把遷移工作交給引擎，並提供遷移的狀態
struct MigrationService: Sendable {

    // MARK: - Properties

    /// 讀取遷移狀態並處理不能使用的共用資料庫，完成後才返回；根畫面出現之前呼叫
    var prepare: Prepare

    /// 送出一件工作後立刻返回
    var send: Send

    /// 取得模式的串流，先收到目前的模式，之後每次改變收到一次
    var modes: Modes

    /// 讀出狀態頁顯示的內容
    var report: Report
}

// MARK: - Nested Types

extension MigrationService {

    /// `prepare` 的函式型別
    typealias Prepare = @Sendable () async -> Void

    /// `send` 的函式型別
    ///
    /// - Parameter request: 要執行的工作
    typealias Send = @Sendable (_ request: MigrationRequest) -> Void

    /// `modes` 的函式型別
    typealias Modes = @Sendable () -> AsyncStream<MigrationMode>

    /// `report` 的函式型別
    typealias Report = @Sendable () async -> MigrationReport
}

// MARK: - DependencyKey

extension MigrationService: DependencyKey {

    /// 正式實作要用到 App 啟動時建立的共用容器，由 `AppLaunchConfigurator` 注入；沒有注入就使用時回報未實作 issue
    static var liveValue: Self {
        testValue
    }

    #if DEBUG

    /// Preview 停在還沒匯入，不執行任何工作；在正式 App 中誤用時偵錯版會立刻中止
    static var previewValue: Self {
        assert(
            RuntimeEnvironment.allowsPreviewStub,
            "MigrationService.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(
            prepare: { },
            send: { _ in },
            modes: {
                AsyncStream {
                    $0.yield(.notImported)
                    $0.finish()
                }
            },
            report: { MigrationReport(legacyRecordCounts: nil, ledger: .missing) }
        )
    }

    #endif

    /// 測試預設不執行任何工作，未覆寫時會回報未實作 issue
    static var testValue: Self {
        Self(
            prepare: unimplemented("MigrationService.prepare"),
            send: unimplemented("MigrationService.send"),
            modes: unimplemented(
                "MigrationService.modes",
                placeholder: AsyncStream {
                    $0.finish()
                }
            ),
            report: unimplemented(
                "MigrationService.report",
                placeholder: MigrationReport(legacyRecordCounts: nil, ledger: .missing)
            )
        )
    }
}

// MARK: - DependencyValues

extension DependencyValues {

    /// 供啟動流程與狀態頁取得遷移操作
    var migrationService: MigrationService {
        get { self[MigrationService.self] }
        set { self[MigrationService.self] = newValue }
    }
}
