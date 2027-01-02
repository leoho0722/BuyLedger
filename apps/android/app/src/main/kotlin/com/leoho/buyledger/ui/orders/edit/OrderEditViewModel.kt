package com.leoho.buyledger.ui.orders.edit

import android.net.Uri
import android.os.Bundle
import androidx.lifecycle.SavedStateHandle
import androidx.lifecycle.viewModelScope
import com.leoho.buyledger.platform.StagedPhotoWriter
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.orderedit.OrderDraftDecoding
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditIntent
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditOutput
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPhase
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditState
import com.leoho.buyledger.shared.presentation.orderedit.decodeOrderDraft
import com.leoho.buyledger.ui.navigation.OrderFormOpening
import com.leoho.buyledger.ui.navigation.StoreViewModel
import com.leoho.buyledger.ui.navigation.toSeed
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

/** 保存草稿與還沒匯入的照片的名稱 */
private const val FORM_KEY = "orderForm"

/** 草稿文字在保存內容裡的名稱 */
private const val DRAFT_KEY = "draft"

/** 還沒匯入的照片在保存內容裡的名稱 */
private const val PENDING_PHOTOS_KEY = "pendingPhotos"

/** 保存「草稿沒有還原」的說明是否還要顯示的名稱 */
private const val IS_DRAFT_LOST_KEY = "isDraftLost"

/**
 * 訂單表單的 Store，以及和它壽命相同的草稿保存與照片匯入
 *
 * 系統保存狀態時才寫入草稿；行程終止之後由草稿開啟表單
 *
 * @param opening 開啟表單的方式，沒有草稿或草稿讀不懂時使用
 * @param makeStore 建立訂單表單的 Store
 * @param handleOutput 處理輸出的函式，只能使用 Coordinator
 * @property savedStateHandle 系統保存的狀態
 * @property photoWriter 把挑選的照片寫成暫存檔
 */
class OrderEditViewModel(
    opening: OrderFormOpening,
    makeStore: (OrderEditSeed) -> Store<OrderEditState, OrderEditIntent, OrderEditOutput>,
    handleOutput: (OrderEditOutput) -> Unit,
    private val savedStateHandle: SavedStateHandle,
    private val photoWriter: StagedPhotoWriter,
) : StoreViewModel<OrderEditState, OrderEditIntent, OrderEditOutput>(
    store = makeStore(savedStateHandle.restoredSeed(opening)),
    handleOutput = handleOutput,
) {

    /** 挑選之後還沒交給 Store 的照片，一次挑選是一批 */
    private val pendingPhotos = MutableStateFlow(savedStateHandle.restoredPhotos())

    /** 是否要說明先前的修改沒有還原；使用者看過之後不再出現 */
    val isDraftLost: StateFlow<Boolean> = savedStateHandle.getStateFlow(IS_DRAFT_LOST_KEY, false)

    init {
        savedStateHandle.setSavedStateProvider(FORM_KEY) { savedForm() }
        viewModelScope.launch { importPendingPhotos() }
    }

    /**
     * 匯入挑選的照片；表單還沒讀好時先記下，讀好之後才開始
     *
     * @param uris 使用者挑選的照片；取消挑選時是空的，沒有作用
     */
    fun importPhotos(uris: List<Uri>) {
        if (uris.isNotEmpty()) pendingPhotos.update { it + listOf(uris) }
    }

    /** 使用者看過先前的修改沒有還原的說明 */
    fun acknowledgeLostDraft() {
        savedStateHandle[IS_DRAFT_LOST_KEY] = false
    }

    /**
     * 依序匯入每一批照片，直到畫面關閉
     *
     * 畫面關閉時 [StagedPhotoWriter.stage] 會刪除進行中的那一批
     */
    private suspend fun importPendingPhotos() {
        while (true) {
            val batch = pendingPhotos.first { it.isNotEmpty() }.first()
            // 表單讀好之前送到的照片會被 Store 刪除
            store.state.first { it.content.phase == OrderEditPhase.Editing }
            store.send(OrderEditIntent.PhotoImportStarted)
            val staged = photoWriter.stage(batch)
            store.send(OrderEditIntent.PhotosImported(staged.photos, staged.failedCount))
            pendingPhotos.update { it.drop(1) }
        }
    }

    /**
     * 組成要保存的內容
     *
     * @return 目前的草稿與還沒匯入的照片
     */
    private fun savedForm(): Bundle = Bundle().apply {
        putString(
            DRAFT_KEY,
            store.state.value.draft
                ?.encoded(),
        )
        putStringArrayList(PENDING_PHOTOS_KEY, pendingPhotos.value.flatten().mapTo(ArrayList()) { it.toString() })
    }
}

/**
 * 決定由草稿或一般的方式開啟表單；草稿讀不懂時記下來，由畫面說明
 *
 * @receiver 系統保存的狀態
 * @param opening 沒有草稿時開啟表單的方式
 * @return 建立 Store 的內容
 */
private fun SavedStateHandle.restoredSeed(opening: OrderFormOpening): OrderEditSeed {
    val text = get<Bundle>(FORM_KEY)?.getString(DRAFT_KEY) ?: return opening.toSeed()
    return when (val decoding = decodeOrderDraft(text)) {
        is OrderDraftDecoding.Decoded -> OrderEditSeed.Restored(decoding.draft)

        OrderDraftDecoding.UnsupportedVersion, OrderDraftDecoding.Unreadable -> {
            this[IS_DRAFT_LOST_KEY] = true
            opening.toSeed()
        }
    }
}

/**
 * 讀回行程終止之前還沒匯入的照片
 *
 * @receiver 系統保存的狀態
 * @return 合併成一批的照片；沒有時是空的
 */
private fun SavedStateHandle.restoredPhotos(): List<List<Uri>> = get<Bundle>(FORM_KEY)
    ?.getStringArrayList(PENDING_PHOTOS_KEY)
    .orEmpty()
    .map { Uri.parse(it) }
    .let { if (it.isEmpty()) emptyList() else listOf(it) }
