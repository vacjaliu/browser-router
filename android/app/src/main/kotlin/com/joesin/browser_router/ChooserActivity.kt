package com.joesin.browser_router

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.FlutterActivityLaunchConfigs.BackgroundMode
import io.flutter.embedding.engine.FlutterEngine

/**
 * Transparent Flutter activity that draws the "pick a browser" bottom sheet
 * on top of whatever app the link came from (WeChat, X, …).
 * Runs the `chooserMain` Dart entrypoint.
 */
class ChooserActivity : FlutterActivity() {
    private var router: RouterChannel? = null

    override fun getDartEntrypointFunctionName(): String = "chooserMain"

    override fun getBackgroundMode(): BackgroundMode = BackgroundMode.transparent

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        router = RouterChannel(this, flutterEngine, intent.getStringExtra(EXTRA_URL))
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        intent.getStringExtra(EXTRA_URL)?.let { router?.deliverUrl(it) }
    }

    companion object {
        const val EXTRA_URL = "url"
    }
}
