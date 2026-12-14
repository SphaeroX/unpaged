package io.github.sphaerox.unpaged

import android.content.Context
import android.media.AudioAttributes
import android.os.Build
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Vibrates once, e.g. shortly before a speed-reading break ends
 * (see lib/core/platform/vibration_channel.dart). A real vibration with
 * alarm usage, so neither the setting for touch feedback nor silent mode
 * swallows it. Needs the install-time permission VIBRATE.
 */
class Vibration(private val context: Context) : MethodChannel.MethodCallHandler {

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "vibrate") {
            result.notImplemented()
            return
        }
        val ms = (call.argument<Int>("ms") ?: 400).toLong().coerceIn(1, 2000)
        val vibrator = vibrator()
        if (vibrator == null || !vibrator.hasVibrator()) {
            result.error("no_vibrator", "This device cannot vibrate", null)
            return
        }
        vibrate(vibrator, ms)
        result.success(null)
    }

    @Suppress("DEPRECATION")
    private fun vibrator(): Vibrator? =
        if (Build.VERSION.SDK_INT >= 31) {
            (context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)
                ?.defaultVibrator
        } else {
            context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }

    @Suppress("DEPRECATION")
    private fun vibrate(vibrator: Vibrator, ms: Long) {
        when {
            Build.VERSION.SDK_INT >= 33 -> vibrator.vibrate(
                VibrationEffect.createOneShot(ms, VibrationEffect.DEFAULT_AMPLITUDE),
                VibrationAttributes.createForUsage(VibrationAttributes.USAGE_ALARM),
            )
            Build.VERSION.SDK_INT >= 26 -> vibrator.vibrate(
                VibrationEffect.createOneShot(ms, VibrationEffect.DEFAULT_AMPLITUDE),
                AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build(),
            )
            else -> vibrator.vibrate(
                longArrayOf(0, ms),
                -1,
                AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build(),
            )
        }
    }

    companion object {
        const val CHANNEL = "io.github.sphaerox.unpaged/vibration"
    }
}
