package app.sundial.school_app

import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.view.View
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity

/**
 * The app draws behind the navigation bar and says whether its buttons should
 * be light or dark. Flutter leaves two cases open.
 */
class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= 26) {
            // At the first key on a real keyboard, Android would draw a line
            // around the whole app. The app itself shows what is selected.
            findViewById<View>(FLUTTER_VIEW_ID)?.defaultFocusHighlightEnabled = false
        }
        if (Build.VERSION.SDK_INT >= 35) {
            // From Android 15 on, a phone in its light look keeps the buttons
            // dark, even over a dark page, until the bar is given a colour.
            @Suppress("DEPRECATION")
            window.navigationBarColor = Color.TRANSPARENT
        }
    }

    override fun onPostResume() {
        super.onPostResume()
        if (Build.VERSION.SDK_INT in 26..28) {
            // Flutter draws behind the bar from Android 10 on. On Android 8 and
            // 9 the bar would stay white under a dark page.
            WindowCompat.setDecorFitsSystemWindows(window, false)
        }
    }
}
