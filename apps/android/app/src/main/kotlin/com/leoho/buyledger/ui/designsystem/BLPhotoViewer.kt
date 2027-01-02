package com.leoho.buyledger.ui.designsystem

import androidx.compose.animation.core.FiniteAnimationSpec
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.animateOffsetAsState
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.rememberTransformableState
import androidx.compose.foundation.gestures.transformable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.PagerState
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.PreviewLightDark
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.compose.ui.window.DialogWindowProvider
import androidx.core.view.WindowCompat
import com.leoho.buyledger.R
import com.leoho.buyledger.ui.format.formatProgress
import com.leoho.buyledger.ui.overlay.TrackPresentation
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKEmptyState
import io.github.leoho0722.leokit.components.LKSpinner
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSpacing

/** 放大與縮小的動畫時間，和 iOS 相同 */
private const val ZOOM_ANIMATION_MILLIS = 200

/** 照片依放大兩倍時的大小讀取，放大後才不會模糊 */
private const val ZOOMED_LENGTH_RATIO = 2

/** 底色的亮度超過這個值時，系統列使用深色圖示 */
private const val LIGHT_BACKGROUND_LUMINANCE = 0.5f

/**
 * 蓋滿整個視窗的照片檢視，標題是第幾張；可以左右換頁、點兩下或以手勢縮放，返回鍵只關閉檢視
 *
 * @param count 照片的張數，至少一張
 * @param initialIndex 開啟時顯示第幾張，從 0 開始；旋轉與解鎖 App 之後保留目前的頁
 * @param load 依第幾張與最長邊的像素讀取照片，讀不到時回傳 `null`
 * @param onClose 使用者關閉檢視，由呼叫端的狀態移除這個元件
 */
@Composable
fun BLPhotoViewer(
    count: Int,
    initialIndex: Int,
    load: suspend (Int, Int) -> ImageBitmap?,
    onClose: () -> Unit,
) {
    TrackPresentation(isPresented = true)
    val savedContent = rememberSaveableStateHolder()
    Dialog(
        onDismissRequest = onClose,
        properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false),
    ) {
        EdgeToEdgeWindow()
        savedContent.WindowContent { PhotoViewerContent(count, initialIndex, load, onClose) }
    }
}

/** 讓對話框的視窗延伸到系統列後面，系統列的圖示配合底色 */
@Composable
private fun EdgeToEdgeWindow() {
    val view = LocalView.current
    val isLightBackground = LKTheme.colors.bgCanvas.luminance() > LIGHT_BACKGROUND_LUMINANCE
    SideEffect {
        val window = (view.parent as DialogWindowProvider).window
        WindowCompat.enableEdgeToEdge(window)
        WindowCompat.getInsetsController(window, view).apply {
            isAppearanceLightStatusBars = isLightBackground
            isAppearanceLightNavigationBars = isLightBackground
        }
    }
}

/**
 * 標題列與可以換頁的照片
 *
 * @param count 照片的張數
 * @param initialIndex 開啟時顯示第幾張
 * @param load 讀取照片
 * @param onClose 使用者點了關閉
 */
@Composable
private fun PhotoViewerContent(
    count: Int,
    initialIndex: Int,
    load: suspend (Int, Int) -> ImageBitmap?,
    onClose: () -> Unit,
) {
    val pagerState = rememberPagerState(initialPage = initialIndex) { count }
    BLScreen(
        title = formatProgress(done = pagerState.currentPage + 1, total = count),
        modifier = Modifier.fillMaxSize(),
        leading = BLScreenLeading.Close(stringResource(R.string.common_action_label_close), onClick = onClose),
    ) { padding ->
        PhotoPager(pagerState, load, Modifier.padding(padding))
    }
}

/**
 * 左右換頁的照片；放大時拖曳是平移，不能換頁
 *
 * @param pagerState 目前的頁
 * @param load 讀取照片
 * @param modifier 套用在整個範圍的 modifier
 */
@Composable
private fun PhotoPager(
    pagerState: PagerState,
    load: suspend (Int, Int) -> ImageBitmap?,
    modifier: Modifier = Modifier,
) {
    var zoom by remember { mutableStateOf(PhotoZoom()) }
    LaunchedEffect(pagerState.currentPage) { zoom = PhotoZoom() }
    HorizontalPager(
        state = pagerState,
        modifier = modifier.fillMaxSize().clipToBounds(),
        userScrollEnabled = !zoom.isZoomedIn,
    ) { page ->
        PhotoPage(
            page = page,
            load = load,
            zoom = if (page == pagerState.currentPage) zoom else PhotoZoom(),
            onZoomChange = { change -> zoom = change(zoom) },
        )
    }
}

