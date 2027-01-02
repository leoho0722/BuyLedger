@file:OptIn(ExperimentalMaterial3Api::class)

package com.leoho.buyledger.ui.designsystem

import android.content.res.Configuration
import android.icu.util.ULocale
import android.view.ContextThemeWrapper
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.DatePicker
import androidx.compose.material3.DatePickerDefaults
import androidx.compose.material3.DatePickerDialog
import androidx.compose.material3.DisplayMode
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.TimeInput
import androidx.compose.material3.TimePicker
import androidx.compose.material3.TimePickerDialog
import androidx.compose.material3.TimePickerDialogDefaults
import androidx.compose.material3.TimePickerDisplayMode
import androidx.compose.material3.rememberDatePickerState
import androidx.compose.material3.rememberTimePickerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withCompositionLocal
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalWindowInfo
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.overlay.TrackPresentation
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKShapes
import java.time.ZoneId
import java.time.ZoneOffset
import java.util.Locale

/**
 * 選擇日期；時、分、秒與毫秒維持原本的值
 *
 * 大字級時先顯示輸入欄位，月曆的格子放不下放大的數字
 *
 * @param epochMillis 目前的時間
 * @param timeZone 顯示日期的時區
 * @param onPick 使用者按了完成，參數是換了日期的時間；由呼叫端關閉
 * @param onDismiss 使用者取消，包含返回鍵與點外側
 */
@Composable
fun BLDatePickerDialog(
    epochMillis: Long,
    timeZone: ZoneId,
    onPick: (Long) -> Unit,
    onDismiss: () -> Unit,
) {
    TrackPresentation(isPresented = true)
    val year = zonedDateTime(epochMillis, timeZone).year
    val supportedYears = DatePickerDefaults.YearRange
    // 月份與星期的語言在建立狀態時決定，不受對話框裡的設定影響
    val state = withCompositionLocal(LocalConfiguration provides screenLanguageConfiguration()) {
        rememberDatePickerState(
            initialSelectedDateMillis = datePickerMillis(epochMillis, timeZone),
            // 目前的年份不在範圍裡時，選擇器會丟出例外
            yearRange = minOf(supportedYears.first, year)..maxOf(supportedYears.last, year),
            initialDisplayMode = if (usesStackedLayout()) DisplayMode.Input else DisplayMode.Picker,
        )
    }
    val pickedMillis = state.selectedDateMillis
    val savedContent = rememberSaveableStateHolder()
    DatePickerDialog(
        onDismissRequest = onDismiss,
        confirmButton = {
            PickerConfirmButton(isEnabled = pickedMillis != null) {
                if (pickedMillis != null) onPick(replacingDate(epochMillis, pickedMillis, timeZone))
            }
        },
        dismissButton = { PickerCancelButton(onDismiss) },
        shape = LKShapes.xl,
        colors = DatePickerDefaults.colors(containerColor = LKTheme.colors.bgElevated),
    ) {
        savedContent.WindowContent {
            ScreenLanguageContent {
                DatePicker(
                    state = state,
                    // 橫向的高度放不下整個月曆
                    modifier = Modifier.verticalScroll(rememberScrollState()),
                    colors = DatePickerDefaults.colors(containerColor = LKTheme.colors.bgElevated),
                )
            }
        }
    }
}

/**
 * 讓元件內建的文字與日期格式使用畫面的語言
 *
 * 裝置的語言都不是 App 支援的語言時，元件會改用裝置的語言或英文，和畫面的文字不同
 *
 * 對話框是另一個視窗，會重新提供裝置的設定，所以要在對話框裡面使用
 *
 * @param content 含有內建文字的元件
 */
@Composable
private fun ScreenLanguageContent(content: @Composable () -> Unit) {
    val context = LocalContext.current
    val configuration = screenLanguageConfiguration()
    // 包在原本的 context 外面，選取文字後開啟其他 App 時才找得到 Activity
    val localizedContext = remember(context, configuration) {
        ContextThemeWrapper(context, context.theme).apply { applyOverrideConfiguration(configuration) }
    }
    CompositionLocalProvider(
        LocalConfiguration provides configuration,
        LocalContext provides localizedContext,
        content = content,
    )
}

/**
 * 取得使用畫面語言的設定
 *
 * 裝置的語言和畫面相同時沿用，輸入日期的順序與每週的第一天才會依使用者的地區
 *
 * @return 裝置的設定，或只換了語言的設定
 */
