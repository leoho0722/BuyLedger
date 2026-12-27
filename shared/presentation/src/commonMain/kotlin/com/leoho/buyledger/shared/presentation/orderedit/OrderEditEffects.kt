package com.leoho.buyledger.shared.presentation.orderedit

import com.leoho.buyledger.shared.capabilities.CurrencyCatalogProvider
import com.leoho.buyledger.shared.capabilities.LedgerCalendarSource
import com.leoho.buyledger.shared.capabilities.PreferencesRepository
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.IdGenerator
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.LookupEdits
import com.leoho.buyledger.shared.data.OrderEdits
import com.leoho.buyledger.shared.data.OrderSnapshot
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.photo.StagedPhotos
import com.leoho.buyledger.shared.domain.canMergeInto
import com.leoho.buyledger.shared.domain.merged
import com.leoho.buyledger.shared.domain.paymentMethodFlags
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.EffectScope
import com.leoho.buyledger.shared.presentation.faultCode
import kotlin.time.Clock
import kotlin.time.Instant

/** 新訂單編號的開頭，和 iOS 相同 */
private const val ORDER_ID_PREFIX = "BL-DRAFT-"

/** 開啟表單時一定要讀到的主檔：儲存時的付款欄位整理與費用都依賴它們 */
private val essentialCatalogKinds = listOf(
    LookupCatalogKind.ORDER_SOURCE,
    LookupCatalogKind.PAYMENT_METHOD,
    LookupCatalogKind.FEE_ITEM,
)

/** 訂單表單副作用的鍵 */
internal enum class OrderEditEffectKey : EffectKey {

    /** 讀取要編輯的內容 */
    OPEN,

    /** 訂閱主檔的查詢 */
    OBSERVE_LOOKUPS,

    /** 訂閱訂單的查詢 */
    OBSERVE_ORDERS,

    /** 訂閱開團的查詢 */
    OBSERVE_CAMPAIGNS,

    /** 讀取快取的幣別清單 */
    LOAD_CURRENCY_CODES,

    /** 要求查詢重新讀取 */
    RELOAD,

    /** 依現在時間算出訂單日期 */
    CHANGE_DATE,

    /** 產生新商品的編號 */
    ADD_ITEM,

    /** 儲存訂單 */
    SAVE,

    /** 新增主檔選項 */
    ADD_OPTION,

    /** 刪除不會存檔的暫存照片 */
    DISCARD_PHOTOS,
}

/**
 * 訂單表單使用的介面
 *
 * @property orders 訂單清單的查詢
 * @property campaigns 開團清單的查詢
 * @property lookups 全部主檔的查詢
 * @property orderEdits 讀取與寫入訂單
 * @property lookupEdits 讀取與新增主檔
 * @property currencyCatalog 快取的幣別清單
 * @property preferences 新訂單的預設幣別
 * @property calendarSource 判斷開團結單日的曆法
 * @property stagedPhotos 查詢與刪除照片的暫存檔
 * @property clock 現在時間
 * @property idGenerator 訂單與商品的編號
 * @property nameCollator 名稱的排序規則
 */
internal class OrderEditDependencies(
    val orders: LedgerQuerySource<List<LedgerOrder>>,
    val campaigns: LedgerQuerySource<List<Campaign>>,
    val lookups: LedgerQuerySource<LookupCatalogReadResult>,
    val orderEdits: OrderEdits,
    val lookupEdits: LookupEdits,
    val currencyCatalog: CurrencyCatalogProvider,
    val preferences: PreferencesRepository,
    val calendarSource: LedgerCalendarSource,
    val stagedPhotos: StagedPhotos,
    val clock: Clock,
    val idGenerator: IdGenerator,
    val nameCollator: NameCollator,
)

/**
 * 依開啟方式讀取要編輯的內容
 *
 * @param seed 開啟表單的方式
 * @return 讀取的副作用，一定回報一個意圖
 */
internal fun OrderEditDependencies.openForm(seed: OrderEditSeed): Effect<OrderEditIntent> = Effect.Run<OrderEditIntent>(
    key = OrderEditEffectKey.OPEN,
    cancelInFlight = true,
    failureIntent = OpenFailed,
) {
    emit(loadSession(this, seed))
}

