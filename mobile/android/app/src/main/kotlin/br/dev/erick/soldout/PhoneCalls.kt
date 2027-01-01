package br.dev.erick.soldout

import android.app.Activity
import android.content.Intent
import android.media.AudioAttributes
import android.net.Uri
import android.os.Vibrator
import android.provider.Settings
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** What the app asks of Android itself. */
class PhoneCalls(private val activity: Activity) : MethodChannel.MethodCallHandler {
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "openSettings" -> openSettings()
            "vibrate" -> vibrate(times = call.arguments as Int)
            else -> return result.notImplemented()
        }
        result.success(null)
    }

    /** The page of this app, where the person says what it may use. */
    private fun openSettings() = activity.startActivity(
        Intent(
            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            Uri.fromParts("package", activity.packageName, null),
        ),
    )

    /**
     * What Flutter has is the touch of a key: weak, and off together with the one of the keyboard. Android takes any short
     * vibration for one of those, unless it is told what it is for. This one is to be felt like an alarm.
     */
    @Suppress("DEPRECATION") // The one that came after is only from Android 13 on
    private fun vibrate(times: Int) {
        // Quiet, shaking, quiet, shaking…
        val pattern = LongArray(times * 2) { if (it == 0) 0 else SHAKE_MILLIS }
        activity.getSystemService(Vibrator::class.java).vibrate(pattern, ONLY_ONCE, AS_ALARM)
    }

    private companion object {
        const val SHAKE_MILLIS = 180L
        const val ONLY_ONCE = -1
        val AS_ALARM: AudioAttributes = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build()
    }
}
