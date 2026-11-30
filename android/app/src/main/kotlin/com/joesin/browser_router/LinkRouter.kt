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
    fun tryRoute(url: String, allowSelf: Boolean): Boolean {
        if (!url.startsWith("http://", true) && !url.startsWith("https://", true)) return false
        val rule = store.match(url) ?: return false
        val target = rule.optString("browserId")
        if (target.isEmpty()) return false
        if (!allowSelf && target == RuleStore.SELF_BROWSER_ID) return false
        return resolver.isInstalled(target) && resolver.open(url, target)
    }

    /** Returns `true` if [url] matches a rule targeting the built-in resolver itself. */
    fun matchesSelfRule(url: String): Boolean {
        val rule = store.match(url) ?: return false
        return rule.optString("browserId") == RuleStore.SELF_BROWSER_ID
    }
}
