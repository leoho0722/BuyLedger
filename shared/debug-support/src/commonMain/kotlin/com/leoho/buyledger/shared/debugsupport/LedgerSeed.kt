package com.leoho.buyledger.shared.debugsupport

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import kotlin.time.Instant

/**
 * 一個種子組合要寫入的內容；照片以位元組保存，寫進照片目錄之後才有雜湊
 *
 * @property lookups 主檔
 * @property campaigns 開團
 * @property orders 訂單，還沒有照片
 * @property photosByOrderId 每筆訂單依顯示順序的照片內容；沒有照片的訂單不在裡面
 */
internal class LedgerSeed(
    val lookups: SeedLookups = SeedLookups.empty,
    val campaigns: List<Campaign> = emptyList(),
    val orders: List<LedgerOrder> = emptyList(),
    val photosByOrderId: Map<String, List<ByteArray>> = emptyMap(),
)

/**
 * 組出一個種子組合的內容
 *
 * @param profile 種子的組合
 * @param referenceTime 推導所有日期的基準時間
 * @return 要寫入的內容，同樣的參數每次都相同
 */
internal fun makeLedgerSeed(profile: SeedProfile, referenceTime: Instant): LedgerSeed {
    val values = SeedOrderValues(referenceTime)
    return when (profile) {
        SeedProfile.EMPTY -> LedgerSeed()

        SeedProfile.LOOKUPS_ONLY -> LedgerSeed(SeedLookups.basic())

        SeedProfile.MINIMAL_ORDERS -> LedgerSeed(SeedLookups.basic(), orders = SeedOrders(values).minimalOrders())

        SeedProfile.FULL_ORDERS -> LedgerSeed(SeedLookups.basic(), orders = SeedSampleOrders(values).fullOrders())

        SeedProfile.PAYMENT_METHOD_CORRECTION ->
            LedgerSeed(SeedLookups.basic(), orders = SeedOrders(values).paymentMethodCorrectionOrders())

        SeedProfile.REVENUE_ATTRIBUTION -> SeedCampaigns(values).revenueAttribution()

        SeedProfile.CAMPAIGNS_WITH_ORDERS -> SeedCampaigns(values).campaignsWithOrders()

        SeedProfile.MERGE_CANDIDATES ->
            LedgerSeed(SeedLookups.basic(), orders = SeedOrders(values).mergeCandidateOrders())

        SeedProfile.MERGE_PHOTOS -> SeedOrders(values).mergePhotoOrders()

        SeedProfile.PHOTOS -> SeedOrders(values).photographedOrder()

        SeedProfile.CUSTOMER_RANKING ->
            LedgerSeed(SeedLookups.basic(), orders = SeedAnalytics(values).customerRankingOrders())

        SeedProfile.INSIGHTS_RANGE ->
            LedgerSeed(SeedLookups.basic(), orders = SeedAnalytics(values).insightsRangeOrders())

        SeedProfile.CATEGORY_FILTER -> SeedCategoryFilter(values).seed()

        SeedProfile.CATEGORY_FILTER_LARGE -> SeedLargeCategoryFilter(values).seed()
    }
}
