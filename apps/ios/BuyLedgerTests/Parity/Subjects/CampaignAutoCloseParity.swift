//
//  CampaignAutoCloseParity.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

import Foundation

@testable import BuyLedger

/// 開團在結單日隔天自動轉為已收單
struct CampaignAutoCloseParity {

    // MARK: - Properties

    /// 主題名稱
    let name = "campaign-auto-close"

    /// 台北時區的 IANA 名稱
    private let taipei = "Asia/Taipei"

    /// 洛杉磯時區的 IANA 名稱，有日光節約時間
    private let losAngeles = "America/Los_Angeles"
}

// MARK: - Nested Types

extension CampaignAutoCloseParity {

    /// 案例輸入
    struct Input: Codable, ParityDatedInputProtocol {

        /// 要評估的開團
        var campaign: ParityCampaign

        /// 每週的第一天
        var firstWeekday = 1

        /// 當作現在的時間
        var nowEpochMillis: EpochMilliseconds

        /// 時區的 IANA 名稱
        var timeZone: String
    }

    /// 案例結果
    struct Expected: Codable {

        /// 評估後的收單狀態
        var status: CampaignStatus
    }
}

// MARK: - ParitySubjectProtocol

extension CampaignAutoCloseParity: ParitySubjectProtocol {

    /// 結單日當天與隔天、兩個時區、日光節約切換日與不評估的案例
    var cases: [ParityCase<Input>] {
        [
            makeCase(
                "ongoing until the close date ends in Taipei",
                closing: "2026-04-10T18:30:00.000+08:00",
                now: "2026-04-10T23:59:59.999+08:00",
                in: taipei
            ),
            makeCase(
                "closed when the next day starts in Taipei",
                closing: "2026-04-10T18:30:00.000+08:00",
                now: "2026-04-11T00:00:00.000+08:00",
                in: taipei
            ),
            makeCase(
                "ongoing until the close date ends in Los Angeles",
                closing: "2026-04-10T18:30:00.000-07:00",
                now: "2026-04-10T23:59:59.999-07:00",
                in: losAngeles
            ),
            makeCase(
                "closed when the next day starts in Los Angeles",
                closing: "2026-04-10T18:30:00.000-07:00",
                now: "2026-04-11T00:00:00.000-07:00",
                in: losAngeles
            ),
            makeCase(
                "same instants are still the close date in Taipei",
                closing: "2026-04-10T00:30:00.000+08:00",
                now: "2026-04-10T15:00:00.000+08:00",
                in: taipei
            ),
            makeCase(
                "same instants are the next day in Los Angeles",
                closing: "2026-04-10T00:30:00.000+08:00",
                now: "2026-04-10T15:00:00.000+08:00",
                in: losAngeles
            ),
            makeCase(
                "ongoing until a day of 23 hours ends",
                closing: "2026-03-08T00:00:00.000-08:00",
                now: "2026-03-08T23:59:59.999-07:00",
                in: losAngeles
            ),
            makeCase(
                "closed after a day of 23 hours",
                closing: "2026-03-08T00:00:00.000-08:00",
                now: "2026-03-09T00:00:00.000-07:00",
                in: losAngeles
            ),
            makeCase(
                "ongoing until a day of 25 hours ends",
                closing: "2026-11-01T00:00:00.000-07:00",
                now: "2026-11-01T23:59:59.999-08:00",
                in: losAngeles
            ),
            makeCase(
                "ongoing without a close date",
                closing: nil,
                now: "2026-12-31T12:00:00.000+08:00",
                in: taipei
            ),
            makeCase(
                "closed before the close date stays closed",
                closing: "2026-04-10T18:30:00.000+08:00",
                now: "2026-04-01T12:00:00.000+08:00",
                in: taipei,
                status: .closed
            ),
        ]
    }

    /// 評估開團是否要自動收單
    ///
    /// - Parameter input: 案例輸入
    /// - Returns: 評估後的收單狀態
    /// - Throws: 時區名稱不存在時拋出錯誤
    func evaluate(_ input: Input) throws(ParityFixtureError) -> Expected {
        let evaluated = input.campaign.campaign.evaluatingAutoClose(
            asOf: input.nowEpochMillis.date,
            calendar: try input.makeCalendar()
        )
        return Expected(status: evaluated.status)
    }
}

// MARK: - Private Method

private extension CampaignAutoCloseParity {

    /// 建立開團 `Spring` 的案例
    ///
    /// - Parameters:
    ///   - name: 案例名稱
    ///   - closeDate: 結單日期；`nil` 表示未設定
    ///   - now: 當作現在的時間
    ///   - timeZone: 時區的 IANA 名稱
    ///   - status: 評估前的收單狀態
    /// - Returns: 案例
    func makeCase(
        _ name: String,
        closing closeDate: EpochMilliseconds?,
        now: EpochMilliseconds,
        in timeZone: String,
        status: CampaignStatus = .ongoing
    ) -> ParityCase<Input> {
        ParityCase(
            name: name,
            input: Input(
                campaign: ParityCampaign(
                    id: "1",
                    openDateEpochMillis: "2026-01-01T00:00:00.000+08:00",
                    closeDateEpochMillis: closeDate,
                    status: status
                ),
                nowEpochMillis: now,
                timeZone: timeZone
            )
        )
    }
}
