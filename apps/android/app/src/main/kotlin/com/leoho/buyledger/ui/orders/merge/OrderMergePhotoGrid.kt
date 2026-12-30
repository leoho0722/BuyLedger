package com.leoho.buyledger.ui.orders.merge

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.itemsIndexed
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.platform.OrderPhotoReference
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeIntent
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergePhoto
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeStep
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.designsystem.BLPhotoThumbnail
import com.leoho.buyledger.ui.designsystem.BLPlainButton
import com.leoho.buyledger.ui.designsystem.BLScreen
import com.leoho.buyledger.ui.designsystem.BLScreenLeading
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKOpacity
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/** 一格照片的最小邊長 */
private val minimumTileSize = LKSpacing.spacing64 + LKSpacing.spacing32

/**
 * 兩筆訂單的照片超過上限時，選擇合併後要保留的照片
 *
 * @param step 全部照片與張數上限
 * @param loadPhoto 讀取照片
 * @param onIntent 送出畫面的意圖
 * @param modifier 套用在整個畫面的 modifier
 */
@Composable
internal fun OrderMergePhotoPicker(
    step: OrderMergeStep.SelectPhotos,
    loadPhoto: suspend (OrderPhotoReference, Int) -> ImageBitmap?,
    onIntent: (OrderMergeIntent) -> Unit,
    modifier: Modifier = Modifier,
) {
    BLScreen(
        title = stringResource(R.string.orders_merge_label_keep_photos),
        modifier = modifier,
        leading = BLScreenLeading.Back { onIntent(OrderMergeIntent.BackToCandidatesTapped) },
        actions = {
            BLPlainButton(
                label = stringResource(R.string.orders_list_button_continue),
                onClick = { onIntent(OrderMergeIntent.PhotoSelectionConfirmed) },
            )
        },
    ) { padding ->
        LazyVerticalGrid(
            columns = GridCells.Adaptive(minimumTileSize),
            modifier = Modifier.fillMaxSize().padding(horizontal = LKSpacing.spacing16),
            contentPadding = padding,
            horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
        ) {
            item(span = { GridItemSpan(maxLineSpan) }) {
                Text(
                    text = stringResource(
                        R.string.orders_merge_message_photo_limit_notice,
                        step.photos.size,
                        step.maximumCount,
                        step.selectedCount,
                        step.maximumCount,
                    ),
                    modifier = Modifier.padding(vertical = LKSpacing.spacing8),
                    color = LKTheme.colors.textSecondary,
                    style = LKTheme.typography.footnote,
                )
            }
            itemsIndexed(step.photos) { index, photo ->
                PhotoTile(photo, loadPhoto) { onIntent(OrderMergeIntent.PhotoToggled(index)) }
            }
        }
    }
}

/**
 * 一張可以選擇的照片；讀不到時顯示佔位圖，仍然可以選擇
 *
 * @param photo 要顯示的照片與是否保留
 * @param loadPhoto 讀取照片
 * @param onToggle 使用者改變了選擇
 */
@Composable
private fun PhotoTile(
    photo: OrderMergePhoto,
    loadPhoto: suspend (OrderPhotoReference, Int) -> ImageBitmap?,
    onToggle: () -> Unit,
) {
    val reference = OrderPhotoReference.Saved(photo.sha256)
    val colors = LKTheme.colors
    val description = stringResource(
        if (photo.isSelected) {
            R.string.orders_general_label_do_not_keep_photo
        } else {
            R.string.orders_general_label_keep_photo
        },
    )
    Box(
        modifier = Modifier
            .aspectRatio(1f)
            .clip(LKShapes.md)
            .clickable(role = Role.Button, onClick = onToggle)
            .semantics {
                contentDescription = description
                selected = photo.isSelected
            },
    ) {
        BLPhotoThumbnail(
            photoKey = reference,
            contentDescription = stringResource(R.string.orders_edit_label_order_photos),
            load = { loadPhoto(reference, it) },
            modifier = Modifier.fillMaxSize(),
        )
        if (photo.isSelected) {
            Box(Modifier.matchParentSize().border(LKSize.focusRingW, colors.brand, LKShapes.md))
        } else {
            // 以頁面底色蓋淡，不用 `Modifier.alpha`：它在 Mac 與 CI 畫出的顏色差一階，截圖比對會失敗
            Box(Modifier.matchParentSize().background(colors.bgCanvas.copy(alpha = 1f - LKOpacity.opacityDisabled)))
        }
        Icon(
            imageVector = if (photo.isSelected) BLIcons.CheckCircleFilled else BLIcons.CircleOutline,
            contentDescription = null,
            modifier = Modifier
                .align(Alignment.TopEnd)
                .padding(LKSpacing.spacing4)
                .background(colors.bgSurface, LKShapes.pill)
                .size(LKSize.iconLg),
            tint = if (photo.isSelected) colors.brand else colors.textSecondary,
        )
    }
}

/** 選了其中五張的預覽；靜態預覽不讀取照片 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun OrderMergePhotoPickerPreview() {
    val photos = List(6) { index ->
        OrderMergePhoto(sha256 = "photo-$index", byteCount = 0, isSelected = index != 5)
    }
    LKTheme {
        OrderMergePhotoPicker(
            step = OrderMergeStep.SelectPhotos(photos, maximumCount = 5),
            loadPhoto = { _, _ -> null },
            onIntent = {},
        )
    }
}
