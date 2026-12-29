package com.leoho.buyledger.ui.orders.edit

import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.platform.OrderPhotoReference
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.presentation.orderedit.OrderConflictField
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditFee
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditField
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditIntent
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditItem
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditPhoto
import com.leoho.buyledger.shared.presentation.orderedit.OrderFieldValue
import com.leoho.buyledger.ui.components.titleId
import com.leoho.buyledger.ui.designsystem.BLFormSection
import com.leoho.buyledger.ui.designsystem.BLPhotoThumbnail
import com.leoho.buyledger.ui.designsystem.formRowPadding
import com.leoho.buyledger.ui.format.DateStyle
import com.leoho.buyledger.ui.format.UNAVAILABLE_TEXT
import com.leoho.buyledger.ui.format.currencyName
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatDate
import com.leoho.buyledger.ui.format.formatFeePercent
import com.leoho.buyledger.ui.format.formatNumber
import com.leoho.buyledger.ui.format.formatTwd
import com.leoho.buyledger.ui.format.joinNames
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKButton
import io.github.leoho0722.leokit.components.LKButtonVariant
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing
import java.time.ZoneId
import java.time.ZoneOffset
import java.util.Locale

/** 並列比較的縮圖邊長 */
private val comparedThumbnailSize = LKSpacing.spacing64 + LKSpacing.spacing8

/** 商品的數量與單價不顯示小數 */
private val itemFractionDigits = 0..0

/**
 * 訂單已在別處更新而沒有儲存：並列不同的欄位，由使用者決定以最新內容繼續或捨棄修改
 *
 * @param fields 內容不同的欄位；別處的修改和輸入相同時是空的，只顯示說明與兩個選擇
 * @param timeZone 顯示日期的時區
 * @param contentPadding 避開標題列與系統列的距離
 * @param loadPhoto 讀取照片
 * @param onIntent 送出使用者的選擇
 */
@Composable
internal fun OrderEditConflictContent(
    fields: List<OrderConflictField>,
    timeZone: ZoneId,
    contentPadding: PaddingValues,
    loadPhoto: suspend (OrderPhotoReference, Int) -> ImageBitmap?,
    onIntent: (OrderEditIntent) -> Unit,
) {
    Box(
        modifier = Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(contentPadding),
        contentAlignment = Alignment.TopCenter,
    ) {
        Column(
            modifier = Modifier.widthIn(max = LKSize.contentMax).fillMaxWidth().padding(LKSpacing.spacing16),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
        ) {
            Text(
                text = stringResource(R.string.orders_edit_title_conflict),
                modifier = Modifier.semantics { heading() },
                color = LKTheme.colors.textPrimary,
                style = LKTheme.typography.title3,
            )
            Text(
                text = stringResource(R.string.orders_edit_message_conflict_notice),
                color = LKTheme.colors.textSecondary,
                style = LKTheme.typography.body,
            )
            for (field in fields) ConflictField(field, timeZone, loadPhoto)
            LKButton(
                label = stringResource(R.string.orders_edit_button_continue_with_latest),
                onClick = { onIntent(OrderEditIntent.ConflictContinueTapped) },
                modifier = Modifier.padding(top = LKSpacing.spacing16),
                fullWidth = true,
            )
            LKButton(
                label = stringResource(R.string.orders_edit_button_discard_my_changes),
                onClick = { onIntent(OrderEditIntent.ConflictDiscardTapped) },
                variant = LKButtonVariant.Destructive,
                fullWidth = true,
            )
        }
    }
}

/**
 * 一個欄位目前的內容與使用者輸入的內容
 *
 * @param field 內容不同的欄位
 * @param timeZone 顯示日期的時區
 * @param loadPhoto 讀取照片
 */
