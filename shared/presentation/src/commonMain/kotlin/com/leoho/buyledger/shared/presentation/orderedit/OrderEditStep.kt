package com.leoho.buyledger.shared.presentation.orderedit

import com.leoho.buyledger.shared.presentation.Effect

/**
 * 一個意圖處理後的結果；畫面內容由 [model] 另外算出
 *
 * @property model 新的資料
 * @property effects 要啟動的副作用
 * @property outputs 要送給平台的輸出
 */
internal data class OrderEditStep(
    val model: OrderEditModel,
    val effects: List<Effect<OrderEditIntent>> = emptyList(),
    val outputs: List<OrderEditOutput> = emptyList(),
)

/**
 * 不改變任何資料
 *
 * @return 原本的資料
 */
internal fun OrderEditModel.unchanged(): OrderEditStep = OrderEditStep(this)

/**
 * 換成新的資料
 *
 * @return 沒有副作用與輸出的結果
 */
internal fun OrderEditModel.step(): OrderEditStep = OrderEditStep(this)

/**
 * 表單可以編輯時才套用修改
 *
 * @param change 對編輯內容的修改
 * @return 修改後的結果；不能編輯時是原本的資料
 */
internal fun OrderEditModel.editingSession(change: (OrderEditSession) -> OrderEditSession): OrderEditStep {
    val current = session
    if (phase != OrderEditPhase.Editing || current == null) return unchanged()
    return copy(session = change(current)).step()
}

/**
 * 表單可以編輯時才套用對輸入的修改
 *
 * @param change 對使用者輸入的修改
 * @return 修改後的結果；不能編輯時是原本的資料
 */
internal fun OrderEditModel.editingInput(change: (OrderEditInput) -> OrderEditInput): OrderEditStep =
    editingSession { it.copy(input = change(it.input)) }

/**
 * 通知平台刪除不再需要的暫存照片
 *
 * @param paths 暫存檔路徑
 * @return 有路徑時是一則輸出，沒有時是空清單
 */
internal fun discardedPhotos(paths: List<String>): List<OrderEditOutput> =
    if (paths.isEmpty()) emptyList() else listOf(OrderEditOutput.StagedPhotosDiscarded(paths))