/**
 * 讀取現在時間，交給日期規則
 *
 * @param pickedEpochMillis 日期選擇器選到的時間
 * @return 回報兩個時間的副作用
 */
internal fun OrderEditDependencies.resolveDate(pickedEpochMillis: Long): Effect<OrderEditIntent> =
    Effect.Run<OrderEditIntent>(key = OrderEditEffectKey.CHANGE_DATE, cancelInFlight = true, failureIntent = null) {
        emit(DatePicked(pickedEpochMillis, clock.now().toEpochMilliseconds()))
    }

/**
 * 產生新商品的編號
 *
 * @return 回報編號的副作用
 */
internal fun OrderEditDependencies.generateItemId(): Effect<OrderEditIntent> =
    Effect.Run<OrderEditIntent>(key = OrderEditEffectKey.ADD_ITEM, cancelInFlight = false, failureIntent = null) {
        emit(ItemIdGenerated(idGenerator.newId()))
    }

/**
 * 產生新訂單的編號
 *
 * @return 帶開頭的完整編號
 */
internal fun OrderEditDependencies.newOrderId(): String = ORDER_ID_PREFIX + idGenerator.newId()

/**
 * 依開啟方式讀取內容
 *
 * @param scope 記錄讀取失敗與執行計算
 * @param seed 開啟表單的方式
 * @return 讀到的內容，或不能開啟的原因
 */
private suspend fun OrderEditDependencies.loadSession(
    scope: EffectScope<OrderEditIntent>,
    seed: OrderEditSeed,
): OrderEditIntent = when (seed) {
    is OrderEditSeed.New -> openNew(scope, seed)
    is OrderEditSeed.Existing -> openExisting(scope, seed)
    is OrderEditSeed.Merge -> openMerge(scope, seed)
    is OrderEditSeed.Restored -> openRestored(scope, seed.draft)
}

/**
 * 建立新訂單的內容
 *
 * @param scope 記錄讀取失敗
 * @param seed 預先選好的開團
 * @return 空白表單，主檔讀不到時是失敗
 */
private suspend fun OrderEditDependencies.openNew(
    scope: EffectScope<OrderEditIntent>,
    seed: OrderEditSeed.New,
): OrderEditIntent {
    val read = readCatalog(scope) ?: return OpenFailed
    val session = newOrderSession(
        orderId = newOrderId(),
        campaignName = seed.campaignName,
        currencyCode = preferences.current().defaultCurrencyCode,
        now = clock.now(),
        catalog = read.catalog,
        collator = nameCollator,
    )
    return Opened(session, read, unavailablePhotoCount = 0)
}

/**
 * 讀取要編輯的訂單
 *
 * @param scope 記錄讀取失敗
 * @param seed 訂單編號
 * @return 訂單內容，不存在或讀不到時是對應的原因
 */
private suspend fun OrderEditDependencies.openExisting(
    scope: EffectScope<OrderEditIntent>,
    seed: OrderEditSeed.Existing,
): OrderEditIntent {
    val snapshot = when (val read = orderEdits.fetchCurrentOrder(seed.orderId)) {
        is PersistenceResult.Failure -> return scope.openFailed(read.failure)
        is PersistenceResult.Success -> read.value ?: return OpenFoundMissing
    }
    val read = readCatalog(scope) ?: return OpenFailed
    val input = snapshot.order.toEditInput(snapshot.photos)
    val mode = OrderEditMode.Existing(snapshot.order, snapshot.photos.map { it.sha256 })
    return Opened(OrderEditSession(mode, input, input), read, unavailablePhotoCount = 0)
}

/**
 * 重新讀取合併的來源並算出草稿
 *
 * 兩筆不能再合併 (狀態、幣別或客戶改過)，或要保留的照片不在來源裡時，代表來源在選擇之後改過
 *
 * @param scope 記錄讀取失敗與執行計算
 * @param seed 來源編號與要保留的照片
 * @return 合併後的內容，或不能開啟的原因
 */
