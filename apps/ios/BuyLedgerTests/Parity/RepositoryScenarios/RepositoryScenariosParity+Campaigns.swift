//
//  RepositoryScenariosParity+Campaigns.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

@testable import BuyLedger

// MARK: - Computed Properties

extension RepositoryScenariosParity {

    /// 開團與行事曆提醒的案例
    var campaignCases: [ParityCase<RepositoryScenario>] {
        [
            ParityCase(name: "campaigns sharing an open date", input: campaignsSharingOpenDate),
            ParityCase(name: "saving campaigns", input: savingCampaigns),
            ParityCase(name: "removing a campaign", input: removingCampaign),
            ParityCase(name: "removing one of two same named campaigns", input: removingNamesake),
            ParityCase(name: "removing a missing campaign", input: removingMissingCampaign),
            ParityCase(name: "renaming a campaign", input: renamingCampaign),
            ParityCase(name: "renaming a campaign without a new name", input: renamingToNothing),
            ParityCase(name: "renaming a missing campaign", input: renamingMissingCampaign),
            ParityCase(name: "campaign reminders", input: reminders),
        ]
    }
}

// MARK: - Private Method

private extension RepositoryScenariosParity {

    /// 開團日期相同的開團依編號的位元組排序，和寫入的順序無關
    var campaignsSharingOpenDate: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                campaigns: [
                    ParityCampaign(id: "c3"),
                    ParityCampaign(id: "c10"),
                    ParityCampaign(id: "c2"),
                    ParityCampaign(
                        id: "newer",
                        openDateEpochMillis: "2026-04-01T00:00:00.001+08:00"
                    ),
                    ParityCampaign(id: "C4"),
                ]
            ),
            operations: [.fetchCampaigns]
        )
    }

    /// 新增開團，再更新每個欄位，最後把可以沒有的日期清掉
    var savingCampaigns: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(campaigns: [ParityCampaign(id: "c1", name: "Spring")]),
            operations: [
                .saveCampaign(campaign: ParityCampaign(id: "c2", name: "Summer", notes: "new one")),
                .saveCampaign(campaign: closedCampaign),
                .fetchCampaigns,
                .saveCampaign(
                    campaign: ParityCampaign(id: "c2", name: " Summer sale ", status: .ongoing)
                ),
                .saveCampaign(campaign: ParityCampaign(id: "c1", name: "Autumn")),
                .fetchCampaigns,
            ]
        )
    }

    /// 刪除開團、它的提醒與訂單內的名稱，其他開團不受影響
    var removingCampaign: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                campaigns: [
                    ParityCampaign(id: "c1", name: "Spring"),
                    ParityCampaign(id: "c2", name: "Summer"),
                ],
                reminderLinks: [reminder("c1", event: "e1"), reminder("c2", event: "e2")],
                orders: [
                    ParityOrder(id: "A0001", campaignNames: ["Spring", "Summer"]),
                    ParityOrder(id: "A0002", campaignNames: ["Spring"]),
                    ParityOrder(id: "A0003", campaignNames: ["Summer"]),
                    ParityOrder(id: "A0004", campaignNames: ["Spring", "Summer", "Spring"]),
                ]
            ),
            operations: [.removeCampaign(id: "c1", name: "Spring"), .fetchCampaigns, .fetchOrders]
        )
    }

    /// 還有同名的開團時，訂單內的名稱仍然移除
    var removingNamesake: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                campaigns: [
                    ParityCampaign(id: "c1", name: "Spring"),
                    ParityCampaign(id: "c2", name: "Spring"),
                ],
                orders: [ParityOrder(id: "A0001", campaignNames: ["Spring"])]
            ),
            operations: [.removeCampaign(id: "c1", name: "Spring")]
        )
    }

    /// 開團不存在時，仍然移除訂單內的名稱與留下的提醒
    var removingMissingCampaign: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                campaigns: [ParityCampaign(id: "c2", name: "Summer")],
                reminderLinks: [reminder("c1", event: "e1")],
                orders: [ParityOrder(id: "A0001", campaignNames: ["Spring", "Summer"])]
            ),
            operations: [.removeCampaign(id: "c1", name: "Spring")]
        )
    }

    /// 訂單使用去掉前後空白的新名稱，已有新名稱的訂單會出現兩次
    var renamingCampaign: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                campaigns: [
                    ParityCampaign(id: "c1", name: "Spring"),
                    ParityCampaign(id: "c2", name: "Summer"),
                ],
                orders: [
                    ParityOrder(id: "A0001", campaignNames: ["Spring", "Autumn"]),
                    ParityOrder(id: "A0002", campaignNames: ["Summer", "Spring"]),
                    ParityOrder(id: "A0003", campaignNames: ["Spring sale"]),
                ]
            ),
            operations: [
                .renameCampaign(
                    campaign: ParityCampaign(id: "c1", name: " Summer ", notes: "renamed"),
                    previousName: "Spring"
                ),
                .fetchCampaigns,
            ]
        )
    }

    /// 新名稱是空的或沒有改變時，開團照樣儲存，訂單不變
    var renamingToNothing: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                campaigns: [
                    ParityCampaign(id: "c1", name: "Spring"),
                    ParityCampaign(id: "c2", name: "Summer"),
                ],
                orders: [ParityOrder(id: "A0001", campaignNames: ["Spring", "Summer"])]
            ),
            operations: [
                .renameCampaign(
                    campaign: ParityCampaign(id: "c1", name: "  "),
                    previousName: "Spring"
                ),
                .renameCampaign(
                    campaign: ParityCampaign(id: "c2", name: "Summer ", notes: "same name"),
                    previousName: "Summer"
                ),
            ]
        )
    }

    /// 開團不存在時新增，訂單照樣改名
    var renamingMissingCampaign: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                orders: [ParityOrder(id: "A0001", campaignNames: ["Spring"])]
            ),
            operations: [
                .renameCampaign(
                    campaign: ParityCampaign(id: "c1", name: "Summer"),
                    previousName: "Spring"
                ),
            ]
        )
    }

    /// 新增、更新與刪除提醒，以及刪除不存在的提醒；開團不必存在
    var reminders: RepositoryScenario {
        RepositoryScenario(
            dataset: ParityDataset(
                campaigns: [ParityCampaign(id: "c1")],
                reminderLinks: [reminder("c1", event: "e1"), reminder("c3", event: "e3")]
            ),
            operations: [
                .saveReminderLink(link: reminder("c2", event: "e2")),
                .saveReminderLink(
                    link: ParityDataset.ReminderLink(
                        campaignID: "c1",
                        eventIdentifier: "e4",
                        reminderTimestampEpochMillis: "2026-04-13T09:00:00.500+08:00"
                    )
                ),
                .fetchReminderLinks,
                .removeReminderLink(campaignID: "c3"),
                .removeReminderLink(campaignID: "c3"),
                .fetchReminderLinks,
            ]
        )
    }

    /// 每個欄位都有值的開團
    var closedCampaign: ParityCampaign {
        ParityCampaign(
            id: "c1",
            name: "Spring sale",
            openDateEpochMillis: "2026-04-02T00:00:00.000+08:00",
            closeDateEpochMillis: "2026-04-15T23:59:59.999+08:00",
            status: .closed,
            settledDateEpochMillis: "2026-04-24T11:06:40.001+08:00",
            notes: "closed early"
        )
    }

    /// 時間固定的提醒
    ///
    /// - Parameters:
    ///   - campaignID: 開團識別碼
    ///   - event: 行事曆事件的識別碼
    /// - Returns: 提醒
    func reminder(_ campaignID: String, event: String) -> ParityDataset.ReminderLink {
        ParityDataset.ReminderLink(
            campaignID: campaignID,
            eventIdentifier: event,
            reminderTimestampEpochMillis: "2026-04-12T21:20:00.000+08:00"
        )
    }
}