/**
 * 一頁照片；讀不到時說明原因
 *
 * @param page 第幾張
 * @param load 讀取照片
 * @param zoom 目前的縮放
 * @param onZoomChange 使用者縮放、平移或點兩下，參數由目前的縮放算出新的縮放
 */
@Composable
private fun PhotoPage(
    page: Int,
    load: suspend (Int, Int) -> ImageBitmap?,
    zoom: PhotoZoom,
    onZoomChange: ((PhotoZoom) -> PhotoZoom) -> Unit,
) {
    var longestSide by remember { mutableIntStateOf(0) }
    val content = rememberPhotoContent(photoKey = page, maxPixelSize = longestSide * ZOOMED_LENGTH_RATIO) {
        load(page, it)
    }
    Box(
        modifier = Modifier.fillMaxSize().onSizeChanged { longestSide = maxOf(it.width, it.height) },
        contentAlignment = Alignment.Center,
    ) {
        when (content) {
            PhotoContent.Loading -> LKSpinner(contentDescription = stringResource(R.string.common_action_label_loading))
            is PhotoContent.Loaded -> ZoomablePhoto(content.image, zoom, onZoomChange)
            PhotoContent.Unavailable -> UnavailablePhoto()
        }
    }
}

/**
 * 可以縮放的照片，手勢的範圍是整頁；系統關閉動畫時直接顯示結果
 *
 * @param image 照片
 * @param zoom 目前的縮放
 * @param onZoomChange 使用者縮放、平移或點兩下
 */
@Composable
private fun ZoomablePhoto(
    image: ImageBitmap,
    zoom: PhotoZoom,
    onZoomChange: ((PhotoZoom) -> PhotoZoom) -> Unit,
) {
    val gesture = rememberTransformableState { _, zoomChange, panChange, _ ->
        onZoomChange { it.transformed(zoomChange, panChange) }
    }
    LaunchedEffect(gesture.isTransformInProgress) {
        if (!gesture.isTransformInProgress) onZoomChange(PhotoZoom::settled)
    }
    val scale by animateFloatAsState(zoom.scale, zoomAnimation(gesture.isTransformInProgress), label = "scale")
    val offset by animateOffsetAsState(zoom.offset, zoomAnimation(gesture.isTransformInProgress), label = "offset")
    Box(
        modifier = Modifier
            .fillMaxSize()
            .transformable(gesture, canPan = { zoom.isZoomedIn })
            .pointerInput(Unit) { detectTapGestures(onDoubleTap = { onZoomChange(PhotoZoom::toggled) }) },
        contentAlignment = Alignment.Center,
    ) {
        Image(
            bitmap = image,
            contentDescription = stringResource(R.string.orders_edit_label_order_photos),
            modifier = Modifier
                .padding(LKSpacing.spacing8)
                .graphicsLayer {
                    scaleX = scale
                    scaleY = scale
                    translationX = offset.x
                    translationY = offset.y
                }.aspectRatio(image.width.toFloat() / image.height)
                .clip(LKShapes.md),
        )
    }
}

/**
 * 縮放的動畫；手勢進行中跟著手指，不播放動畫
 *
 * @param T 動畫的值
 * @param isTransformInProgress 手勢是否進行中
 * @return 要使用的動畫
 */
private fun <T> zoomAnimation(isTransformInProgress: Boolean): FiniteAnimationSpec<T> =
    if (isTransformInProgress) snap() else tween(ZOOM_ANIMATION_MILLIS)

/** 照片的檔案不在或已經毀損的說明，朗讀成一個元素 */
@Composable
private fun UnavailablePhoto() {
    BLCenteredContent(PaddingValues(LKSpacing.spacing8), Modifier.semantics(mergeDescendants = true) {}) {
        LKEmptyState(
            title = stringResource(R.string.common_ui_label_photo_unavailable),
            message = stringResource(R.string.common_ui_message_photo_file_unavailable),
            icon = BLIcons.PhotoMissing,
        )
    }
}

/** 可以看到照片的預覽；讀取要在互動預覽才會執行 */
@PreviewLightDark
@Composable
private fun PhotoViewerContentPreview() {
    LKTheme {
        PhotoViewerContent(count = 5, initialIndex = 1, load = { _, _ -> ImageBitmap(4, 3) }, onClose = {})
    }
}

/** 照片讀不到的預覽 */
@PreviewLightDark
@Composable
internal fun UnavailablePhotoPreview() {
    LKTheme {
        Box(Modifier.background(LKTheme.colors.bgCanvas)) { UnavailablePhoto() }
    }
}