@Composable
private fun screenLanguageConfiguration(): Configuration {
    val current = LocalConfiguration.current
    val locale = currentLocale
    return remember(current, locale) {
        // 系統給出的語言清單可能是空的
        val usesScreenLanguage = current.locales[0]?.hasSameWriting(locale) == true
        if (usesScreenLanguage) current else Configuration(current).apply { setLocale(locale) }
    }
}

/**
 * 判斷兩個語言的文字是否相同，不比較地區；簡體中文與正體中文不同
 *
 * @param other 要比較的語言
 * @return 語言與文字系統是否都相同
 */
private fun Locale.hasSameWriting(other: Locale): Boolean {
    val full = ULocale.addLikelySubtags(ULocale.forLocale(this))
    val otherFull = ULocale.addLikelySubtags(ULocale.forLocale(other))
    return full.language == otherFull.language && full.script == otherFull.script
}

/**
 * 選擇時與分；日期、秒與毫秒維持原本的值。可以切換鐘面與鍵盤輸入，高度不夠或大字級時只有鍵盤輸入
 *
 * @param epochMillis 目前的時間
 * @param timeZone 顯示時間的時區
 * @param onPick 使用者按了完成，參數是換了時分的時間；由呼叫端關閉
 * @param onDismiss 使用者取消，包含返回鍵與點外側
 */
@Composable
fun BLTimePickerDialog(
    epochMillis: Long,
    timeZone: ZoneId,
    onPick: (Long) -> Unit,
    onDismiss: () -> Unit,
) {
    TrackPresentation(isPresented = true)
    val current = zonedDateTime(epochMillis, timeZone)
    val state = rememberTimePickerState(initialHour = current.hour, initialMinute = current.minute)
    var prefersClock by rememberSaveable { mutableStateOf(true) }
    val windowHeight = LocalWindowInfo.current.containerDpSize.height
    val canShowClock = windowHeight > TimePickerDialogDefaults.MinHeightForTimePicker && !usesStackedLayout()
    val displayMode =
        if (canShowClock && prefersClock) TimePickerDisplayMode.Picker else TimePickerDisplayMode.Input
    TimePickerDialog(
        onDismissRequest = onDismiss,
        confirmButton = {
            PickerConfirmButton { onPick(replacingTime(epochMillis, state.hour, state.minute, timeZone)) }
        },
        title = { ScreenLanguageContent { TimePickerDialogDefaults.Title(displayMode) } },
        modeToggleButton = {
            if (canShowClock) {
                ScreenLanguageContent {
                    TimePickerDialogDefaults.DisplayModeToggle(
                        onDisplayModeChange = { prefersClock = !prefersClock },
                        displayMode = displayMode,
                    )
                }
            }
        },
        dismissButton = { PickerCancelButton(onDismiss) },
        shape = LKShapes.xl,
        containerColor = LKTheme.colors.bgElevated,
    ) {
        ScreenLanguageContent {
            if (displayMode == TimePickerDisplayMode.Picker) TimePicker(state) else TimeInput(state)
        }
    }
}

/**
 * 選擇器的完成按鈕
 *
 * @param isEnabled 是否可以點擊
 * @param onClick 使用者點了按鈕
 */
@Composable
private fun PickerConfirmButton(isEnabled: Boolean = true, onClick: () -> Unit) {
    DialogButton(stringResource(R.string.common_action_button_done), LKTheme.colors.brand, onClick, isEnabled)
}

/**
 * 選擇器的取消按鈕
 *
 * @param onClick 使用者點了按鈕
 */
@Composable
private fun PickerCancelButton(onClick: () -> Unit) {
    DialogButton(stringResource(R.string.common_action_cancel), LKTheme.colors.textSecondary, onClick)
}

/** 選擇日期的預覽 */
@PreviewLightDark
@Composable
private fun BLDatePickerDialogPreview() {
    LKTheme { BLDatePickerDialog(epochMillis = 0, timeZone = ZoneOffset.UTC, onPick = {}, onDismiss = {}) }
}

/** 選擇時間的預覽 */
@PreviewLightDark
@Composable
private fun BLTimePickerDialogPreview() {
    LKTheme { BLTimePickerDialog(epochMillis = 0, timeZone = ZoneOffset.UTC, onPick = {}, onDismiss = {}) }
}
