//
//  AppSessionStoreBridgeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedCapabilities
import BuyLedgerSharedPresentation
import KotlinCoroutineSupport
import KotlinRuntime
import Testing

@testable import BuyLedger

/// Swift 端經外觀類別使用 App 層級共用 Store 的單元測試，啟動準備由 Swift 類別提供
///
/// - Note: 狀態沒有送出或觀察沒有結束時會一直等，以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.hangLimit))
struct AppSessionStoreBridgeTests {

    /// 驗證第一個狀態就是 Swift 提供的處置畫面，選擇後代碼與說明原樣交回 Swift，之後送出的結果改變階段
    ///
    /// - Throws: 建立共用物件或讀取串流失敗時丟出錯誤
    @Test("選擇處置後代碼與說明原樣交回 Swift，並收到之後的結果")
    func makeAppSessionStore_選擇處置_原樣交回並收到結果() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let preparer = ResolvablePreparer()
            let facade = environment.object.makeAppSessionStore(preparer: preparer)
            let initial = facade.currentState()

            // When
            facade.send(intent: AppSessionIntent.ResolutionSelected(code: "retry"))
            for try await state in facade.state.asAsyncSequence() {
                if isDataAvailable(state) {
                    break
                }
            }
            let available = facade.currentState()
            facade.close()

            // Then
            #expect(!isDataAvailable(initial))
            #expect(initial.legacyData == nil)
            #expect(preparer.requests.events == ["retry 原因說明"])
            #expect(available.legacyData == .IMPORTED)
            #expect(facade.takeOutputs().isEmpty)
        }
    }

    /// 驗證關閉後結束 Swift 端的觀察，再送出意圖不交給 Swift
    ///
    /// - Throws: 建立共用物件或讀取串流失敗時丟出錯誤
    @Test("關閉後結束 Swift 端的觀察，送出意圖沒有作用")
    func close_觀察中_結束觀察而且意圖沒有作用() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let preparer = ResolvablePreparer()
            let facade = environment.object.makeAppSessionStore(preparer: preparer)
            await preparer.started.wait()

            // When
            facade.close()
            facade.send(intent: AppSessionIntent.ResolutionSelected(code: "retry"))
            await preparer.stopped.wait()

            // Then
            #expect(preparer.requests.events == [])
            #expect(!isDataAvailable(facade.currentState()))
        }
    }
}

// MARK: - Nested Types

private extension AppSessionStoreBridgeTests {

    /// 送給 App 層級共用 Store 的意圖
    typealias AppSessionIntent = SharedPresentation.session.AppSessionIntent

    /// 一開始要由使用者處置，執行任何處置後資料就可以使用的啟動準備
    final class ResolvablePreparer: KotlinBase, SharedCapabilities.AppLaunchPreparer {

        /// 收到的處置，每筆是代碼加上說明
        let requests = EventLog()

        /// 開始觀察時送出
        let started = Signal()

        /// 觀察結束時送出
        let stopped = Signal()

        /// 做完的處置，觀察端每收到一次就送出可以使用
        private let resolutions = AsyncStream.makeStream(of: Void.self)

        /// 是否已經做完處置
        private let isResolved = LockedValue(false)

        /// 目前的結果
        ///
        /// - Returns: 做完處置之前是有一個處置可以選的結果，之後是資料可以使用
        func currentReadiness() -> any SharedCapabilities.LaunchReadiness {
            guard !isResolved.value else {
                return SharedCapabilities.LaunchReadiness.DataAvailable(legacyData: .IMPORTED)
            }

            return SharedCapabilities.LaunchReadiness.NeedsResolution(
                resolutions: [
                    SharedCapabilities.LaunchResolutionOption(
                        code: "retry",
                        needsConfirmation: false,
                        needsUnlock: false
                    ),
                ],
                explanation: "原因說明",
                hasFailedResolution: false,
                offersMigrationStatus: false,
                hidesContentWhileLocked: false
            )
        }

        /// 每做完一個處置就送出資料可以使用，直到被取消
        ///
        /// - Parameter emitter: 接收結果的物件
        /// - Throws: 呼叫端被取消時丟出 `CancellationError`
        func observe(emitter: any SharedCapabilities.LaunchReadinessEmitter) async throws {
            started.send()
            defer {
                stopped.send()
            }

            for await _ in resolutions.stream {
                emitter.emit(readiness: currentReadiness())
            }
            try Task.checkCancellation()
        }

        /// 記下處置並通知觀察端
        ///
        /// - Parameters:
        ///   - resolutionCode: 使用者選的處置
        ///   - explanation: 使用者做選擇時的說明
        func resolve(resolutionCode: String, explanation: String) async throws {
            requests.append("\(resolutionCode) \(explanation)")
            isResolved.setValue(true)
            resolutions.continuation.yield()
        }
    }
}

// MARK: - Private Method

private extension AppSessionStoreBridgeTests {

    /// 判斷是否可以顯示主內容
    ///
    /// - Parameter state: App 層級的狀態
    /// - Returns: 資料可以使用時為 `true`
    func isDataAvailable(_ state: SharedPresentation.session.AppSessionState) -> Bool {
        guard case .dataAvailable = state.phase.sealedType() else {
            return false
        }
        return true
    }
}
