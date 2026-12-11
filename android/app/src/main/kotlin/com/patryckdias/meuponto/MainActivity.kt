package com.patryckdias.meuponto

import android.content.Intent
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    override fun getInitialRoute(): String? =
        if (intent.action == PunchWidgetProvider.OPEN_PUNCH) PunchWidgetProvider.PUNCH_ROUTE
        else super.getInitialRoute()

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.action == PunchWidgetProvider.OPEN_PUNCH) {
            flutterEngine?.navigationChannel?.pushRouteInformation(PunchWidgetProvider.PUNCH_ROUTE)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "meu_ponto/punch_widget")
            .setMethodCallHandler { call, result ->
                if (call.method != "publish") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                PunchWidgetProvider.publish(
                    applicationContext,
                    call.argument<String>("label"),
                    call.argument<String>("lastPunch"),
                    call.argument<Number>("validUntil")?.toLong() ?: 0L,
                )
                result.success(null)
            }
    }
}
