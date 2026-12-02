package app.fulcrum.gym

import android.os.Build
import android.os.Bundle
import android.view.View
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    // Flutter draws its own focus; this hides Android's frame around the whole screen.
    override fun onPostCreate(savedInstanceState: Bundle?) {
        super.onPostCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= 26) findViewById<View>(FLUTTER_VIEW_ID)?.defaultFocusHighlightEnabled = false
    }
}
