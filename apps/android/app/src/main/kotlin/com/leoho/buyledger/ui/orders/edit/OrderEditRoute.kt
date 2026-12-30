package com.leoho.buyledger.ui.orders.edit

import android.content.ActivityNotFoundException
import android.net.Uri
import android.util.Log
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts.PickMultipleVisualMedia
import androidx.activity.result.contract.ActivityResultContracts.PickVisualMedia
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.createSavedStateHandle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.leoho.buyledger.platform.OrderPhotoLoader
import com.leoho.buyledger.platform.OrderPhotoReference
import com.leoho.buyledger.platform.StagedPhotoWriter
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditIntent
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditOutput
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPhase
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPhoto
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditState
import com.leoho.buyledger.ui.designsystem.BLPhotoViewer
import com.leoho.buyledger.ui.navigation.OnDismissRequest
import com.leoho.buyledger.ui.navigation.OrderFormOpening
import com.leoho.buyledger.ui.navigation.OrdersCoordinator
import com.leoho.buyledger.ui.navigation.collectStateAndOutputs
import java.time.ZoneId

/** 系統 log 的標籤 */
private const val TAG = "OrderEditRoute"

/**
 * 新增、編輯與確認合併共用的訂單表單：持有 Store 與草稿，並把輸出交給 Coordinator
 *
 * @param entryId 這一層在返回堆疊的識別碼，關閉時只移除這一層
 * @param opening 開啟表單的方式
 * @param makeStore 建立訂單表單的 Store，每次進入畫面時呼叫一次，旋轉後沿用
 * @param timeZone 顯示訂購日期的時區
 * @param photoLoader 讀取訂單照片
 * @param photoWriter 把挑選的照片寫成暫存檔
 * @param coordinator 訂單分頁的導覽
 */
@Composable
fun OrderEditRoute(
    entryId: Long,
    opening: OrderFormOpening,
    makeStore: (OrderEditSeed) -> Store<OrderEditState, OrderEditIntent, OrderEditOutput>,
    timeZone: ZoneId,
    photoLoader: OrderPhotoLoader,
    photoWriter: StagedPhotoWriter,
    coordinator: OrdersCoordinator,
) {
    val model = viewModel {
        OrderEditViewModel(
            opening = opening,
            makeStore = makeStore,
            handleOutput = { coordinator.handleEdit(entryId, it) },
            savedStateHandle = createSavedStateHandle(),
            photoWriter = photoWriter,
        )
    }
    val state by model.collectStateAndOutputs()
    val isDraftLost by model.isDraftLost.collectAsStateWithLifecycle()
    val pickPhotos = rememberPhotoPicker(model::importPhotos)
    var viewedPhotoIndex by rememberSaveable { mutableStateOf<Int?>(null) }
    var dateStep by rememberSaveable { mutableStateOf<OrderDateStep?>(null) }
    val editor = state.content.editor
    val section = editor?.photos

    OnDismissRequest { model.store.send(OrderEditIntent.CancelTapped) }
    OrderEditScreen(
        content = state.content,
        timeZone = timeZone,
        loadPhoto = photoLoader::load,
        onIntent = model.store::send,
        onDateClick = { dateStep = OrderDateStep.DATE },
        onAddPhotos = { section?.let { pickPhotos(it.remainingCount) } },
        onPhotoClick = { viewedPhotoIndex = it },
    )
    val photos = section?.photos
    val viewedIndex = viewedPhotoIndex
    if (viewedIndex != null && photos != null && viewedIndex in photos.indices) {
        BLPhotoViewer(
            count = photos.size,
            initialIndex = viewedIndex,
            load = { index, maxPixelSize -> photoLoader.load(photos[index].toReference(), maxPixelSize) },
            onClose = { viewedPhotoIndex = null },
        )
    }
    LaunchedEffect(photos?.size) {
        // 還原後照片可能變少；留著已經沒有照片的位置，之後加入照片時檢視會自己打開
        if (photos != null && viewedPhotoIndex !in photos.indices) viewedPhotoIndex = null
    }
    if (editor != null && state.content.phase == OrderEditPhase.Editing) {
        OrderDateDialogs(
            step = dateStep,
            epochMillis = editor.form.dateEpochMillis,
            timeZone = timeZone,
            onIntent = model.store::send,
            onStepChange = { dateStep = it },
        )
    }
    LaunchedEffect(isDraftLost) {
        // 表單改以保存的內容開啟，之前開著的照片檢視與日期也不還原；只隱藏的話，看過說明之後會自己打開
        if (isDraftLost) {
            viewedPhotoIndex = null
            dateStep = null
        }
    }
    OrderEditDialogs(
        content = state.content,
        isDraftLost = isDraftLost,
        onIntent = model.store::send,
        onLostDraftDismiss = model::acknowledgeLostDraft,
    )
}

/**
 * 準備系統的照片挑選器；旋轉或行程終止之後仍然收得到結果
 *
 * 挑選器還沒有回傳時不會再開啟一個：連點兩次而疊出兩個時，第二次選的照片會因為張數已滿而沒有加入
 *
 * @param onPicked 使用者選好照片，取消時是空的清單
 * @return 開啟挑選器的函式，參數是還可以加入的張數
 */
@Composable
internal fun rememberPhotoPicker(onPicked: (List<Uri>) -> Unit): (Int) -> Unit {
    // 和等待中的結果一起保存，畫面重建之後才不會開啟第二個
    var isWaiting by rememberSaveable { mutableStateOf(false) }
    val finish = { photos: List<Uri> ->
        isWaiting = false
        onPicked(photos)
    }
    // 每次都建立新的 contract 時，輸入每一個字都會重新登記
    val single = rememberLauncherForActivityResult(remember { PickVisualMedia() }) { finish(listOfNotNull(it)) }
    val multiple = rememberLauncherForActivityResult(remember { PickMultipleVisualMedia() }) { finish(it) }
    return pick@{ remainingCount ->
        if (isWaiting) return@pick
        isWaiting = true
        try {
            // 多選的上限至少是兩張
            if (remainingCount > 1) {
                multiple.launch(
                    PickVisualMediaRequest(
                        mediaType = PickVisualMedia.ImageOnly,
                        maxItems = remainingCount,
                        // 沒有要求時，系統不保證依選取的順序回傳
                        isOrderedSelection = true,
                    ),
                )
            } else {
                single.launch(PickVisualMediaRequest(PickVisualMedia.ImageOnly))
            }
        } catch (exception: ActivityNotFoundException) {
            isWaiting = false
            Log.w(TAG, "裝置沒有照片挑選器：${exception::class.java.simpleName}")
        }
    }
}

/**
 * 轉成照片檔案的位置
 *
 * @receiver 表單裡的一張照片
 * @return 已存照片的雜湊，或新挑選照片的暫存檔
 */
internal fun OrderEditPhoto.toReference(): OrderPhotoReference = when (this) {
    is OrderEditPhoto.Saved -> OrderPhotoReference.Saved(sha256)
    is OrderEditPhoto.Staged -> OrderPhotoReference.Staged(path)
}
