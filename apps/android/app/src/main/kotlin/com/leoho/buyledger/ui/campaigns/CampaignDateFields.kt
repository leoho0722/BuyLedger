package com.leoho.buyledger.ui.campaigns

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDraft
import com.leoho.buyledger.ui.designsystem.BLFormSection
import com.leoho.buyledger.ui.designsystem.BLSelectionRow
import com.leoho.buyledger.ui.designsystem.BLToggleRow
import com.leoho.buyledger.ui.format.DateStyle
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatDate
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKSpacing
import java.time.ZoneId
import java.time.ZoneOffset

/** 以對話框選擇的欄位 */
internal enum class CampaignDateField {

    /** 開團日期 */
    OPEN_DATE,

    /** 結單日期 */
    CLOSE_DATE,

    /** 提醒的日期 */
    REMINDER_DATE,

    /** 提醒的時間 */
    REMINDER_TIME,
}

/**
 * 開團日期與結單日期；兩個日期沒有先後的限制
 *
 * @param draft 目前的內容
 * @param timeZone 顯示日期的時區
 * @param isEditable 是否可以修改
 * @param onSelect 使用者要更改一個日期
 */
@Composable
internal fun CampaignDateRows(
    draft: CampaignDraft,
    timeZone: ZoneId,
    isEditable: Boolean,
    onSelect: (CampaignDateField) -> Unit,
) {
    DateRow(
        label = stringResource(R.string.campaigns_detail_label_opening_date),
        text = formatDate(draft.openDateEpochMillis, DateStyle.DAY_TITLE_WITH_YEAR, timeZone, currentLocale),
        isEditable = isEditable,
        onClick = { onSelect(CampaignDateField.OPEN_DATE) },
    )
    DateRow(
        label = stringResource(R.string.campaigns_detail_label_close_date),
        text = formatDate(draft.closeDateEpochMillis, DateStyle.DAY_TITLE_WITH_YEAR, timeZone, currentLocale),
        isEditable = isEditable,
        onClick = { onSelect(CampaignDateField.CLOSE_DATE) },
    )
}

/**
 * 訂購提醒的開關；開啟時才出現提醒的日期與時間
 *
 * @param draft 目前的內容
 * @param timeZone 顯示時間的時區
 * @param isEditable 是否可以修改
 * @param onToggle 使用者切換開關
 * @param onSelect 使用者要更改提醒的日期或時間
 */
@Composable
internal fun CampaignReminderFields(
    draft: CampaignDraft,
    timeZone: ZoneId,
    isEditable: Boolean,
    onToggle: (Boolean) -> Unit,
    onSelect: (CampaignDateField) -> Unit,
) {
    BLToggleRow(
        label = stringResource(R.string.campaigns_detail_label_order_reminder),
        isOn = draft.wantsReminder,
        onChange = onToggle,
        enabled = isEditable,
    )
    if (draft.wantsReminder) {
        DateRow(
            label = stringResource(R.string.campaigns_edit_reminder_date),
            text = formatDate(draft.reminderEpochMillis, DateStyle.DAY_TITLE_WITH_YEAR, timeZone, currentLocale),
            isEditable = isEditable,
            onClick = { onSelect(CampaignDateField.REMINDER_DATE) },
        )
        DateRow(
            label = stringResource(R.string.campaigns_detail_label_reminder_time),
            text = formatDate(draft.reminderEpochMillis, DateStyle.TIME, timeZone, currentLocale),
            isEditable = isEditable,
            onClick = { onSelect(CampaignDateField.REMINDER_TIME) },
        )
    }
}

/**
 * 顯示一個日期或時間，點選後以對話框更改
 *
 * @param label 欄位的名稱
 * @param text 已經格式化的日期或時間
 * @param isEditable 是否可以修改
 * @param onClick 使用者點了這一列
 */
@Composable
private fun DateRow(
    label: String,
    text: String,
    isEditable: Boolean,
    onClick: () -> Unit,
) {
    // 一定有值，所以沒有提示文字
    BLSelectionRow(label = label, value = text, placeholder = "", onClick = onClick, enabled = isEditable)
}

/** 開啟提醒的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun CampaignReminderFieldsPreview() {
    val draft = CampaignDraft(
        name = "四月韓國團",
        openDateEpochMillis = 0,
        closeDateEpochMillis = 604_800_000,
        status = CampaignStatus.ONGOING,
        notes = "",
        wantsReminder = true,
        reminderEpochMillis = 637_200_000,
    )
    LKTheme {
        BLFormSection(modifier = Modifier.background(LKTheme.colors.bgCanvas).padding(LKSpacing.spacing16)) {
            CampaignDateRows(draft, ZoneOffset.UTC, isEditable = true, onSelect = {})
            CampaignReminderFields(draft, ZoneOffset.UTC, isEditable = true, onToggle = {}, onSelect = {})
        }
    }
}
