package br.dev.erick.soldout

import android.view.accessibility.AccessibilityManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val screenReader by lazy {
        ScreenReaderStream(getSystemService(AccessibilityManager::class.java))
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
