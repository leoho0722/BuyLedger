package com.leoho.buyledger.shared.presentation.orderlist

import com.leoho.buyledger.shared.capabilities.LedgerCalendarSettings
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSource
import com.leoho.buyledger.shared.capabilities.PreferencesRepository
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.faultCode
import com.leoho.buyledger.shared.presentation.statistics.StatisticsLedger
import com.leoho.buyledger.shared.presentation.statistics.readLedgerMoment
import kotlin.time.Clock

/** 清單用到的主檔種類 */
internal val usedCatalogKinds: List<LookupCatalogKind> =
    listOf(LookupCatalogKind.CATEGORY, LookupCatalogKind.PAYMENT_METHOD)

/** 訂單清單副作用的鍵 */
internal enum class OrderListEffectKey : EffectKey {

    /** 訂閱訂單與開團 */
    OBSERVE_LEDGER,

    /** 訂閱主檔 */
    OBSERVE_LOOKUPS,

    /** 訂閱環境事件 */
    OBSERVE_ENVIRONMENT,

    /** 讀取時間與曆法 */
    DATE_CONTEXT,

    /** 整理列物件與篩選選項 */
    DERIVE,

    /** 重新讀取帳本 */
    RELOAD,

    /** 組出 AI 摘要提示 */
    AI_SUMMARY,

    /** 單筆改狀態 */
    STATUS_WRITE,

    /** 批次改狀態 */
    BATCH_STATUS_WRITE,

    /** 刪除訂單 */
    DELETE_WRITE,
}

/**
 * 訂閱主檔的查詢，清單用到的種類讀取失敗時另外記錄
 *
 * @param lookups 全部主檔的查詢
 * @return 訂閱的副作用
 */
internal fun observeOrderListLookups(lookups: LedgerQuerySource<LookupCatalogReadResult>): Effect<OrderListIntent> =
    Effect.Run<OrderListIntent>(
        key = OrderListEffectKey.OBSERVE_LOOKUPS,
        cancelInFlight = false,
        failureIntent = LookupsLoadFailed,
    ) {
        lookups.results.collect { result ->
            when (val content = result.content) {
                is PersistenceResult.Success -> {
                    for (kind in usedCatalogKinds) {
                        // 只記失敗的種類，失敗的內容可能帶有名稱
                        val failure = content.value.failures[kind] ?: continue
                        reportLoadFailure("$kind，${failure::class.simpleName}")
                    }
                    emit(LookupsReceived(content.value))
                }

                is PersistenceResult.Failure -> {
                    reportLoadFailure(content.failure.faultCode)
                    emit(LookupsLoadFailed)
                }
            }
        }
    }

/**
 * 讀取現在時間與曆法
 *
 * @param clock 現在時間的來源
 * @param calendarSource 曆法設定的來源
 * @param lastValidSettings 上一次採用的曆法設定；還沒讀過時為 `null`
 * @return 讀取的副作用
 */
internal fun readOrderListDateContext(
    clock: Clock,
    calendarSource: LedgerCalendarSource,
    lastValidSettings: LedgerCalendarSettings?,
): Effect<OrderListIntent> = Effect.Run<OrderListIntent>(
    key = OrderListEffectKey.DATE_CONTEXT,
    cancelInFlight = true,
    failureIntent = DateContextUnavailable,
) {
    val moment = readLedgerMoment(clock, calendarSource, lastValidSettings)
    emit(
        if (moment == null) {
            DateContextUnavailable
        } else {
            DateContextRead(OrderListMoment(moment.now, moment.calendarSettings, moment.calendar))
        },
    )
}

/**
 * 在計算用的派送器整理列物件與篩選選項，較新的要求取消較舊的
 *
 * @param ledger 訂單與開團
 * @param catalog 主檔
 * @param moment 時間與曆法
 * @param previous 上一次整理的結果
 * @param nameCollator 名稱的排序規則
 * @return 整理的副作用
 */
internal fun deriveOrderListData(
    ledger: StatisticsLedger,
    catalog: OrderListCatalog,
    moment: OrderListMoment,
    previous: OrderListData?,
    nameCollator: NameCollator,
): Effect<OrderListIntent> = Effect.Run<OrderListIntent>(
    key = OrderListEffectKey.DERIVE,
    cancelInFlight = true,
    failureIntent = DerivationFailed,
) {
    val data = compute {
        makeOrderListData(ledger.orders, ledger.campaigns, catalog, moment, previous, nameCollator)
    }
    emit(DataDerived(data))
}

/**
 * 讀取 AI 摘要的偏好，啟用時組出提示
 *
 * @param preferences AI 摘要偏好的來源
 * @param orders 目前列出的訂單
 * @param selectedCategories 目前篩選的類別
 * @param nameCollator 名稱的排序規則
 * @return 組提示的副作用
 */
internal fun prepareAiSummary(
    preferences: PreferencesRepository,
    orders: List<LedgerOrder>,
    selectedCategories: Set<String>,
    nameCollator: NameCollator,
): Effect<OrderListIntent> = Effect.Run<OrderListIntent>(
    key = OrderListEffectKey.AI_SUMMARY,
    cancelInFlight = true,
    failureIntent = null,
) {
    val current = preferences.current()
    if (current.isAiSummaryEnabled) {
        val prompt = compute { summaryPrompt(orders, selectedCategories, nameCollator) }
        emit(AiSummaryPrepared(prompt, current.aiSummaryProviderId, current.aiSummaryModel))
    } else {
        emit(AiSummaryUnavailable)
    }
}
