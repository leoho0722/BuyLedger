package com.leoho.buyledger.ui.campaigns

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import com.leoho.buyledger.R
import com.leoho.buyledger.ui.designsystem.BLFormMessage

/**
 * 說明訂單沒有讀到，並提供重試；放在 `BLFormSection` 裡
 *
 * @param onRetry 使用者要求重新讀取
 * @param modifier 套用在整列的 modifier
 */
@Composable
internal fun CampaignOrdersFailure(onRetry: () -> Unit, modifier: Modifier = Modifier) {
    BLFormMessage(
        text = stringResource(R.string.orders_general_message_orders_load_failed),
        modifier = modifier,
        actionLabel = stringResource(R.string.common_action_button_retry),
        onAction = onRetry,
    )
}