private suspend fun OrderEditDependencies.openMerge(
    scope: EffectScope<OrderEditIntent>,
    seed: OrderEditSeed.Merge,
): OrderEditIntent {
    val snapshots = mutableListOf<OrderSnapshot>()
    for (orderId in listOf(seed.primaryId, seed.secondaryId)) {
        when (val read = orderEdits.fetchCurrentOrder(orderId)) {
            is PersistenceResult.Failure -> return scope.openFailed(read.failure)
            is PersistenceResult.Success -> snapshots.add(read.value ?: return OpenFoundMissing)
        }
    }
    val (primary, secondary) = snapshots
    if (!secondary.order.canMergeInto(primary.order)) return OpenFoundSourcesChanged
    val available = snapshots.flatMap { it.photos }
    val kept = seed.keptPhotoHashes.map { hash ->
        available.firstOrNull { it.sha256 == hash } ?: return OpenFoundSourcesChanged
    }

    val read = readCatalog(scope) ?: return OpenFailed
    val now = Instant.fromEpochMilliseconds(clock.now().toEpochMilliseconds())
    val merged = scope.compute {
        primary.order.merged(secondary.order, now) { read.catalog.paymentMethodFlags(it).isCardless }
    }
    val input = merged.toEditInput(kept)
    val mode = OrderEditMode.Merge(newOrderId(), listOf(primary.order, secondary.order))
    return Opened(OrderEditSession(mode, input, input), read, unavailablePhotoCount = 0)
}

/**
 * 還原草稿：已經存好的直接結束，正在儲存的先確認有沒有寫入，沒有寫入時只移除已經不在的暫存照片
 *
 * @param scope 記錄讀取失敗
 * @param draft 保存的草稿
 * @return 還原的內容與少掉的照片張數，或不需要再開啟表單的原因
 */
private suspend fun OrderEditDependencies.openRestored(
    scope: EffectScope<OrderEditIntent>,
    draft: OrderDraft,
): OrderEditIntent {
    val session = draft.session
    when (draft.progress) {
        OrderDraftProgress.EDITING -> Unit
        OrderDraftProgress.SAVING -> findInterruptedSave(scope, session)?.let { return it }
        OrderDraftProgress.SAVED -> return OpenFoundAlreadySaved
    }
    val read = readCatalog(scope) ?: return OpenFailed
    val missing = session.input.photos
        .filterIsInstance<OrderEditPhoto.Staged>()
        .filterNot { stagedPhotos.exists(it.path) }
        .toSet()
    val input = session.input.copy(photos = session.input.photos.filterNot { it in missing })
    return Opened(session.copy(input = input), read, unavailablePhotoCount = missing.size)
}

/**
 * 確認草稿產生時正在進行的儲存有沒有寫入
 *
 * 新增與合併的編號在開啟表單時就決定，同一個編號已經存在就是那次寫入的結果。讀取排在先前送出的寫入之後，
 * 寫入還沒結束時會等它
 *
 * @param scope 記錄讀取失敗
 * @param session 草稿的內容
 * @return 已經寫入、合併來源對不上或讀取失敗的意圖；沒有寫入時為 `null`
 */
private suspend fun OrderEditDependencies.findInterruptedSave(
    scope: EffectScope<OrderEditIntent>,
    session: OrderEditSession,
): OrderEditIntent? {
    val (orderId, sourceIds) = when (val mode = session.mode) {
        is OrderEditMode.New -> mode.orderId to emptyList<String>()
        is OrderEditMode.Merge -> mode.orderId to mode.sources.map { it.id }
        is OrderEditMode.Existing -> return findInterruptedUpdate(scope, session, mode)
    }
    when (val read = orderEdits.fetchCurrentOrder(orderId)) {
        is PersistenceResult.Failure -> return scope.openFailed(read.failure)
        is PersistenceResult.Success -> if (read.value == null) return null
    }
    for (sourceId in sourceIds) {
        when (val read = orderEdits.fetchCurrentOrder(sourceId)) {
            is PersistenceResult.Failure -> return scope.openFailed(read.failure)
            // 合併後的訂單已經存在，再寫一次會多出一筆，所以只能關閉
            is PersistenceResult.Success ->
                if (read.value?.order?.status != OrderStatus.MERGED) return OpenFoundSourcesChanged
        }
    }
    return OpenFoundAlreadySaved
}

