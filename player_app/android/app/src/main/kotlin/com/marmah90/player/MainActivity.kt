package com.marmah90.player

import android.os.Build
import android.os.Bundle
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // The Flutter view has to share the window's bounds, so the mark it draws lands on the
        // same pixel the system splash used for the same artwork.
        WindowCompat.setDecorFitsSystemWindows(window, false)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            // Android 12+ cross-fades the system splash out over about half a second. Our first
            // Flutter frame is the same ink field with the same mark in the same place, so the
            // fade only makes the mark double and dissolve. Remove it at once instead.
            splashScreen.setOnExitAnimationListener { it.remove() }
        }

        super.onCreate(savedInstanceState)
    }
}
