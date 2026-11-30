package com.joesin.browser_router

import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.URL

/**
 * Resolves short links and redirect chains (HTTP 301/302/303/307/308, HTML
 * `<meta http-equiv="refresh">`, and simple JS `location.replace` redirects)
 * over plain HTTP before falling back to a WebView.
 *
 * Calls [onHop] on every discovered URL so the caller can decide immediately:
 * - [HopAction.ROUTED]: target browser was launched -> stop immediately.
 * - [HopAction.STOP]: reached a real destination host -> stop immediately without
 *   fetching the destination page's HTML.
 * - [HopAction.CONTINUE]: still on a short-link/redirect host -> follow next hop.
 */
object RedirectResolver {
    private const val MAX_HOPS = 10
    private const val TIMEOUT_MS = 4000
    private const val MAX_HTML_BYTES = 24 * 1024
    private const val USER_AGENT =
        "Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36"

    private val META_REFRESH_REGEX = Regex(
        """<meta[^>]+http-equiv\s*=\s*["']?refresh["']?[^>]+content\s*=\s*["'][^"']*url\s*=\s*([^"'\s>]+)""",
        setOf(RegexOption.IGNORE_CASE),
    )
    private val META_REFRESH_REV_REGEX = Regex(
        """<meta[^>]+content\s*=\s*["'][^"']*url\s*=\s*([^"'\s>]+)[^>]+http-equiv\s*=\s*["']?refresh["']?""",
        setOf(RegexOption.IGNORE_CASE),
    )
    private val JS_LOCATION_REGEX = Regex(
        """(?:window\.)?location(?:\.href\s*=|\.replace\s*\()\s*["'](https?://[^"']+)["']""",
        setOf(RegexOption.IGNORE_CASE),
    )

    enum class HopAction { ROUTED, CONTINUE, STOP }

    data class Result(
        val finalUrl: String,
        val routedEarly: Boolean,
        val hopCount: Int,
        val error: String? = null,
    )

    fun resolve(initialUrl: String, onHop: (String) -> HopAction): Result {
        var current = initialUrl
        var hops = 0
        val visited = HashSet<String>().apply { add(initialUrl) }

        while (hops < MAX_HOPS) {
            val step = fetchStep(current)
            if (step.error != null) {
                return Result(current, routedEarly = false, hopCount = hops, error = step.error)
            }
            val next = step.nextUrl ?: break
            if (!next.startsWith("http://", true) && !next.startsWith("https://", true)) break
            if (!visited.add(next)) break

            current = next
            hops++
            when (onHop(current)) {
                HopAction.ROUTED -> return Result(current, routedEarly = true, hopCount = hops)
                HopAction.STOP -> return Result(current, routedEarly = false, hopCount = hops)
                HopAction.CONTINUE -> Unit
            }
        }
        return Result(current, routedEarly = false, hopCount = hops)
    }

    private data class Step(val nextUrl: String? = null, val error: String? = null)

    private fun fetchStep(urlStr: String): Step {
        var conn: HttpURLConnection? = null
        return try {
            val url = URL(urlStr)
            conn = (url.openConnection() as HttpURLConnection).apply {
                instanceFollowRedirects = false
                requestMethod = "GET"
                connectTimeout = TIMEOUT_MS
                readTimeout = TIMEOUT_MS
                setRequestProperty("User-Agent", USER_AGENT)
                setRequestProperty("Accept", "text/html,application/xhtml+xml,*/*;q=0.8")
                setRequestProperty("Connection", "close")
            }
            val code = conn.responseCode
            if (code in 300..399) {
                val location = conn.getHeaderField("Location")?.trim()
                if (!location.isNullOrEmpty()) {
                    return Step(nextUrl = URL(url, location).toString())
                }
                return Step()
            }
            if (code in 200..299) {
                val contentType = conn.contentType?.lowercase() ?: ""
                if (contentType.contains("text/html") || contentType.isEmpty()) {
                    val html = readSnippet(conn)
                    val extracted = extractHtmlRedirect(url, html)
                    if (extracted != null) return Step(nextUrl = extracted)
                }
            }
            Step()
        } catch (e: Exception) {
            Step(error = e.message ?: "network error")
        } finally {
            conn?.disconnect()
        }
    }

    private fun readSnippet(conn: HttpURLConnection): String {
        val stream = try {
            conn.inputStream
        } catch (_: Exception) {
            return ""
        }
        val sb = StringBuilder()
        BufferedReader(InputStreamReader(stream, Charsets.UTF_8)).use { reader ->
            val buf = CharArray(2048)
            var total = 0
            while (total < MAX_HTML_BYTES) {
                val n = reader.read(buf)
                if (n <= 0) break
                sb.append(buf, 0, n)
                total += n
            }
        }
        return sb.toString()
    }

    internal fun extractHtmlRedirect(base: URL, html: String): String? {
        if (html.isEmpty()) return null
        val raw = META_REFRESH_REGEX.find(html)?.groupValues?.getOrNull(1)
            ?: META_REFRESH_REV_REGEX.find(html)?.groupValues?.getOrNull(1)
            ?: JS_LOCATION_REGEX.find(html)?.groupValues?.getOrNull(1)
            ?: return null
        val unescaped = raw
            .replace("&amp;", "&")
            .replace("\\/", "/")
            .trim()
        return try {
            URL(base, unescaped).toString()
        } catch (_: Exception) {
            null
        }
    }
}
