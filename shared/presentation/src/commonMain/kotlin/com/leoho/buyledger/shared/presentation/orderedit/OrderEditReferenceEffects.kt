package com.leoho.buyledger.shared.presentation.orderedit

import com.leoho.buyledger.shared.capabilities.LedgerCalendarSettings
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.domain.evaluatingAutoClose
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.currency.loadCurrencyCodes
import com.leoho.buyledger.shared.presentation.faultCode
import com.leoho.buyledger.shared.presentation.statistics.LedgerMoment
import com.leoho.buyledger.shared.presentation.statistics.readLedgerMoment

/**
 * 訂閱主檔、訂單與開團，並讀取快取的幣別清單
 *
 * @return 參考資料的副作用
 */
internal fun OrderEditDependencies.observeReferences(): List<Effect<OrderEditIntent>> = listOf(
    observeLookups(),
    observeOrders(),
    observeCampaigns(),
    loadCurrencyCodes<OrderEditIntent>(
        key = OrderEditEffectKey.LOAD_CURRENCY_CODES,
        provider = currencyCatalog,
        onLoaded = { CurrencyCodesReceived(it) },
    ),
)

/**
 * 要求三個查詢重新讀取
 *
 * @return 重新讀取的副作用
 */
internal fun OrderEditDependencies.reloadReferences(): Effect<OrderEditIntent> = Effect.Run<OrderEditIntent>(
    key = OrderEditEffectKey.RELOAD,
    cancelInFlight = false,
    failureIntent = null,
) {
    orders.reload()
    campaigns.reload()
    lookups.reload()
}

/**
 * 訂閱主檔；讀取失敗的種類保留原本的內容
 *
 * @return 訂閱的副作用
 */
private fun OrderEditDependencies.observeLookups(): Effect<OrderEditIntent> = Effect.Run<OrderEditIntent>(
    key = OrderEditEffectKey.OBSERVE_LOOKUPS,
    cancelInFlight = false,
    failureIntent = null,
) {
    lookups.results.collect { result ->
        when (val content = result.content) {
            is PersistenceResult.Success -> {
                // 只記失敗的種類，失敗的內容可能帶有名稱
                content.value.failures.forEach { (kind, failure) ->
                    reportLoadFailure("$kind，${failure::class.simpleName}")
                }
                emit(CatalogReceived(content.value))
            }

            is PersistenceResult.Failure -> reportLoadFailure(content.failure.faultCode)
        }
    }
}

/**
 * 訂閱訂單，算出用過的名稱
 *
 * @return 訂閱的副作用
 */
private fun OrderEditDependencies.observeOrders(): Effect<OrderEditIntent> = Effect.Run<OrderEditIntent>(
    key = OrderEditEffectKey.OBSERVE_ORDERS,
    cancelInFlight = false,
    failureIntent = OrdersLoadFailed,
) {
    orders.results.collect { result ->
        when (val content = result.content) {
            is PersistenceResult.Success -> emit(UsedNamesReceived(compute { content.value.usedNames() }))

            is PersistenceResult.Failure -> {
                reportLoadFailure(content.failure.faultCode)
                emit(OrdersLoadFailed)
            }
        }
    }
}

/**
 * 訂閱開團，以讀到內容當下的時間判斷是否已停止收單
 *
 * @return 訂閱的副作用
 */
private fun OrderEditDependencies.observeCampaigns(): Effect<OrderEditIntent> = Effect.Run<OrderEditIntent>(
    key = OrderEditEffectKey.OBSERVE_CAMPAIGNS,
    cancelInFlight = false,
    failureIntent = CampaignsLoadFailed,
) {
    var lastSettings: LedgerCalendarSettings? = null
    campaigns.results.collect { result ->
        when (val content = result.content) {
            is PersistenceResult.Success -> {
                val moment = readLedgerMoment(clock, calendarSource, lastSettings)
                if (moment != null) lastSettings = moment.calendarSettings
                emit(CampaignsReceived(compute { content.value.ongoingNames(moment) }))
            }

            is PersistenceResult.Failure -> {
                reportLoadFailure(content.failure.faultCode)
                emit(CampaignsLoadFailed)
            }
        }
    }
}

/**
 * 列出現有訂單用過、不重複的名稱
 *
 * @return 各種類的名稱，保留訂單的順序
 */
private fun List<LedgerOrder>.usedNames(): OrderUsedNames {
    fun distinct(names: List<String>): List<String> =
        names.map { it.trimmedWhitespace() }.filter { it.isNotEmpty() }.distinctBy(::nameKey)

    return OrderUsedNames(
        orderSources = distinct(map { it.orderSource }),
        categories = distinct(flatMap { it.categories }),
        reconciliationStatuses = distinct(map { it.reconciliationStatus }),
    )
}

/**
 * 列出仍在收單的開團名稱
 *
 * @param moment 判斷結單日的時間與曆法；沒有有效的曆法時只看保存的狀態
 * @return 仍在收單的開團名稱
 */
private fun List<Campaign>.ongoingNames(moment: LedgerMoment?): List<String> =
    map { campaign -> moment?.let { campaign.evaluatingAutoClose(it.now, it.calendar) } ?: campaign }
        .filter { it.status == CampaignStatus.ONGOING }
        .map { it.name }
