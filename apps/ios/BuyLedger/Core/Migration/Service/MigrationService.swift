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

    /// 判斷能不能顯示主內容；先收到目前的關卡，之後每次改變收到一次，主內容可以出現後結束，工作可能還在執行
    var prepare: Prepare

    /// 送出一件工作後立刻返回
    var send: Send

    /// 取得狀態的串流，先收到目前的狀態，之後每次改變收到一次
    var statuses: Statuses

    /// 等到進行中的寫入、重做與遷移工作都結束
    var waitUntilIdle: WaitUntilIdle
}

// MARK: - Nested Types

extension MigrationService {

    /// `prepare` 的函式型別
    typealias Prepare = @Sendable () -> AsyncStream<MigrationStatus.LaunchGate>

    /// `send` 的函式型別
    ///
    /// - Parameter request: 要執行的工作
    typealias Send = @Sendable (_ request: MigrationRequest) -> Void

    /// `statuses` 的函式型別
    typealias Statuses = @Sendable () -> AsyncStream<MigrationStatus>

    /// `waitUntilIdle` 的函式型別
    typealias WaitUntilIdle = @Sendable () async -> Void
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
            prepare: {
                AsyncStream {
                    $0.yield(.ready)
                    $0.finish()
                }
            },
            send: { _ in },
            statuses: {
                AsyncStream {
                    $0.yield(MigrationStatus(gate: .ready))
                    $0.finish()
                }
            },
            waitUntilIdle: { }
        )
    }

    #endif

    /// 測試預設不執行任何工作，未覆寫時會回報未實作 issue
    static var testValue: Self {
        Self(
            prepare: unimplemented(
                "MigrationService.prepare",
                placeholder: AsyncStream {
                    $0.finish()
                }
            ),
            send: unimplemented("MigrationService.send"),
            statuses: unimplemented(
                "MigrationService.statuses",
                placeholder: AsyncStream {
                    $0.finish()
                }
            ),
            waitUntilIdle: unimplemented("MigrationService.waitUntilIdle")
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
