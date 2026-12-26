//
//  LedgerRefreshGateTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// `LedgerRefreshGate` 的單元測試，逐條驗證收到通知與收到讀取結果的規則
struct LedgerRefreshGateTests {

    // MARK: - 收到通知

    // spectra-scenario: shared-presentation-store / A change before anything was loaded
    /// 驗證從沒載入過、也沒有在載入時忽略通知
    @Test("還沒載入也沒有在載入時忽略通知")
    func requestRefresh_沒有載入過_不處理() {
        // Given
        var gate = LedgerRefreshGate()

        // When
        let shouldRead = gate.requestRefresh(
            sequence: 2,
            currentSequence: 2,
            hasLoaded: false,
            isLoading: false
        )

        // Then
        #expect(shouldRead == false)
        #expect(gate == LedgerRefreshGate())
    }

    /// 驗證通知的序號不大於目前讀取的序號時不重讀
    ///
    /// - Parameter sequence: 通知的序號
    @Test("通知的序號不大於讀取序號時忽略", arguments: [Int64(2), Int64(3)])
    func requestRefresh_序號不大於讀取序號_不處理(sequence: Int64) {
        // Given
        var gate = LedgerRefreshGate()
        gate.beginRead(sequence: 3)
        let expected = gate

        // When
        let shouldRead = gate.requestRefresh(
            sequence: sequence,
            currentSequence: 3,
            hasLoaded: true,
            isLoading: false
        )

        // Then
        #expect(shouldRead == false)
        #expect(gate == expected)
    }

    // spectra-scenario: shared-presentation-store / A change during the first load
    /// 驗證第一次載入還在進行時只記下之後要補一次
    @Test("第一次載入進行中收到通知時記下之後補讀")
    func requestRefresh_第一次載入中_記下補讀() {
        // Given
        var gate = LedgerRefreshGate()
        gate.beginRead(sequence: 1)

        // When
        let shouldRead = gate.requestRefresh(
            sequence: 2,
            currentSequence: 2,
            hasLoaded: false,
            isLoading: true
        )

        // Then
        #expect(shouldRead == false)
        #expect(gate.needsRefresh)
        #expect(gate.readSequence == 1)
    }

    /// 驗證等待寫入回應期間只記下之後要補一次
    @Test("等待寫入回應時收到通知只記下之後補讀")
    func requestRefresh_暫停重讀_記下補讀() {
        // Given
        var gate = LedgerRefreshGate()
        gate.beginRead(sequence: 1)
        gate.isHoldingRefreshes = true

        // When
        let shouldRead = gate.requestRefresh(
            sequence: 2,
            currentSequence: 2,
            hasLoaded: true,
            isLoading: false
        )

        // Then
        #expect(shouldRead == false)
        #expect(gate.needsRefresh)
        #expect(gate.readSequence == 1)
    }

    /// 驗證已載入時記下目前的序號並重讀，不是通知帶來的序號
    @Test("已載入時記下目前的序號並重新讀取")
    func requestRefresh_序號較新_記下目前序號並讀取() {
        // Given
        var gate = LedgerRefreshGate()
        gate.beginRead(sequence: 1)

        // When
        let shouldRead = gate.requestRefresh(
            sequence: 2,
            currentSequence: 5,
            hasLoaded: true,
            isLoading: false
        )

        // Then
        #expect(shouldRead)
        #expect(gate.readSequence == 5)
        #expect(gate.needsRefresh == false)
    }

    /// 驗證重新讀取失敗清掉讀取序號之後，同一個序號的通知也會再讀
    @Test("重新讀取失敗之後，下一次通知一定重讀")
    func requestRefresh_讀取序號已清空_讀取() {
        // Given
        var gate = LedgerRefreshGate()
        gate.beginRead(sequence: 4)
        _ = gate.finishRead(sequence: 4, currentSequence: 4, isFirstLoad: false, isSuccess: false)

        // When
        let shouldRead = gate.requestRefresh(
            sequence: 4,
            currentSequence: 4,
            hasLoaded: true,
            isLoading: false
        )

        // Then
        #expect(shouldRead)
        #expect(gate.readSequence == 4)
    }

    // MARK: - 寫入結果之後重讀

    // spectra-scenario: shared-presentation-store / A refresh that started before a write
    /// 驗證寫入之後重讀時不比對序號，取消進行中的讀取
    @Test("寫入之後重讀時不比對序號")
    func restartRefresh_序號沒有變大_仍然讀取() {
        // Given
        var gate = LedgerRefreshGate()
        gate.beginRead(sequence: 3)

        // When
        let shouldRead = gate.restartRefresh(sequence: 3, hasLoaded: true, isLoading: false)

        // Then
        #expect(shouldRead)
        #expect(gate.readSequence == 3)
    }

    /// 驗證從沒載入過時，寫入之後不重讀
    @Test("寫入之後重讀時，沒有載入過就不處理")
    func restartRefresh_沒有載入過_不處理() {
        // Given
        var gate = LedgerRefreshGate()

        // When
        let shouldRead = gate.restartRefresh(sequence: 3, hasLoaded: false, isLoading: false)

        // Then
        #expect(shouldRead == false)
        #expect(gate == LedgerRefreshGate())
    }

