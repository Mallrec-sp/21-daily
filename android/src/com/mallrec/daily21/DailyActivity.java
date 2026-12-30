// Author: Mallrec
package com.mallrec.daily21;

import android.os.Build;
import android.os.Bundle;
import android.view.View;
import android.view.Window;
import android.view.WindowInsets;
import androidx.core.view.WindowCompat;
import org.qtproject.qt.android.bindings.QtActivity;

public class DailyActivity extends QtActivity {
    @Override
    public void onCreate(Bundle state) {
        super.onCreate(state);
        if (Build.VERSION.SDK_INT >= 35) {
            // Android 15 强制内容延伸到系统栏下方。在 Qt 容器外处理系统栏和挖孔。
            View content = findViewById(android.R.id.content);
            content.setOnApplyWindowInsetsListener((view, insets) -> {
                int types = WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout();
                android.graphics.Insets safe = insets.getInsets(types);
                view.setPadding(safe.left, safe.top, safe.right, safe.bottom);
                // 只扣除已处理的间距，保留键盘等其他区域的信息。
                return insets.inset(safe.left, safe.top, safe.right, safe.bottom);
            });
            content.requestApplyInsets();
        }
    }

    @Override
    public void onWindowFocusChanged(boolean hasFocus) {
        super.onWindowFocusChanged(hasFocus);
        if (hasFocus) {
            Window window = getWindow();
            WindowCompat.getInsetsController(window, window.getDecorView())
                    .setAppearanceLightStatusBars(true);
        }
    }
}
