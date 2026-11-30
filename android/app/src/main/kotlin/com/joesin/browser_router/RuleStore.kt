package com.joesin.browser_router

import android.content.Context
import android.net.Uri
import org.json.JSONArray
import org.json.JSONObject

/**
 * Persists domain rules natively so that [RouterActivity] can route links
 * instantly, without spinning up the Flutter engine.
 *
 * Rule JSON: {"id": String, "pattern": String, "browserId": String, "enabled": Boolean}
 *
 * Pattern syntax (kept identical to the iOS implementation in RuleStore.swift):
 *   example.com            -> example.com and every subdomain (www.example.com, m.example.com…)
 *   *.example.com          -> same as above
 *   news.*.com             -> glob on the host, `*` matches any characters
 *   example.com/path       -> host rule + the URL path must start with /path
 * When several rules match, the longest (most specific) pattern wins.
 */
class RuleStore(context: Context) {
    private val prefs = context.applicationContext
        .getSharedPreferences("browser_router", Context.MODE_PRIVATE)

    fun rulesJson(): String = prefs.getString(KEY_RULES, "[]") ?: "[]"

    fun saveRulesJson(json: String) {
        JSONArray(json) // validate
        prefs.edit().putString(KEY_RULES, json).apply()
    }

    var autoPromptAfterResolve: Boolean
        get() = prefs.getBoolean(KEY_AUTO_PROMPT, true)
        set(value) {
            prefs.edit().putBoolean(KEY_AUTO_PROMPT, value).apply()
        }

    /** Optional real browser ID used when no domain rule matches. Null = show chooser. */
    var fallbackBrowserId: String?
        get() = prefs.getString(KEY_FALLBACK_BROWSER, null)?.takeIf { it.isNotBlank() && it != SELF_BROWSER_ID }
        set(value) {
            val clean = value?.takeIf { it.isNotBlank() && it != SELF_BROWSER_ID }
            prefs.edit().putString(KEY_FALLBACK_BROWSER, clean).apply()
        }

    fun rules(): List<JSONObject> {
        val arr = try { JSONArray(rulesJson()) } catch (_: Exception) { JSONArray() }
        return (0 until arr.length()).map { arr.getJSONObject(it) }
    }

    fun match(url: String): JSONObject? {
        val uri = Uri.parse(url)
        val host = uri.host?.lowercase() ?: return null
        val path = uri.encodedPath ?: "/"
        return rules()
            .filter { it.optBoolean("enabled", true) }
            .filter { matches(it.optString("pattern"), host, path) }
            .maxByOrNull { it.optString("pattern").length }
    }

    companion object {
        const val SELF_BROWSER_ID = "browser_router:self"
        private const val KEY_RULES = "rules"
        private const val KEY_AUTO_PROMPT = "auto_prompt_after_resolve"
        private const val KEY_FALLBACK_BROWSER = "fallback_browser_id"

        fun matches(rawPattern: String, host: String, path: String): Boolean {
            val pattern = rawPattern.trim().lowercase()
            if (pattern.isEmpty()) return false
            val slash = pattern.indexOf('/')
            val hostPat = if (slash >= 0) pattern.substring(0, slash) else pattern
            val pathPat = if (slash >= 0) pattern.substring(slash) else ""

            val hostOk = when {
                hostPat.startsWith("*.") && !hostPat.substring(2).contains('*') ->
                    domainMatch(hostPat.substring(2), host)
                hostPat.contains('*') -> globToRegex(hostPat).matches(host)
                else -> domainMatch(hostPat, host)
            }
            if (!hostOk) return false
            if (pathPat.isEmpty() || pathPat == "/") return true
            return path.lowercase().startsWith(pathPat)
        }

        private fun domainMatch(base: String, host: String) =
            host == base || host.endsWith(".$base")

        private fun globToRegex(glob: String): Regex =
            Regex(glob.split('*').joinToString(".*") { Regex.escape(it) })
    }
}