    /// 驗證第一次載入中或等待寫入回應時，寫入之後只記下要補讀
    ///
    /// - Parameters:
    ///   - isLoading: 第一次載入是否還在進行
    ///   - isHolding: 是否在等寫入回應
    @Test(
        "寫入之後重讀時，第一次載入中或等待回應只記下補讀",
        arguments: [(true, false), (false, true)]
    )
    func restartRefresh_不能讀取_記下補讀(isLoading: Bool, isHolding: Bool) {
        // Given
        var gate = LedgerRefreshGate()
        gate.beginRead(sequence: 1)
        gate.isHoldingRefreshes = isHolding

        // When
        let shouldRead = gate.restartRefresh(
            sequence: 2,
            hasLoaded: !isLoading,
            isLoading: isLoading
        )

        // Then
        #expect(shouldRead == false)
        #expect(gate.needsRefresh)
        #expect(gate.readSequence == 1)
    }

    // MARK: - 收到讀取結果

    /// 驗證第一次載入的結果沒有過時就直接套用，讀取失敗也一樣
    ///
    /// - Parameter isSuccess: 是否讀到完整內容
    @Test("第一次載入的結果沒有過時時直接套用", arguments: [true, false])
    func finishRead_第一次載入沒有過時_套用(isSuccess: Bool) {
        // Given
        var gate = LedgerRefreshGate()
        gate.beginRead(sequence: 2)

        // When
        let resolution = gate.finishRead(
            sequence: 2,
            currentSequence: 2,
            isFirstLoad: true,
            isSuccess: isSuccess
        )

        // Then
        #expect(resolution == .apply)
        #expect(gate.readSequence == 2)
    }

    // spectra-scenario: shared-presentation-store / A change during the first load
    /// 驗證第一次載入途中收過通知時，套用後再讀一次
    @Test("第一次載入途中收到通知時套用後補讀")
    func finishRead_第一次載入途中有通知_套用後重讀() {
        // Given
        var gate = LedgerRefreshGate()
        gate.beginRead(sequence: 2)
        _ = gate.requestRefresh(
            sequence: 3,
            currentSequence: 3,
            hasLoaded: false,
            isLoading: true
        )

        // When
        let resolution = gate.finishRead(
            sequence: 2,
            currentSequence: 3,
            isFirstLoad: true,
            isSuccess: true
        )

        // Then
        #expect(resolution == .applyThenRefresh)
        #expect(gate.readSequence == 3)
        #expect(gate.needsRefresh == false)
    }

    /// 驗證第一次載入的序號已經落後時，通知還沒送到也套用後再讀一次
    @Test("第一次載入的序號落後時套用後補讀")
    func finishRead_第一次載入序號落後_套用後重讀() {
        // Given
        var gate = LedgerRefreshGate()
        gate.beginRead(sequence: 2)

        // When
        let resolution = gate.finishRead(
            sequence: 2,
            currentSequence: 4,
            isFirstLoad: true,
            isSuccess: false
        )

        // Then
        #expect(resolution == .applyThenRefresh)
        #expect(gate.readSequence == 4)
    }

    /// 驗證等待寫入回應時丟掉重新讀取的結果，即使它也過時了
    @Test("等待寫入回應時丟掉讀取結果並記下補讀")
    func finishRead_暫停重讀_丟棄() {
        // Given
        var gate = LedgerRefreshGate()
        gate.beginRead(sequence: 2)
        gate.isHoldingRefreshes = true

        // When
        let resolution = gate.finishRead(
            sequence: 2,
            currentSequence: 3,
            isFirstLoad: false,
            isSuccess: true
        )

        // Then
        #expect(resolution == .discard)
        #expect(gate.needsRefresh)
        #expect(gate.readSequence == 2)
    }

    // spectra-scenario: shared-presentation-store / Two changes in quick succession
    /// 驗證重新讀取的序號落後時丟掉結果並立刻再讀
    @Test("重新讀取的序號落後時丟掉並再讀一次")
    func finishRead_序號落後_再讀() {
        // Given
        var gate = LedgerRefreshGate()
        gate.beginRead(sequence: 2)

        // When
        let resolution = gate.finishRead(
            sequence: 2,
            currentSequence: 3,
            isFirstLoad: false,
            isSuccess: true
        )

        // Then
        #expect(resolution == .readAgain)
        #expect(gate.readSequence == 3)
    }

    /// 驗證重新讀取成功且沒有過時時套用
    @Test("重新讀取成功且沒有過時時套用")
    func finishRead_重新讀取成功_套用() {
        // Given
        var gate = LedgerRefreshGate()
        gate.beginRead(sequence: 2)

        // When
        let resolution = gate.finishRead(
            sequence: 2,
            currentSequence: 2,
            isFirstLoad: false,
            isSuccess: true
        )

        // Then
        #expect(resolution == .apply)
        #expect(gate.readSequence == 2)
    }

    // spectra-scenario: shared-presentation-store / A refresh fails
    /// 驗證重新讀取失敗時保留內容並清掉讀取序號
    @Test("重新讀取失敗時保留內容並清掉讀取序號")
    func finishRead_重新讀取失敗_清掉序號() {
        // Given
        var gate = LedgerRefreshGate()
        gate.beginRead(sequence: 2)

        // When
        let resolution = gate.finishRead(
            sequence: 2,
            currentSequence: 2,
            isFirstLoad: false,
            isSuccess: false
        )

        // Then
        #expect(resolution == .keepContent)
        #expect(gate.readSequence == nil)
    }
}
