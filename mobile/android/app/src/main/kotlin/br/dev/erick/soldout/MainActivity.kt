package br.dev.erick.soldout

import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.view.accessibility.AccessibilityManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val screenReader by lazy {
        ScreenReaderStream(getSystemService(AccessibilityManager::class.java))
    }

    /**
     * From Android 15 on, a window of a light color gets dark buttons at the bottom whatever the app asks for, unless it
     * has said the color of their bar. The color changes nothing anymore, and so Flutter does not say it.
     */
    override fun onCreate(savedInstanceState: Bundle?) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.VANILLA_ICE_CREAM) {
            @Suppress("DEPRECATION")
            window.navigationBarColor = Color.TRANSPARENT
        }
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        EventChannel(messenger, "br.dev.erick.soldout/screen_reader").setStreamHandler(screenReader)
        MethodChannel(messenger, "br.dev.erick.soldout/phone").setMethodCallHandler(PhoneCalls(this))
    }

    /** Dart goes away with the engine, with no time to say that it does not listen anymore. */
    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        screenReader.stop()
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
