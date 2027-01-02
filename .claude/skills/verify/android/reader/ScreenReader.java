package com.leoho.buyledger.verify;

import android.app.Activity;
import android.app.Instrumentation;
import android.app.UiAutomation;
import android.graphics.Rect;
import android.os.Bundle;
import android.util.Base64;
import android.view.accessibility.AccessibilityNodeInfo;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.TimeoutException;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

/**
 * 讀取目前畫面的無障礙內容，或取代輸入中欄位的文字，由驗證流程的 android.py 執行
 *
 * <p>系統的 uiautomator dump 不列出狀態說明，而訂單與統計卡的金額只放在那裡。它是獨立的小 App，所以執行時
 * 不影響 BuyLedger 的行程；以 Java 撰寫，不用 Gradle 就能編譯
 */
public final class ScreenReader extends Instrumentation {

    /** 要填入欄位的文字；沒有時只讀取畫面 */
    private String replacement;

    @Override
    public void onCreate(Bundle arguments) {
        super.onCreate(arguments);
        String encoded = arguments.getString("text");
        if (encoded != null) {
            replacement = new String(Base64.decode(encoded, Base64.NO_WRAP), StandardCharsets.UTF_8);
        }
        start();
    }

    @Override
    public void onStart() {
        Bundle result = new Bundle();
        try {
            result.putString("screen", Base64.encodeToString(run().getBytes(StandardCharsets.UTF_8), Base64.NO_WRAP));
        } catch (JSONException | IllegalStateException error) {
            result.putString("problem", error.getMessage());
        }
        finish(Activity.RESULT_OK, result);
    }

    private String run() throws JSONException {
        UiAutomation automation = getUiAutomation();
        try {
            automation.waitForIdle(300, 5_000);
        } catch (TimeoutException ignored) {
            // 有持續動畫的畫面不會靜止，直接讀取目前的內容
        }
        AccessibilityNodeInfo root = automation.getRootInActiveWindow();
        if (root == null) {
            throw new IllegalStateException("目前沒有可以讀取的畫面");
        }
        if (replacement != null) {
            AccessibilityNodeInfo field = root.findFocus(AccessibilityNodeInfo.FOCUS_INPUT);
            Bundle arguments = new Bundle();
            arguments.putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, replacement);
            if (field == null || !field.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, arguments)) {
                throw new IllegalStateException("沒有輸入中的欄位，先點選它");
            }
        }
        JSONArray nodes = new JSONArray();
        collect(root, nodes);
        return nodes.toString();
    }

    /** 由上而下加入看得到的元素 */
    private void collect(AccessibilityNodeInfo node, JSONArray nodes) throws JSONException {
        if (!node.isVisibleToUser()) {
            return;
        }
        Rect bounds = new Rect();
        node.getBoundsInScreen(bounds);
        nodes.put(new JSONObject()
                .put("kind", text(node.getClassName()))
                .put("text", text(node.getText()))
                .put("description", text(node.getContentDescription()))
                .put("state", text(node.getStateDescription()))
                .put("error", text(node.getError()))
                .put("clickable", node.isClickable())
                .put("scrollable", node.isScrollable())
                .put("checked", node.isChecked())
                .put("selected", node.isSelected())
                .put("focused", node.isFocused())
                .put("disabled", !node.isEnabled())
                .put("bounds", new JSONArray(new int[] {bounds.left, bounds.top, bounds.right, bounds.bottom})));
        for (int index = 0; index < node.getChildCount(); index++) {
            AccessibilityNodeInfo child = node.getChild(index);
            if (child != null) {
                collect(child, nodes);
            }
        }
    }

    private static String text(CharSequence value) {
        return value == null ? "" : value.toString();
    }
}
