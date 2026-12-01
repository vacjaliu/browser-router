package com.joesin.browser_router

import android.annotation.SuppressLint
import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Color
import android.net.Uri
import android.os.Bundle
import android.text.TextUtils
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import java.util.concurrent.Executors

/**
 * Built-in redirect resolver & lazy fallback WebView browser.
 *
 * Performance design:
 * - Does NOT instantiate Android's heavy Chromium [WebView] upfront.
 * - Immediately probes HTTP 301/302 (and meta-refresh) redirects via [RedirectResolver].
 * - As soon as a hop leaves the short-link host:
 *   - If it matches an external browser rule -> launches it immediately and closes.
 *   - If it matches another "self" rule (chained shorteners) -> keeps following.
 *   - Otherwise -> stops immediately (without fetching the destination HTML!) and
 *     opens [ChooserActivity] with the resolved destination URL.
 * - Only instantiates [WebView] if HTTP probing yielded no redirect or auto-prompt is off.
 */
class ResolveBrowserActivity : Activity() {
    private lateinit var contentContainer: FrameLayout
    private lateinit var urlLabel: TextView
    private lateinit var progressBar: ProgressBar
    private lateinit var store: RuleStore
    private lateinit var router: LinkRouter

    private var webView: WebView? = null
    private var currentUrl: String? = null
    private val executor = Executors.newSingleThreadExecutor()
    private var initialHost: String? = null
    @Volatile private var hasRouted = false
    private var hasPrompted = false
    private var destroyed = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Never re-trigger a redirect if the system relaunches this task from Recents.
        if ((intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) {
            finishAndClean()
            return
        }
        store = RuleStore(this)
        router = LinkRouter(store, BrowserResolver(this))

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.WHITE)
            setOnApplyWindowInsetsListener { v, insets ->
                @Suppress("DEPRECATION")
                v.setPadding(
                    insets.systemWindowInsetLeft,
                    insets.systemWindowInsetTop,
                    insets.systemWindowInsetRight,
                    insets.systemWindowInsetBottom,
                )
                insets
            }
        }

        val topBar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            val padH = dp(12)
            val padV = dp(8)
            setPadding(padH, padV, padH, padV)
            setBackgroundColor(0xFFF5F7FA.toInt())
        }

        urlLabel = TextView(this).apply {
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            setTextColor(0xFF0F172A.toInt())
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
            text = "正在解析跳转链接…"
        }
        topBar.addView(urlLabel, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f))

        val chooseBtn = Button(this, null, android.R.attr.borderlessButtonStyle).apply {
            text = "选浏览器"
            isAllCaps = false
            setTextColor(0xFF2563EB.toInt())
            setOnClickListener {
                val target = webView?.url ?: currentUrl ?: intent.getStringExtra(EXTRA_URL)
                if (!target.isNullOrBlank()) openChooser(target)
            }
        }
        topBar.addView(chooseBtn)

        val closeBtn = Button(this, null, android.R.attr.borderlessButtonStyle).apply {
            text = "关闭"
            isAllCaps = false
            setTextColor(0xFF64748B.toInt())
            setOnClickListener { finishAndClean() }
        }
        topBar.addView(closeBtn)

        progressBar = ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal).apply {
            max = 100
            isIndeterminate = true
        }

        contentContainer = FrameLayout(this)

        root.addView(topBar, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        ))
        root.addView(progressBar, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            dp(3),
        ))
        root.addView(contentContainer, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            0,
            1f,
        ))
        setContentView(root)

        startResolve(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        startResolve(intent)
    }

    private fun startResolve(intent: Intent) {
        if ((intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) {
            finishAndClean()
            return
        }
        val url = intent.getStringExtra(EXTRA_URL)
        // Consume the extra immediately so a future restoration cannot replay it.
        intent.removeExtra(EXTRA_URL)
        if (url.isNullOrBlank()) {
            finishAndClean()
            return
        }
        hasRouted = false
        hasPrompted = false
        currentUrl = url
        initialHost = normalizeHost(Uri.parse(url).host)
        urlLabel.text = "正在解析 ${initialHost ?: url}…"
        progressBar.visibility = View.VISIBLE
        progressBar.isIndeterminate = true

        executor.execute {
            val result = RedirectResolver.resolve(url) { hopUrl ->
                if (destroyed) return@resolve RedirectResolver.HopAction.STOP
                currentUrl = hopUrl
                runOnUiThread { if (!destroyed) updateUrlLabel(hopUrl) }

                if (router.tryRoute(hopUrl, allowSelf = false)) {
                    hasRouted = true
                    runOnUiThread { if (!destroyed) finishAndClean() }
                    return@resolve RedirectResolver.HopAction.ROUTED
                }
                // Only keep chasing redirects while still on the initial host or another "self" rule.
                val hopHost = normalizeHost(Uri.parse(hopUrl).host)
                val stayInResolver = hopHost == initialHost || router.matchesSelfRule(hopUrl)
                if (stayInResolver) {
                    RedirectResolver.HopAction.CONTINUE
                } else {
                    RedirectResolver.HopAction.STOP
                }
            }
            if (destroyed || result.routedEarly || hasRouted) return@execute

            runOnUiThread {
                if (destroyed || hasRouted) return@runOnUiThread
                val finalUrl = result.finalUrl
                currentUrl = finalUrl
                updateUrlLabel(finalUrl)
                if (tryRouteOnUi(finalUrl)) return@runOnUiThread

                val finalHost = normalizeHost(Uri.parse(finalUrl).host)
                val redirected = result.hopCount > 0 && finalHost != null && finalHost != initialHost
                if (redirected) {
                    if (router.tryRouteFallback(finalUrl)) {
                        hasRouted = true
                        finishAndClean()
                        return@runOnUiThread
                    }
                    if (store.autoPromptAfterResolve && !hasPrompted) {
                        hasPrompted = true
                        openChooser(finalUrl)
                        finishAndClean()
                        return@runOnUiThread
                    }
                }

                // Fallback: lazily create WebView for JS-only redirects or in-app browsing.
                progressBar.isIndeterminate = false
                ensureWebView().loadUrl(finalUrl)
            }
        }
    }

    @SuppressLint("SetJavaScriptEnabled")
    private fun ensureWebView(): WebView {
        webView?.let { return it }
        val wv = WebView(this).apply {
            settings.javaScriptEnabled = true
            settings.domStorageEnabled = true
            settings.loadsImagesAutomatically = true
            settings.useWideViewPort = true
            settings.loadWithOverviewMode = true
            webChromeClient = object : WebChromeClient() {
                override fun onProgressChanged(view: WebView?, newProgress: Int) {
                    progressBar.isIndeterminate = false
                    progressBar.progress = newProgress
                    progressBar.visibility = if (newProgress >= 100) View.GONE else View.VISIBLE
                }
            }
            webViewClient = object : WebViewClient() {
                override fun shouldOverrideUrlLoading(
                    view: WebView?,
                    request: WebResourceRequest?,
                ): Boolean {
                    val uri = request?.url ?: return false
                    return handleNavigation(uri)
                }

                @Deprecated("Deprecated in Java")
                override fun shouldOverrideUrlLoading(view: WebView?, url: String?): Boolean {
                    val uri = url?.let { Uri.parse(it) } ?: return false
                    return handleNavigation(uri)
                }

                override fun onPageStarted(view: WebView?, url: String?, favicon: Bitmap?) {
                    if (url != null) {
                        currentUrl = url
                        updateUrlLabel(url)
                        tryRouteOnUi(url)
                    }
                }

                override fun doUpdateVisitedHistory(view: WebView?, url: String?, isReload: Boolean) {
                    if (url != null) {
                        currentUrl = url
                        updateUrlLabel(url)
                        tryRouteOnUi(url)
                    }
                }

                override fun onPageFinished(view: WebView?, url: String?) {
                    progressBar.visibility = View.GONE
                    val finalUrl = url ?: view?.url ?: return
                    currentUrl = finalUrl
                    updateUrlLabel(finalUrl)
                    if (tryRouteOnUi(finalUrl)) return
                    maybeAutoPrompt(finalUrl)
                }
            }
        }
        contentContainer.addView(
            wv,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT,
            ),
        )
        webView = wv
        return wv
    }

    private fun handleNavigation(uri: Uri): Boolean {
        val scheme = uri.scheme?.lowercase() ?: return false
        val url = uri.toString()
        if (scheme == "http" || scheme == "https") {
            currentUrl = url
            updateUrlLabel(url)
            return tryRouteOnUi(url)
        }
        if (scheme == "intent") {
            val fallback = try {
                Intent.parseUri(url, Intent.URI_INTENT_SCHEME).getStringExtra("browser_fallback_url")
            } catch (_: Exception) {
                null
            }
            if (!fallback.isNullOrBlank() &&
                (fallback.startsWith("http://", true) || fallback.startsWith("https://", true))
            ) {
                if (!tryRouteOnUi(fallback)) {
                    ensureWebView().loadUrl(fallback)
                }
            }
            return true
        }
        return true
    }

    private fun tryRouteOnUi(url: String): Boolean {
        if (hasRouted) return true
        if (router.tryRoute(url, allowSelf = false)) {
            hasRouted = true
            finishAndClean()
            return true
        }
        return false
    }

    private fun maybeAutoPrompt(url: String) {
        if (hasRouted || hasPrompted) return
        if (!url.startsWith("http://", true) && !url.startsWith("https://", true)) return
        val currentHost = normalizeHost(Uri.parse(url).host) ?: return
        if (initialHost != null && currentHost != initialHost) {
            if (router.tryRouteFallback(url)) {
                hasRouted = true
                finishAndClean()
                return
            }
            if (store.autoPromptAfterResolve) {
                hasPrompted = true
                openChooser(url)
                finishAndClean()
            }
        }
    }

    /** Clears WebView state & intent payload and removes this resolver task from Recents. */
    private fun finishAndClean() {
        intent?.removeExtra(EXTRA_URL)
        currentUrl = null
        webView?.apply {
            stopLoading()
            loadUrl("about:blank")
            clearHistory()
        }
        finishAndRemoveTask()
    }

    private fun openChooser(url: String) {
        startActivity(
            Intent(this, ChooserActivity::class.java)
                .putExtra(ChooserActivity.EXTRA_URL, url)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        )
    }

    private fun updateUrlLabel(url: String) {
        val host = Uri.parse(url).host
        urlLabel.text = if (!host.isNullOrBlank()) "$host  ·  $url" else url
    }

    private fun normalizeHost(host: String?): String? =
        host?.lowercase()?.removePrefix("www.")?.takeIf { it.isNotEmpty() }

    private fun dp(v: Int): Int = (v * resources.displayMetrics.density).toInt()

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        val wv = webView
        if (wv != null && wv.canGoBack()) {
            wv.goBack()
        } else {
            @Suppress("DEPRECATION")
            super.onBackPressed()
        }
    }

    override fun onDestroy() {
        destroyed = true
        executor.shutdownNow()
        webView?.stopLoading()
        webView?.destroy()
        webView = null
        super.onDestroy()
    }

    companion object {
        const val EXTRA_URL = "url"
    }
}
