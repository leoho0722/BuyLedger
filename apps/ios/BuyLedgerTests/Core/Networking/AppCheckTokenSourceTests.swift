//
//  AppCheckTokenSourceTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation
import Testing

@testable import BuyLedger

/// `AppCheckTokenSource` 的單元測試，涵蓋等待上限、取消與錯誤分類
@Suite(.timeLimit(.hangLimit))
struct AppCheckTokenSourceTests {

    /// 驗證取得的 token 原樣交回，重複的答覆不影響結果
    ///
    /// - Throws: 取得 token 失敗時丟出錯誤
    @Test
    func token_重複答覆_使用第一個() async throws {
        // Given
        let source = AppCheckTokenSource(clock: ManualClock()) { _, completion in
            completion(.success("first"))
            completion(.success("second"))
        }

        // When
        let token = try await source.token(.cached)

        // Then
        #expect(token == "first")
    }

    /// 驗證 App Check 超過 15 秒沒有答覆時是傳輸失敗，之後才到的答覆不處理
    ///
    /// - Throws: 沒有丟出錯誤時由 `#require` 丟出測試斷言錯誤
    @Test
    func token_超過15秒沒有答覆_傳輸失敗() async throws {
        // Given
        let clock = ManualClock()
        let completions = LockedValue<[@Sendable (AppCheckTokenSource.Answer) -> Void]>([])
        let source = AppCheckTokenSource(clock: clock) { _, completion in
            completions.withValue { $0.append(completion) }
        }
        let task = Task { await failure(of: source, request: .cached) }
        await clock.waitForSleeper()
        let delays = clock.pendingDelays

        // When
        clock.advance(by: .seconds(15))
        let failure = await task.value
        completions.value.first?(.success("late"))

        // Then
        let error = try #require(failure)
        #expect(delays == [.seconds(15)])
        #expect(ParityNetworkFailure(error).kind == .transport)
        #expect(completions.value.count == 1)
    }

    /// 驗證等待期間取消時立刻返回，不等 App Check 答覆
    ///
    /// - Throws: 沒有丟出錯誤時由 `#require` 丟出測試斷言錯誤
    @Test
    func token_等待時取消_立刻返回() async throws {
        // Given
        let hasStarted = Signal()
        let source = AppCheckTokenSource(clock: ManualClock()) { _, _ in
            hasStarted.send()
        }
        let task = Task { await failure(of: source, request: .limitedUse) }
        await hasStarted.wait()

        // When
        task.cancel()
        let failure = await task.value

        // Then
        #expect(ParityNetworkFailure(try #require(failure)).kind == .transport)
    }

    // spectra-scenario: network-error-handling / An app verification failure keeps the App Check error
    /// 驗證只有連不上伺服器是傳輸失敗，其他原因都是 App 驗證失敗，兩者都帶著 App Check 的錯誤
    ///
    /// - Parameter code: App Check 的錯誤代碼
    /// - Throws: 沒有丟出錯誤時由 `#require` 丟出測試斷言錯誤
    @Test(arguments: AppCheckTestSupport.ErrorCode.allCases)
    func token_AppCheck回報錯誤_依原因分類(code: AppCheckTestSupport.ErrorCode) async throws {
        // Given
        let source = AppCheckTokenSource(clock: ManualClock()) { _, completion in
            completion(.failure(AppCheckTestSupport().makeError(code: code)))
        }

        // When
        let failure = await failure(of: source, request: .cached)

        // Then
        let error = try #require(failure)
        let expectedKind: ParityNetworkFailure.Kind
            = code == .serverUnreachable ? .transport : .appVerification
        #expect(ParityNetworkFailure(error).kind == expectedKind)
        #expect(error.underlyingError?.domain == "com.firebase.appCheck")
        #expect(error.underlyingError?.code == code.rawValue)
    }

    /// 驗證診斷紀錄列出每一層錯誤的網域與代碼，不含說明文字與網址
    @Test
    func diagnosis_有底層錯誤_只列出網域與代碼() {
        // Given
        let underlying = NSError(
            domain: "com.apple.devicecheck.error",
            code: 2,
            userInfo: [
                NSLocalizedDescriptionKey: "回應內容",
                NSURLErrorFailingURLStringErrorKey: "https://example.com/attest",
            ]
        )
        let error = NSError(
            domain: "com.firebase.appCheck",
            code: 0,
            userInfo: [NSUnderlyingErrorKey: underlying]
        )

        // When
        let diagnosis = AppCheckTokenSource.Failure(error: error).diagnosis

        // Then
        #expect(diagnosis == "com.firebase.appCheck 0 → com.apple.devicecheck.error 2")
    }

    /// 驗證伺服器拒絕時多列出狀態碼，不含同一段說明的網址與回應內容
    @Test
    func diagnosis_伺服器拒絕_加上狀態碼() {
        // Given
        let reason = """
            The server responded with an error:
             - URL: https://example.com/apps/1234:exchangeAppAttestAttestation
             - HTTP status code: 403
             - Response body: {"error": "App attestation failed."}
            """
        let error = NSError(
            domain: "com.firebase.appCheck",
            code: 0,
            userInfo: [NSLocalizedFailureReasonErrorKey: reason]
        )

        // When
        let diagnosis = AppCheckTokenSource.Failure(error: error).diagnosis

        // Then
        #expect(diagnosis == "com.firebase.appCheck 0 (HTTP 403)")
    }

    /// 驗證 Firebase 沒有初始化時回報 App 驗證失敗而不當掉；單元測試的 host 不初始化 Firebase
    ///
    /// - Throws: 沒有丟出錯誤時由 `#require` 丟出測試斷言錯誤
    @Test
    func init_Firebase沒有初始化_回報App驗證失敗() async throws {
        // Given
        let source = AppCheckTokenSource(clock: ManualClock())

        // When
        let failure = await failure(of: source, request: .cached)

        // Then
        let error = try #require(failure)
        #expect(ParityNetworkFailure(error).kind == .appVerification)
        #expect(error.underlyingError?.domain == "com.leoho.BuyLedger.networking")
        #expect(error.underlyingError?.code == 3)
    }
}

// MARK: - Private Method

private extension AppCheckTokenSourceTests {

    /// 要求 token 並取得丟出的錯誤
    ///
    /// - Parameters:
    ///   - source: token 的來源
    ///   - request: 要取得哪一種 token
    /// - Returns: 丟出的錯誤；取得 token 時為 `nil`
    func failure(
        of source: AppCheckTokenSource,
        request: AppCheckTokenKind
    ) async -> APIError? {
        do {
            _ = try await source.token(request)
            return nil
        } catch {
            return error
        }
    }
}
