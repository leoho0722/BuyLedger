//
//  BLUITestSeedOrders.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/19.
//

import Foundation

#if DEBUG

/// 建立少量、完整、付款更正、合併與照片情境的訂單
struct BLUITestSeedOrders {

    // MARK: - Properties

    /// 組裝種子訂單共用的欄位與日期
    private let orderValues = BLUITestSeedOrderValues()
}

// MARK: - Internal Method

extension BLUITestSeedOrders {

    /// 產生 `minimalOrders` 的訂單：當天／前一天／7 天前各 1 筆，狀態各異 (共 3 筆)
    ///
    /// - Parameter referenceDate: 推導日期的基準時間點
    /// - Returns: 少量訂單種子
    func makeMinimalOrders(referenceDate: Date) -> [LedgerOrder] {
        [
            orderValues.makeOrder(
                id: "UITEST-MIN-001",
                customer: orderValues.makeCustomer("林書宇", "SY", tier: .vip),
                status: .confirmed,
                date: orderValues.date(daysBefore: 0, from: referenceDate),
                items: [
                    orderValues.makeItem(
                        seed: 101,
                        name: "香水 Chamo 50ml",
                        quantity: 1,
                        unitPrice: 2_800
                    ),
                ],
                itemCost: 2_800,
                chargedAmount: 4_200
            ),
            orderValues.makeOrder(
                id: "UITEST-MIN-002",
                customer: orderValues.makeCustomer("Mika 周", "MZ"),
                status: .shipping,
                date: orderValues.date(daysBefore: 1, from: referenceDate),
                items: [
                    orderValues.makeItem(
                        seed: 102,
                        name: "春季針織外套 (M)",
                        quantity: 1,
                        unitPrice: 3_600
                    ),
                ],
                itemCost: 3_600,
                categories: ["服飾"],
                paymentMethod: "LINE Pay",
                chargedAmount: 5_400
            ),
            orderValues.makeOrder(
                id: "UITEST-MIN-003",
                customer: orderValues.makeCustomer("Ariel 陳", "AC"),
                status: .delivered,
                date: orderValues.date(daysBefore: 7, from: referenceDate),
                items: [
                    orderValues.makeItem(
                        seed: 103,
                        name: "氣墊粉餅 #21",
                        quantity: 2,
                        unitPrice: 1_500
                    ),
                ],
                itemCost: 3_000,
                orderSource: "Instagram",
                chargedAmount: 4_800
            ),
        ]
    }

    /// 以範例訂單產生 `fullOrders` 的 8 筆相對日期訂單
    ///
    /// - Parameter referenceDate: 推導日期的基準時間點
    /// - Returns: 涵蓋各狀態的完整訂單種子
    func makeFullOrders(referenceDate: Date) -> [LedgerOrder] {
        let dayOffsets = [4, 6, 8, 9, 10, 12, 15, 18]

        return zip(LedgerOrder.sampleOrders, dayOffsets).map { order, offset in
            orderValues.rebuild(
                order,
                date: orderValues.date(daysBefore: offset, from: referenceDate),
                campaignNames: []
            )
        }
    }

    /// 產生 `paymentMethodCorrection` 的訂單：一筆使用無卡付款方式、帶無卡折抵與補款的訂單
    ///
    /// - Parameter referenceDate: 推導日期的基準時間點
    /// - Returns: 供回溯重算驗收的單筆訂單
    func makePaymentMethodCorrectionOrders(referenceDate: Date) -> [LedgerOrder] {
        [
            orderValues.makeOrder(
                id: "UITEST-PMC-001",
                customer: orderValues.makeCustomer("回溯驗收", "PM", tier: .regular),
                status: .delivered,
                date: orderValues.date(daysBefore: 1, from: referenceDate),
                items: [
                    orderValues.makeItem(
                        seed: 601,
                        name: "貨到付款驗收商品",
                        quantity: 1,
                        unitPrice: 1_000
                    ),
                ],
                itemCost: 1_000,
                paymentMethod: "無卡",
                chargedAmount: 2_000,
                cardlessDeductionAmount: 100,
                cardlessSupplementAmount: 30,
                domesticShipping: 60,
                internationalShipping: 280,
                foreignDomesticShipping: 120
            ),
        ]
    }

