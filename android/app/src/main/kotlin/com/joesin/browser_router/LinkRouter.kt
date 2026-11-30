package com.joesin.browser_router

import android.content.Context

/**
 * Pure routing decision helper shared by [RouterActivity] and [ResolveBrowserActivity].
 * Decouples rule evaluation & target launch from Activity lifecycle / WebView rendering.
 */
class LinkRouter(
    private val store: RuleStore,
    private val resolver: BrowserResolver,
) {
    constructor(context: Context) : this(RuleStore(context), BrowserResolver(context))

    /**
     * Attempts to route [url] according to saved rules.
     *
     * @param allowSelf whether rules targeting [RuleStore.SELF_BROWSER_ID] may be executed.
     *                  Set to `false` inside [ResolveBrowserActivity] to prevent self-loops.
     * @return `true` if a matching browser was launched.
     */
    fun tryRoute(url: String, allowSelf: Boolean, useFallback: Boolean = false): Boolean {
        if (!url.startsWith("http://", true) && !url.startsWith("https://", true)) return false
        val rule = store.match(url)
        if (rule != null) {
            val target = rule.optString("browserId")
            if (target.isNotEmpty() && (allowSelf || target != RuleStore.SELF_BROWSER_ID)) {
                if (resolver.isInstalled(target) && resolver.open(url, target)) return true
            }
            return false
        }
        return if (useFallback) tryRouteFallback(url) else false
    }

    /** Launches the configured fallback real browser (if any and installed). */
    fun tryRouteFallback(url: String): Boolean {
        if (!url.startsWith("http://", true) && !url.startsWith("https://", true)) return false
        val fallback = store.fallbackBrowserId ?: return false
        return resolver.isInstalled(fallback) && resolver.open(url, fallback)
    }

    /** Returns `true` if [url] matches a rule targeting the built-in resolver itself. */
    fun matchesSelfRule(url: String): Boolean {
        val rule = store.match(url) ?: return false
        return rule.optString("browserId") == RuleStore.SELF_BROWSER_ID
    }
}
