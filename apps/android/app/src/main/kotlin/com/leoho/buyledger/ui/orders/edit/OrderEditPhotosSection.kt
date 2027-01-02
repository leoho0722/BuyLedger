package com.leoho.buyledger.ui.orders.edit

import androidx.annotation.PluralsRes
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.platform.OrderPhotoReference
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditIntent
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPhoto
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPhotoSection
import com.leoho.buyledger.ui.designsystem.AnnouncedBanner
import com.leoho.buyledger.ui.designsystem.BLFormSection
import com.leoho.buyledger.ui.designsystem.BLIconButton
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.designsystem.BLPhotoThumbnail
import com.leoho.buyledger.ui.designsystem.formRowPadding
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKBannerTone
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSpacing

/** 縮圖的邊長 */
private val thumbnailSize = LKSpacing.spacing64 + LKSpacing.spacing32

/**
 * 訂單照片的縮圖、匯入的進度與加入照片的按鈕
 *
 * @param section 照片與匯入的結果
 * @param isEnabled 是否可以編輯
 * @param loadPhoto 讀取照片
 * @param onIntent 送出畫面的意圖
 * @param onAddPhotos 使用者要加入照片
 * @param onPhotoClick 使用者點了照片，參數是第幾張
 */
@Composable
internal fun OrderEditPhotosSection(
    section: OrderEditPhotoSection,
    isEnabled: Boolean,
    loadPhoto: suspend (OrderPhotoReference, Int) -> ImageBitmap?,
    onIntent: (OrderEditIntent) -> Unit,
    onAddPhotos: () -> Unit,
    onPhotoClick: (Int) -> Unit,
) {
    BLFormSection(
        title = stringResource(
            R.string.orders_edit_label_order_photos_count,
            section.photos.size,
            section.maximumCount,
        ),
        footer = stringResource(R.string.orders_edit_message_photo_limit_notice, section.maximumCount),
    ) {
        if (section.photos.isNotEmpty()) {
            Row(
                modifier = Modifier.horizontalScroll(rememberScrollState()).formRowPadding(),
                horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
            ) {
                section.photos.forEachIndexed { index, photo ->
                    key(photo.id) {
                        PhotoItem(
                            photo = photo,
                            isEnabled = isEnabled,
                            loadPhoto = loadPhoto,
                            onClick = { onPhotoClick(index) },
                            onDelete = { onIntent(OrderEditIntent.PhotoRemoved(photo.id)) },
                        )
                    }
                }
            }
        }
        if (section.isImporting) {
            Box(Modifier.formRowPadding()) {
                AnnouncedBanner(stringResource(R.string.orders_edit_message_adding_photos), LKBannerTone.Neutral)
            }
        }
        PhotoCountNotice(R.plurals.orders_edit_message_photos_unavailable_notice, section.unavailableCount)
        PhotoCountNotice(R.plurals.orders_edit_message_photo_import_failed_notice, section.failedImportCount)
        if (section.remainingCount > 0) {
            AddRowButton(
                label = stringResource(R.string.orders_edit_label_add_photos),
                isEnabled = isEnabled,
                icon = BLIcons.AddPhoto,
                onClick = onAddPhotos,
            )
        }
    }
}

/**
 * 一張縮圖與下方的刪除按鈕；按鈕疊在縮圖上會佔掉一半的範圍，容易誤刪
 *
 * @param photo 要顯示的照片，讀不到時顯示佔位圖，仍然可以檢視與刪除
 * @param isEnabled 是否可以編輯
 * @param loadPhoto 讀取照片
 * @param onClick 使用者點了縮圖
 * @param onDelete 使用者點了刪除
 */
@Composable
private fun PhotoItem(
    photo: OrderEditPhoto,
    isEnabled: Boolean,
    loadPhoto: suspend (OrderPhotoReference, Int) -> ImageBitmap?,
    onClick: () -> Unit,
    onDelete: () -> Unit,
) {
    val reference = photo.toReference()
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        BLPhotoThumbnail(
            photoKey = reference,
            contentDescription = stringResource(R.string.orders_edit_label_order_photos),
            load = { loadPhoto(reference, it) },
            modifier = Modifier
                .size(thumbnailSize)
                .clip(LKShapes.md)
                .clickable(enabled = isEnabled, onClick = onClick),
        )
        BLIconButton(
            icon = BLIcons.Trash,
            label = stringResource(R.string.common_ui_label_delete_photo),
            onClick = onDelete,
            enabled = isEnabled,
            tint = LKTheme.colors.dangerInk,
        )
    }
}

/**
 * 沒有加入或沒有還原的張數；沒有時不顯示
 *
 * @param messageId 說明，參數是張數
 * @param count 張數
 */
@Composable
private fun PhotoCountNotice(@PluralsRes messageId: Int, count: Int) {
    if (count == 0) return
    Box(Modifier.formRowPadding()) {
        AnnouncedBanner(pluralStringResource(messageId, count, count), LKBannerTone.Warning)
    }
}

/** 有照片、正在加入而且有照片失敗的預覽；靜態預覽不讀取照片 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun OrderEditPhotosSectionPreview() {
    val section = sampleOrderEditEditor().photos
    LKTheme {
        Column(Modifier.padding(LKSpacing.spacing16)) {
            OrderEditPhotosSection(
                section = section.copy(isImporting = true, failedImportCount = 1, unavailableCount = 2),
                isEnabled = true,
                loadPhoto = { _, _ -> null },
                onIntent = {},
                onAddPhotos = {},
                onPhotoClick = {},
            )
        }
    }
}
