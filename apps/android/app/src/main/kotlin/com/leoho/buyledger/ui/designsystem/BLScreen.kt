package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKAppBar
import io.github.leoho0722.leokit.components.LKIcons
import io.github.leoho0722.leokit.tokens.LKSpacing

/** 大字級的標題最多顯示的行數 */
private const val MAX_TITLE_LINES = 2

/** 標題列最左邊的按鈕 */
sealed interface BLScreenLeading {

    /** 沒有按鈕，例如分頁的第一個畫面 */
    data object None : BLScreenLeading

    /**
     * 返回上一層
     *
     * @property onClick 使用者點了按鈕
     */
    data class Back(val onClick: () -> Unit) : BLScreenLeading

    /**
     * 關閉表單
     *
     * @property label 朗讀的名稱，例如「取消」
     * @property isEnabled 是否可以點擊，儲存中不行
     * @property onClick 使用者點了按鈕
     */
    data class Close(
        val label: String,
        val isEnabled: Boolean = true,
        val onClick: () -> Unit,
    ) : BLScreenLeading
}

/**
 * 有標題列的畫面；鍵盤出現時內容移到鍵盤上方，捲動內容會收起鍵盤
 *
 * @param title 標題；字級放大時最多兩行
 * @param modifier 套用在整個畫面的 modifier
 * @param leading 標題列最左邊的按鈕
 * @param actions 標題列右側的按鈕
 * @param toast 底部短暫顯示的訊息；不會顯示訊息的畫面是 `null`
 * @param content 畫面的內容，參數是避開標題列與系統列的距離
 */
@Composable
fun BLScreen(
    title: String,
    modifier: Modifier = Modifier,
    leading: BLScreenLeading = BLScreenLeading.None,
    actions: @Composable RowScope.() -> Unit = {},
    toast: BLToastState? = null,
    content: @Composable (PaddingValues) -> Unit,
) {
    Scaffold(
        // 鍵盤上方到內容之間也是畫面的底色
        modifier = modifier
            .background(LKTheme.colors.bgCanvas)
            .imePadding()
            .dismissKeyboardOnScroll(),
        topBar = { ScreenTitleBar(title, leading, actions) },
        snackbarHost = { toast?.let { BLToastHost(it) } },
        containerColor = LKTheme.colors.bgCanvas,
        contentColor = LKTheme.colors.textPrimary,
        content = content,
    )
}

/**
 * 標題列；LeoKit 的高度固定，字級放大時改用會變高的標題列
 *
 * @param title 標題
 * @param leading 最左邊的按鈕
 * @param actions 右側的按鈕
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun ScreenTitleBar(
    title: String,
    leading: BLScreenLeading,
    actions: @Composable RowScope.() -> Unit,
) {
    val colors = LKTheme.colors
    if (usesStackedLayout()) {
        TopAppBar(
            title = {
                Text(
                    text = title,
                    modifier = Modifier.semantics { heading() },
                    overflow = TextOverflow.Ellipsis,
                    maxLines = MAX_TITLE_LINES,
                    style = LKTheme.typography.headline,
                )
            },
            navigationIcon = { LeadingButton(leading) },
            actions = actions,
            expandedHeight = TopAppBarDefaults.TopAppBarExpandedHeight * LocalDensity.current.fontScale,
            colors = TopAppBarDefaults.topAppBarColors(
                containerColor = colors.bgSurface,
                scrolledContainerColor = colors.bgElevated,
                navigationIconContentColor = colors.textPrimary,
                titleContentColor = colors.textPrimary,
                actionIconContentColor = colors.brand,
            ),
        )
    } else {
        LKAppBar(
            title = title,
            navigationIcon = { LeadingButton(leading) },
            actions = { Row(verticalAlignment = Alignment.CenterVertically, content = actions) },
        )
    }
}

/**
 * 標題列最左邊的按鈕
 *
 * @param leading 按鈕的種類；沒有按鈕時不佔空間
 */
@Composable
private fun LeadingButton(leading: BLScreenLeading) {
    when (leading) {
        BLScreenLeading.None -> Unit

        is BLScreenLeading.Back ->
            BLIconButton(BLIcons.Back, label = stringResource(R.string.action_back), onClick = leading.onClick)

        is BLScreenLeading.Close ->
            BLIconButton(LKIcons.Close, leading.label, leading.onClick, enabled = leading.isEnabled)
    }
}

/** 有返回與動作的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun BLScreenPreview() {
    LKTheme {
        BLScreen(
            title = "東京五月團的訂單與對帳",
            leading = BLScreenLeading.Back {},
            actions = { BLIconButton(LKIcons.Plus, label = "新增", onClick = {}) },
        ) { padding ->
            Text("內容", Modifier.padding(padding).padding(LKSpacing.spacing16), style = LKTheme.typography.body)
        }
    }
}
