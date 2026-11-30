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
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView

/**
 * Built-in browser used to resolve redirect / short-link pages (e.g. t.co, bit.ly, etc.).
 *
 * As the page navigates (HTTP 301/302, HTML meta refresh, or JS location redirects),
 * every new URL is checked against [RuleStore]:
 * - If a rule matches a target browser other than [RuleStore.SELF_BROWSER_ID], it
 *   immediately launches that browser and closes this activity.
 * - If the page finishes loading on a different host without matching any rule and
 *   [RuleStore.autoPromptAfterResolve] is enabled, it opens [ChooserActivity] with
 *   the resolved final URL so the user can pick a browser (and optionally save a rule).
 */
class ResolveBrowserActivity : Activity() {
    private lateinit var webView: WebView
    private lateinit var urlLabel: TextView
    private lateinit var progressBar: ProgressBar
    private lateinit var store: RuleStore
    private lateinit var router: LinkRouter

    private var initialHost: String? = null
    private var hasRouted = false
    private var hasPrompted = false

    @SuppressLint("SetJavaScriptEnabled")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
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
            setBackgroundColor(0xFFF5F6FA.toInt())
        }

        urlLabel = TextView(this).apply {
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            setTextColor(0xFF1F2328.toInt())
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
            text = "正在解析链接…"
        }
        topBar.addView(urlLabel, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f))

        val chooseBtn = Button(this, null, android.R.attr.borderlessButtonStyle).apply {
            text = "选浏览器"
            isAllCaps = false
            setTextColor(0xFF3D5AFE.toInt())
            setOnClickListener {
                val current = webView.url ?: intent.getStringExtra(EXTRA_URL)
                if (!current.isNullOrBlank()) openChooser(current)
            }
        }
        topBar.addView(chooseBtn)

        val closeBtn = Button(this, null, android.R.attr.borderlessButtonStyle).apply {
            text = "关闭"
            isAllCaps = false
            setTextColor(0xFF57606A.toInt())
            setOnClickListener { finish() }
        }
        topBar.addView(closeBtn)

        progressBar = ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal).apply {
            max = 100
            progress = 0
        }

        webView = WebView(this).apply {
            settings.javaScriptEnabled = true
            settings.domStorageEnabled = true
            settings.loadsImagesAutomatically = true
            settings.useWideViewPort = true
            settings.loadWithOverviewMode = true
            webChromeClient = object : WebChromeClient() {
                override fun onProgressChanged(view: WebView?, newProgress: Int) {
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
                        updateUrlLabel(url)
                        tryRoute(url)
                    }
                }

                override fun doUpdateVisitedHistory(view: WebView?, url: String?, isReload: Boolean) {
                    if (url != null) {
                        updateUrlLabel(url)
                        tryRoute(url)
                    }
                }

                override fun onPageFinished(view: WebView?, url: String?) {
                    progressBar.visibility = View.GONE
                    val finalUrl = url ?: view?.url ?: return
                    updateUrlLabel(finalUrl)
                    if (tryRoute(finalUrl)) return
                    maybeAutoPrompt(finalUrl)
                }
            }
        }

        root.addView(topBar, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        ))
        root.addView(progressBar, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            dp(3),
        ))
        root.addView(webView, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            0,
            1f,
        ))
        setContentView(root)

        loadInitial(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        loadInitial(intent)
    }

    private fun loadInitial(intent: Intent) {
        val url = intent.getStringExtra(EXTRA_URL)
        if (url.isNullOrBlank()) {
            finish()
            return
        }
        hasRouted = false
        hasPrompted = false
        initialHost = normalizeHost(Uri.parse(url).host)
        updateUrlLabel(url)
        webView.loadUrl(url)
    }

    private fun handleNavigation(uri: Uri): Boolean {
        val scheme = uri.scheme?.lowercase() ?: return false
        val url = uri.toString()
        if (scheme == "http" || scheme == "https") {
            updateUrlLabel(url)
            return tryRoute(url)
        }
        // Handle Android intent:// URIs gracefully by inspecting their fallback URL.
        if (scheme == "intent") {
            val fallback = try {
                Intent.parseUri(url, Intent.URI_INTENT_SCHEME).getStringExtra("browser_fallback_url")
            } catch (_: Exception) {
                null
            }
            if (!fallback.isNullOrBlank() &&
                (fallback.startsWith("http://", true) || fallback.startsWith("https://", true))
            ) {
                if (!tryRoute(fallback)) {
                    webView.loadUrl(fallback)
                }
            }
            return true
        }
        // Swallow unknown custom schemes so WebView doesn't replace the page with ERR_UNKNOWN_URL_SCHEME.
        return true
    }

    private fun tryRoute(url: String): Boolean {
        if (hasRouted) return true
        if (router.tryRoute(url, allowSelf = false)) {
            hasRouted = true
            webView.stopLoading()
            finish()
            return true
        }
        return false
    }

    private fun maybeAutoPrompt(url: String) {
        if (hasRouted || hasPrompted || !store.autoPromptAfterResolve) return
        if (!url.startsWith("http://", true) && !url.startsWith("https://", true)) return
        val currentHost = normalizeHost(Uri.parse(url).host) ?: return
        if (initialHost != null && currentHost != initialHost) {
            hasPrompted = true
            openChooser(url)
        }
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
        if (::webView.isInitialized && webView.canGoBack()) {
            webView.goBack()
        } else {
            @Suppress("DEPRECATION")
            super.onBackPressed()
        }
    }

    override fun onDestroy() {
        if (::webView.isInitialized) {
            webView.stopLoading()
            webView.destroy()
        }
        super.onDestroy()
    }

    companion object {
        const val EXTRA_URL = "url"
    }
}