@Composable
private fun ConflictField(
    field: OrderConflictField,
    timeZone: ZoneId,
    loadPhoto: suspend (OrderPhotoReference, Int) -> ImageBitmap?,
) {
    BLFormSection(title = stringResource(field.field.titleId)) {
        ConflictValue(R.string.orders_edit_label_conflict_current, field.field, field.current, timeZone, loadPhoto)
        ConflictValue(R.string.orders_edit_label_conflict_entered, field.field, field.entered, timeZone, loadPhoto)
    }
}

/**
 * 其中一邊的內容，標題與內容朗讀成一個元素
 *
 * @param labelId 哪一邊的標題
 * @param field 欄位
 * @param value 這一邊的內容
 * @param timeZone 顯示日期的時區
 * @param loadPhoto 讀取照片
 */
@Composable
private fun ConflictValue(
    labelId: Int,
    field: OrderEditField,
    value: OrderFieldValue,
    timeZone: ZoneId,
    loadPhoto: suspend (OrderPhotoReference, Int) -> ImageBitmap?,
) {
    Column(
        modifier = Modifier.fillMaxWidth().semantics(mergeDescendants = true) {}.formRowPadding(),
        verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4),
    ) {
        Text(
            text = stringResource(labelId),
            color = LKTheme.colors.textSecondary,
            style = LKTheme.typography.footnote,
        )
        when {
            value is OrderFieldValue.Items && value.items.isNotEmpty() -> value.items.forEach { ItemValue(it) }
            value is OrderFieldValue.Photos && value.photos.isNotEmpty() -> PhotoValues(value.photos, loadPhoto)
            else -> ValueText(conflictText(field, value, timeZone))
        }
    }
}

/**
 * 一段內容
 *
 * @param text 要顯示的文字
 */
@Composable
private fun ValueText(text: String) {
    Text(text, color = LKTheme.colors.textPrimary, style = LKTheme.typography.body)
}

/**
 * 內容下方的補充
 *
 * @param text 要顯示的文字
 * @param modifier 套用在文字的 modifier
 */
@Composable
private fun DetailText(text: String, modifier: Modifier = Modifier) {
    Text(text, modifier, color = LKTheme.colors.textSecondary, style = LKTheme.typography.footnote)
}

/**
 * 一項商品的名稱、數量與單價；單價不帶幣別，幣別另外比較
 *
 * @param item 要顯示的商品
 */
@Composable
private fun ItemValue(item: OrderEditItem) {
    val quantityLabel = stringResource(R.string.orders_edit_label_quantity)
    val unitPriceLabel = stringResource(R.string.orders_edit_label_unit_price)
    val quantity = formatNumber(item.quantity.value, itemFractionDigits)
    val unitPrice = formatNumber(item.unitPrice.value, itemFractionDigits)
    Column {
        ValueText(item.name.ifBlank { stringResource(R.string.orders_general_label_unnamed_item) })
        Row(horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing12)) {
            DetailText("$quantityLabel $quantity", Modifier.alignByBaseline())
            DetailText("$unitPriceLabel $unitPrice", Modifier.alignByBaseline())
        }
    }
}

/**
 * 可以左右捲動的縮圖
 *
 * @param photos 要顯示的照片
 * @param loadPhoto 讀取照片
 */
@Composable
private fun PhotoValues(photos: List<OrderEditPhoto>, loadPhoto: suspend (OrderPhotoReference, Int) -> ImageBitmap?) {
    Row(
        modifier = Modifier.horizontalScroll(rememberScrollState()),
        horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
    ) {
        for (photo in photos) {
            val reference = photo.toReference()
            BLPhotoThumbnail(
                photoKey = reference,
                contentDescription = stringResource(R.string.orders_edit_label_order_photos),
                load = { loadPhoto(reference, it) },
                modifier = Modifier.size(comparedThumbnailSize),
            )
        }
    }
}

/**
 * 把一邊的內容轉成文字
 *
 * @param field 欄位，幣別顯示名稱而不是代碼
 * @param value 這一邊的內容
 * @param timeZone 顯示日期的時區
 * @return 顯示的文字；沒有內容時為「—」
 */
