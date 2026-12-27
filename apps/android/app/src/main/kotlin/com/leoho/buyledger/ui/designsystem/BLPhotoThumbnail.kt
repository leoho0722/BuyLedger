package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.sizeIn
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/** 照片會裁切成填滿縮圖，讀取的長邊要比縮圖長才不會模糊 */
private const val CROPPED_LENGTH_RATIO = 2

/**
 * 填滿固定範圍的照片縮圖；讀取中與讀不到時佔有相同的空間
 *
 * @param photoKey 識別照片的值，改變時重新讀取
 * @param contentDescription 照片的朗讀內容；讀取中與讀不到時改為朗讀狀態
 * @param load 依最長邊的像素讀取照片，讀不到時回傳 `null`
 * @param modifier 套用在縮圖的 modifier，由它決定大小與點擊
 */
@Composable
fun BLPhotoThumbnail(
    photoKey: Any,
    contentDescription: String,
    load: suspend (Int) -> ImageBitmap?,
    modifier: Modifier = Modifier,
) {
    var longestSide by remember { mutableIntStateOf(0) }
    val content = rememberPhotoContent(photoKey, maxPixelSize = longestSide * CROPPED_LENGTH_RATIO, load)
    val description = when (content) {
        PhotoContent.Loading -> stringResource(R.string.common_action_label_loading)
        is PhotoContent.Loaded -> contentDescription
        PhotoContent.Unavailable -> stringResource(R.string.common_ui_label_photo_unavailable)
    }
    Box(
        modifier = modifier
            .semantics {
                this.contentDescription = description
                role = Role.Image
            }
            .sizeIn(minWidth = LKSpacing.spacing64, minHeight = LKSpacing.spacing64)
            .clip(LKShapes.md)
            .background(LKTheme.colors.bgSubtle)
            .onSizeChanged { longestSide = maxOf(it.width, it.height) },
        contentAlignment = Alignment.Center,
    ) {
        when (content) {
            PhotoContent.Loading -> Unit
            is PhotoContent.Loaded -> Image(
                bitmap = content.image,
                contentDescription = null,
                modifier = Modifier.fillMaxSize(),
                contentScale = ContentScale.Crop,
            )
            PhotoContent.Unavailable -> Icon(
                imageVector = BLIcons.PhotoMissing,
                contentDescription = null,
                modifier = Modifier.size(LKSize.iconLg),
                tint = LKTheme.colors.textSecondary,
            )
        }
    }
}

/** 讀取中與讀不到的預覽；靜態預覽不執行讀取，互動預覽的第二張會顯示佔位圖 */
@PreviewLightDark
@Composable
private fun BLPhotoThumbnailPreview() {
    LKTheme {
        Row(
            modifier = Modifier.background(LKTheme.colors.bgSurface).padding(LKSpacing.spacing16),
            horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
        ) {
            BLPhotoThumbnail(photoKey = 1, contentDescription = "訂單照片", load = { ImageBitmap(it, it) })
            BLPhotoThumbnail(photoKey = 2, contentDescription = "訂單照片", load = { null })
        }
    }
}