    /// 產生 `mergeCandidates` 的 3 筆可合併訂單
    ///
    /// - Parameter referenceDate: 推導日期的基準時間點
    /// - Returns: 可合併候選的訂單種子
    func makeMergeCandidateOrders(referenceDate: Date) -> [LedgerOrder] {
        let customer = orderValues.makeCustomer("林書宇", "SY", tier: .vip)
        let currency = CurrencyCode(rawValue: "KRW")

        return [
            orderValues.makeOrder(
                id: "UITEST-MRG-001",
                customer: customer,
                status: .confirmed,
                currency: currency,
                date: orderValues.date(daysBefore: 0, from: referenceDate),
                items: [
                    orderValues.makeItem(
                        seed: 201,
                        name: "絲絨唇釉 #07",
                        quantity: 1,
                        unitPrice: 22_000
                    ),
                ],
                itemCost: 502,
                chargedAmount: 1_200
            ),
            orderValues.makeOrder(
                id: "UITEST-MRG-002",
                customer: customer,
                status: .purchased,
                currency: currency,
                date: orderValues.date(daysBefore: 2, from: referenceDate),
                items: [
                    orderValues.makeItem(
                        seed: 202,
                        name: "標準 Logo Tee 黑",
                        quantity: 2,
                        unitPrice: 89_000
                    ),
                ],
                itemCost: 4_058,
                categories: ["服飾"],
                chargedAmount: 5_680
            ),
            orderValues.makeOrder(
                id: "UITEST-MRG-003",
                customer: customer,
                status: .shipping,
                currency: currency,
                date: orderValues.date(daysBefore: 4, from: referenceDate),
                items: [
                    orderValues.makeItem(
                        seed: 203,
                        name: "寬版牛仔褲 (S)",
                        quantity: 1,
                        unitPrice: 79_000
                    ),
                ],
                itemCost: 1_801,
                categories: ["服飾"],
                chargedAmount: 3_100
            ),
        ]
    }

    /// 產生 `mergePhotos` 的 2 筆可合併訂單，各帶 3 張內容不同的照片，合計超過張數上限
    ///
    /// - Parameter referenceDate: 推導日期的基準時間點
    /// - Returns: 帶照片的可合併訂單種子
    func makeMergePhotoOrders(referenceDate: Date) -> [LedgerOrder] {
        let photoCount = 3
        return makeMergeCandidateOrders(referenceDate: referenceDate)
            .prefix(2)
            .enumerated()
            .map { position, order in
                order.rebuilt(
                    photos: (0..<photoCount).map {
                        makePhoto(index: position * photoCount + $0)
                    }
                )
            }
    }

    /// 產生 `photos` 的訂單：帶 5 張照片 (達張數上限) 的單筆訂單
    ///
    /// - Parameter referenceDate: 推導日期的基準時間點
    /// - Returns: 帶照片的訂單種子
    func makePhotoOrders(referenceDate: Date) -> [LedgerOrder] {
        // 和共用模組的照片上限相同，照片剛好加滿
        let photoCount = 5
        return [
            orderValues.makeOrder(
                id: "UITEST-PHT-001",
                customer: orderValues.makeCustomer("Joyce 黃", "JH", tier: .vip),
                status: .arrived,
                date: orderValues.date(daysBefore: 1, from: referenceDate),
                items: [
                    orderValues.makeItem(
                        seed: 301,
                        name: "手拿包 米色",
                        quantity: 1,
                        unitPrice: 13_700
                    ),
                ],
                itemCost: 13_700,
                categories: ["精品"],
                chargedAmount: 18_500,
                photos: (0..<photoCount).map(makePhoto(index:))
            ),
        ]
    }
}

// MARK: - Private Method

private extension BLUITestSeedOrders {

    /// 產生一張照片，每個序號的內容都不同
    ///
    /// - Parameter index: 照片的序號
    /// - Returns: 1×1 灰階 JPEG，註解區段帶有序號；內建的資料解碼失敗時為空資料
    func makePhoto(index: Int) -> Data {
        let minimalJPEGBase64 = """
                /9j/2wBDAFA3PEY8MlBGQUZaVVBfeMiCeG5uePWvuZHI////////////////////\
                ////////////////////////////////wAALCAABAAEBAREA/8QAFAABAAAAAAAA\
                AAAAAAAAAAAAA//EABQQAQAAAAAAAAAAAAAAAAAAAAD/2gAIAQEAAD8Ad//Z
                """
        guard let base = Data(base64Encoded: minimalJPEGBase64), base.count > 2 else {
            print("[BuyLedger][UITest] 內建 JPEG base64 解碼失敗，第 \(index) 張照片改寫入空資料")

            return Data()
        }

        var data = Data(base.prefix(2))
        data.append(contentsOf: [0xFF, 0xFE, 0x00, 0x03, UInt8(index & 0xFF)])
        data.append(Data(base.dropFirst(2)))

        return data
    }
}

#endif
