p = 'apps/android/app/src/main/kotlin/com/leoho/buyledger/ui/orders/merge/OrderMergePhotoGrid.kt'
s = open(p, encoding='utf-8').read()
a = 'Modifier.alpha(LKOpacity.opacityDisabled)'
assert s.count(a) == 1
s = s.replace(a, '''Modifier.drawWithContent {
                            drawContent()
                            drawRect(colors.bgCanvas.copy(alpha = 1f - LKOpacity.opacityDisabled))
                        }''').replace('import androidx.compose.ui.draw.alpha\n', '').replace('import androidx.compose.ui.draw.clip\n', 'import androidx.compose.ui.draw.clip\nimport androidx.compose.ui.draw.drawWithContent\n')
open(p, 'w', encoding='utf-8').write(s)