@Composable
private fun conflictText(
    field: OrderEditField,
    value: OrderFieldValue,
    timeZone: ZoneId,
): String {
    val locale = currentLocale
    val text = when (value) {
        is OrderFieldValue.Text ->
            if (field == OrderEditField.CURRENCY) currencyName(value.text, locale) else value.text

        is OrderFieldValue.Amount -> formatTwd(value.value, locale)

        is OrderFieldValue.Names -> joinNames(value.names)

        is OrderFieldValue.Timestamp -> formatDate(value.epochMillis, DateStyle.FULL_TIMESTAMP, timeZone, locale)

        is OrderFieldValue.Status -> stringResource(value.status.titleId)

        is OrderFieldValue.Receipt -> stringResource(value.status.titleId)

        is OrderFieldValue.Fees -> value.fees.joinToString("\n") { "${it.name} ${feeText(it, locale)}" }

        is OrderFieldValue.Items, is OrderFieldValue.Photos -> ""
    }
    return text.ifBlank { UNAVAILABLE_TEXT }
}

/**
 * 顯示一筆費用的數值
 *
 * @param fee 要顯示的費用
 * @param locale 畫面使用的語言
 * @return 比例費用是百分比，固定金額是新台幣
 */
private fun feeText(fee: OrderEditFee, locale: Locale): String = when (fee.calculation) {
    FeeCalculation.RATE -> formatFeePercent(fee.value.value)
    FeeCalculation.FIXED_AMOUNT -> formatTwd(fee.value.value, locale)
}

/** 欄位的名稱，和表單上的相同 */
private val OrderEditField.titleId: Int
    get() = when (this) {
        OrderEditField.CUSTOMER_NAME -> R.string.orders_list_label_customer_name
        OrderEditField.ORDER_SOURCE -> R.string.orders_detail_label_order_source
        OrderEditField.CATEGORIES -> R.string.orders_list_label_item_category
        OrderEditField.DATE -> R.string.orders_edit_label_order_date
        OrderEditField.STATUS -> R.string.orders_list_label_status
        OrderEditField.CURRENCY -> R.string.orders_edit_label_currency
        OrderEditField.PAYMENT_METHOD -> R.string.orders_list_label_payment_method
        OrderEditField.RECONCILIATION_STATUS -> R.string.orders_edit_label_reconciliation_status
        OrderEditField.CHARGED_AMOUNT -> R.string.orders_edit_label_customer_payment
        OrderEditField.CARDLESS_DEDUCTION -> R.string.orders_detail_label_cardless_deduction
        OrderEditField.CARDLESS_SUPPLEMENT -> R.string.orders_detail_label_cardless_topup
        OrderEditField.CAMPAIGNS -> R.string.orders_detail_title_campaigns
        OrderEditField.PAYMENT_RECEIPT_STATUS -> R.string.orders_edit_label_payment_status
        OrderEditField.ITEM_COST -> R.string.orders_edit_label_item_cost
        OrderEditField.FOREIGN_DOMESTIC_SHIPPING -> R.string.orders_detail_label_foreign_local_shipping
        OrderEditField.INTERNATIONAL_SHIPPING -> R.string.orders_detail_label_international_shipping
        OrderEditField.DOMESTIC_SHIPPING -> R.string.orders_detail_label_local_shipping
        OrderEditField.FEES -> R.string.orders_lookup_label_fee_item
        OrderEditField.ITEMS -> R.string.orders_detail_label_item_details
        OrderEditField.NOTES -> R.string.orders_detail_label_notes
        OrderEditField.PHOTOS -> R.string.orders_edit_label_order_photos
    }

/** 每一種內容各一個欄位的預覽；靜態預覽不讀取照片 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun OrderEditConflictContentPreview() {
    LKTheme {
        Box(Modifier.background(LKTheme.colors.bgCanvas)) {
            OrderEditConflictContent(
                fields = sampleConflictFields(),
                timeZone = ZoneOffset.UTC,
                contentPadding = PaddingValues(),
                loadPhoto = { _, _ -> null },
                onIntent = {},
            )
        }
    }
}
