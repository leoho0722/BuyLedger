package com.leoho.buyledger.ui.campaigns

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKBadge
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 開團狀態的標記，結團之後再多一個；由外層決定左右或上下排列
 *
 * @param status 是否仍在收單
 * @param isSettled 是否已結團
 */
@Composable
internal fun CampaignStatusBadges(status: CampaignStatus, isSettled: Boolean) {
    LKBadge(label = stringResource(status.titleId), tone = status.tone, dot = true)
    if (isSettled) LKBadge(label = stringResource(R.string.campaigns_list_label_settled))
}

/** 兩種狀態與已結團的預覽 */
@PreviewLightDark
@Composable
private fun CampaignStatusBadgesPreview() {
    LKTheme {
        Column(
            modifier = Modifier.background(LKTheme.colors.bgSurface).padding(LKSpacing.spacing16),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
        ) {
            CampaignStatusBadges(CampaignStatus.ONGOING, isSettled = false)
            CampaignStatusBadges(CampaignStatus.CLOSED, isSettled = true)
        }
    }
}
