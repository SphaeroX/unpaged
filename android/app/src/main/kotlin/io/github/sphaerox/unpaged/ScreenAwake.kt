package io.github.sphaerox.unpaged

import android.app.Activity
import android.view.WindowManager
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Keeps the screen on while speed reading plays
 * (see lib/core/platform/screen_awake_channel.dart). Uses the window flag
 * FLAG_KEEP_SCREEN_ON, which needs no permission and ends with the activity.
 */
class ScreenAwake(private val activity: Activity) : MethodChannel.MethodCallHandler {

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "keepOn") {
            result.notImplemented()
            return
        }
        val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
        if (call.argument<Boolean>("on") == true) {
            activity.window.addFlags(flag)
        } else {
            activity.window.clearFlags(flag)
        }
        result.success(null)
    }

    companion object {
        const val CHANNEL = "io.github.sphaerox.unpaged/screen_awake"
    }
}
