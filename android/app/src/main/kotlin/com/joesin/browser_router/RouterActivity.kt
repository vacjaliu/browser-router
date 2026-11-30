package com.joesin.browser_router

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.widget.Toast

/**
 * Invisible entry point registered as the http/https handler (i.e. the "browser").
 *
 * 1. If a domain rule matches and the target browser is installed, the link is
 *    forwarded immediately – no Flutter engine is started, so it feels instant.
 * 2. Otherwise the Flutter chooser sheet ([ChooserActivity]) is shown.
 */
class RouterActivity : Activity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        route(intent)
        finish()
        overridePendingTransition(0, 0)
    }

    private fun route(intent: Intent?) {
        val url = extractUrl(intent)
        if (url == null) {
            Toast.makeText(this, R.string.no_link_found, Toast.LENGTH_SHORT).show()
            return
        }

        if (LinkRouter(this).tryRoute(url, allowSelf = true, useFallback = true)) return

        startActivity(
            Intent(this, ChooserActivity::class.java)
                .putExtra(ChooserActivity.EXTRA_URL, url)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        )
    }

    companion object {
        private val URL_REGEX = Regex("""https?://[^\s<>"'，。、）】]+""", RegexOption.IGNORE_CASE)

        fun extractUrl(intent: Intent?): String? {
            intent ?: return null
            return when (intent.action) {
                Intent.ACTION_VIEW -> intent.dataString
                Intent.ACTION_SEND -> {
                    val text = intent.getStringExtra(Intent.EXTRA_TEXT) ?: return null
                    URL_REGEX.find(text)?.value
                }
                else -> null
            }?.takeIf { it.startsWith("http://", true) || it.startsWith("https://", true) }
        }
    }
}
