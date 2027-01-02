package com.leoho.buyledger.shared.presentation.orderedit

import com.leoho.buyledger.shared.data.OrderCreationOutcome
import com.leoho.buyledger.shared.data.OrderMergeOutcome
import com.leoho.buyledger.shared.data.OrderSaveOutcome
import com.leoho.buyledger.shared.data.OrderSnapshot
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.presentation.CommitResult
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.LateFailureNotice
import com.leoho.buyledger.shared.presentation.faultCode

/**
 * 寫入訂單
 *
 * @param request 要執行的寫入
 * @return 寫入的副作用
 */
internal fun OrderEditDependencies.saveForm(request: OrderSaveRequest): Effect<OrderEditIntent> =
    Effect.Commit<OrderEditIntent>(key = OrderEditEffectKey.SAVE, failureIntent = SaveFailed()) {
        when (request) {
            is OrderSaveRequest.Create -> created(orderEdits.createOrder(request.input))

            is OrderSaveRequest.Update -> saved(orderEdits.saveOrder(request.input, request.base))

            is OrderSaveRequest.UpdateWithPhotos -> saved(
                orderEdits.saveOrderPersistingPhotos(request.input, request.base, request.basePhotoHashes),
            )

            is OrderSaveRequest.Merge -> mergedResult(orderEdits.mergeOrders(request.input, request.sources))
        }
    }

/**
 * 新增主檔選項；帶訂單來源時新增付款方式並讓這個來源接受它
 *
 * @param kind 主檔種類
 * @param addition 名稱與分類
 * @param orderSourceName 目前的訂單來源，不需要時為 `null`
 * @return 寫入的副作用
 */
internal fun OrderEditDependencies.addLookupOption(
    kind: OrderEditOptionKind,
    addition: LookupItemAddition,
    orderSourceName: String?,
): Effect<OrderEditIntent> = Effect.Commit<OrderEditIntent>(
    key = OrderEditEffectKey.ADD_OPTION,
    failureIntent = AddOptionFailed,
) {
    val result = if (orderSourceName == null) {
        lookupEdits.addItem(kind.lookupKind, addition)
    } else {
        lookupEdits.addAcceptedPaymentMethod(orderSourceName, addition)
    }
    when (result) {
        is PersistenceResult.Success ->
            CommitResult.Completed(OptionAdded(kind, addition.name, orderSourceName, result.value))

        is PersistenceResult.Failure -> CommitResult.Failed(AddOptionFailed, result.failure.faultCode)
    }
}

/**
 * 刪除不會存檔的暫存照片；表單關閉後仍會做完，沒有刪掉時由定期清理處理，不告知使用者
 *
 * @param paths 暫存檔路徑
 * @return 有路徑時是一個副作用，沒有時是空清單
 */
internal fun OrderEditDependencies.discardPhotos(paths: List<String>): List<Effect<OrderEditIntent>> {
    if (paths.isEmpty()) return emptyList()
    val discard = Effect.Commit<OrderEditIntent>(
        key = OrderEditEffectKey.DISCARD_PHOTOS,
        failureIntent = StagedPhotosDiscarded,
        lateFailure = LateFailureNotice.LOG_ONLY,
    ) {
        stagedPhotos.discard(paths)
        CommitResult.Completed(StagedPhotosDiscarded)
    }
    return listOf(discard)
}

/**
 * 把新增的結果轉成寫入結果
 *
 * @param result 新增訂單的結果
 * @return 成功、編號已被使用或失敗
 */
private fun OrderEditDependencies.created(
    result: PersistenceResult<OrderCreationOutcome>,
): CommitResult<OrderEditIntent> = when (result) {
    is PersistenceResult.Success -> when (result.value) {
        is OrderCreationOutcome.Created -> CommitResult.Completed(SaveSucceeded)
        is OrderCreationOutcome.IdentifierCollision -> identifierCollision()
    }

    is PersistenceResult.Failure -> writeFailed(result.failure)
}

/**
 * 把更新的結果轉成寫入結果
 *
 * @param result 更新訂單的結果
 * @return 成功、衝突、訂單已刪除或失敗
 */
private fun saved(result: PersistenceResult<OrderSaveOutcome>): CommitResult<OrderEditIntent> = when (result) {
    is PersistenceResult.Success -> when (val outcome = result.value) {
        is OrderSaveOutcome.Saved -> CommitResult.Completed(SaveSucceeded)

        is OrderSaveOutcome.Conflict -> {
            val current = outcome.current
            if (current == null) {
                CommitResult.Failed(SaveFoundDeleted, "OrderDeleted")
            } else {
                val snapshot = OrderSnapshot(current, outcome.currentPhotos)
                CommitResult.Failed(SaveConflicted(snapshot), "OrderConflict")
            }
        }
    }

    is PersistenceResult.Failure -> writeFailed(result.failure)
}

/**
 * 把合併的結果轉成寫入結果
 *
 * @param result 合併訂單的結果
 * @return 成功、來源已變更、編號已被使用或失敗
 */
private fun OrderEditDependencies.mergedResult(
    result: PersistenceResult<OrderMergeOutcome>,
): CommitResult<OrderEditIntent> = when (result) {
    is PersistenceResult.Success -> when (result.value) {
        is OrderMergeOutcome.Created -> CommitResult.Completed(SaveSucceeded)

        is OrderMergeOutcome.IdentifierCollision -> identifierCollision()

        is OrderMergeOutcome.SourcesChanged ->
            CommitResult.Failed(SaveFoundSourcesChanged, "MergeSourcesChanged")
    }

    is PersistenceResult.Failure -> writeFailed(result.failure)
}

/**
 * 訂單沒有寫入；照片檔案遺失或毀損時重試不會成功，要讓使用者知道先移除那張照片
 *
 * @param failure 失敗的原因
 * @return 帶失敗原因的寫入結果
 */
private fun writeFailed(failure: PersistenceFailure): CommitResult<OrderEditIntent> = CommitResult.Failed(
    SaveFailed(isPhotoUnavailable = failure is PersistenceFailure.PhotoCorruption),
    failure.faultCode,
)

/**
 * 編號已被使用：換一個新編號，讓使用者再儲存一次
 *
 * @return 帶新編號的失敗
 */
private fun OrderEditDependencies.identifierCollision(): CommitResult<OrderEditIntent> =
    CommitResult.Failed(SaveFailed(newOrderId()), "OrderIdentifierCollision")