/**
 * 確認草稿產生時正在進行的更新有沒有寫入
 *
 * 目前的訂單和當時要保存的內容相同就是已經寫入。寫入會移走新照片的暫存檔，沒有先確認時，
 * 還原的表單會說照片已經不在，再次儲存也會和自己寫入的內容衝突
 *
 * @param scope 記錄讀取失敗
 * @param session 草稿的內容
 * @param mode 開啟表單時讀到的訂單與照片
 * @return 已經寫入或讀取失敗的意圖；沒有寫入，或之後又有其他修改時為 `null`
 */
private suspend fun OrderEditDependencies.findInterruptedUpdate(
    scope: EffectScope<OrderEditIntent>,
    session: OrderEditSession,
    mode: OrderEditMode.Existing,
): OrderEditIntent? {
    val current = when (val read = orderEdits.fetchCurrentOrder(mode.base.id)) {
        is PersistenceResult.Failure -> return scope.openFailed(read.failure)
        is PersistenceResult.Success -> read.value ?: return null
    }
    val read = readCatalog(scope) ?: return OpenFailed
    if (!session.hasSameValues(current.order, read.catalog)) return null
    val hasChangedValues = !session.hasSameValues(mode.base, read.catalog)
    return if (hasSavedPhotos(session, mode, current, hasChangedValues)) OpenFoundAlreadySaved else null
}

/**
 * 判斷草稿的照片是不是已經寫入訂單
 *
 * 新照片的雜湊在寫入時才算出，所以改用張數、沿用的照片與暫存檔是否移走來判斷。照片和開啟表單時相同，可能是沒有寫入，
 * 也可能是換成了同一張；欄位和照片在同一個交易寫入，所以改過的欄位已經寫入時就是後者
 *
 * @param session 草稿的內容
 * @param mode 開啟表單時讀到的照片
 * @param current 目前的訂單與照片，欄位和草稿相同
 * @param hasChangedValues 草稿的欄位是否和開啟表單時不同
 * @return 沒有改過照片，或目前的照片符合草稿時為 `true`
 */
private suspend fun OrderEditDependencies.hasSavedPhotos(
    session: OrderEditSession,
    mode: OrderEditMode.Existing,
    current: OrderSnapshot,
    hasChangedValues: Boolean,
): Boolean {
    val photos = session.input.photos
    if (session.input.photoKeys() == session.initial.photoKeys()) return true
    val hashes = current.photos.map { it.sha256 }
    if (hashes.size != photos.size || (hashes == mode.basePhotoHashes && !hasChangedValues)) return false
    return photos.zip(hashes).all { (photo, hash) ->
        when (photo) {
            is OrderEditPhoto.Saved -> photo.sha256 == hash
            is OrderEditPhoto.Staged -> !stagedPhotos.exists(photo.path)
        }
    }
}

/**
 * 讀取目前的主檔
 *
 * @param scope 記錄讀取失敗
 * @return 讀取結果；一定要有的種類讀不到時是 `null`
 */
private suspend fun OrderEditDependencies.readCatalog(
    scope: EffectScope<OrderEditIntent>,
): LookupCatalogReadResult? {
    val result = lookupEdits.fetchCurrentCatalog()
    val failure = essentialCatalogKinds.firstNotNullOfOrNull { result.failures[it] }
    if (failure != null) {
        scope.reportLoadFailure(failure.faultCode)
        return null
    }
    return result
}

/**
 * 記錄讀取失敗
 *
 * @param failure 失敗的原因
 * @return 讀取失敗的意圖
 */
private fun EffectScope<OrderEditIntent>.openFailed(failure: PersistenceFailure): OrderEditIntent {
    reportLoadFailure(failure.faultCode)
    return OpenFailed
}
