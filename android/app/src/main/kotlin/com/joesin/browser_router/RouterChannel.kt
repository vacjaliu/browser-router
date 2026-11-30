package com.joesin.browser_router

import android.app.Activity
import android.app.role.RoleManager
import android.content.Intent
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Bridge between Dart (lib/src/platform.dart) and the Android side.
 * One instance per Flutter activity.
 */
class RouterChannel(
    private val activity: Activity,
    engine: FlutterEngine,
    /** URL waiting to be shown in the chooser (only for [ChooserActivity]). */
    var pendingUrl: String?,
) : MethodChannel.MethodCallHandler {

    private val channel = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
    private val store = RuleStore(activity)
    private val resolver = BrowserResolver(activity)

    init {
        channel.setMethodCallHandler(this)
    }

    /** Pushes a new URL to Dart while the chooser is already on screen. */
    fun deliverUrl(url: String) {
        pendingUrl = url
        channel.invokeMethod("onUrl", url)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "getPlatformInfo" -> result.success(
                    mapOf(
                        "platform" to "android",
                        "isDefaultBrowser" to (resolver.defaultBrowserPackage() == activity.packageName),
                        "supportsCustomBrowsers" to false,
                    )
                )
                "getPendingUrl" -> result.success(pendingUrl)
                "getBrowsers" -> result.success(resolver.list(call.argument<String>("url")))
                "getRules" -> result.success(store.rulesJson())
                "saveRules" -> {
                    store.saveRulesJson(call.argument<String>("json") ?: "[]")
                    result.success(true)
                }
                "matchRule" -> result.success(store.match(call.argument<String>("url") ?: "")?.toString())
                "openUrl" -> {
                    val url = call.argument<String>("url")!!
                    val id = call.argument<String>("browserId")!!
                    result.success(resolver.open(url, id))
                }
                // Custom (URL-scheme) browsers are an iOS-only concept; Android detects everything.
                "getCustomBrowsers" -> result.success("[]")
                "saveCustomBrowsers" -> result.success(true)
                "getAutoPromptAfterResolve" -> result.success(store.autoPromptAfterResolve)
                "setAutoPromptAfterResolve" -> {
                    store.autoPromptAfterResolve = call.argument<Boolean>("value") ?: true
                    result.success(true)
                }
                "getFallbackBrowserId" -> result.success(store.fallbackBrowserId)
                "setFallbackBrowserId" -> {
                    store.fallbackBrowserId = call.argument<String>("browserId")
                    result.success(true)
                }
                "openDefaultBrowserSettings" -> {
                    openDefaultBrowserSettings(); result.success(true)
                }
                "close" -> {
                    activity.finish()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("router_error", e.message, null)
        }
    }

    private fun openDefaultBrowserSettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val rm = activity.getSystemService(RoleManager::class.java)
            if (rm != null && rm.isRoleAvailable(RoleManager.ROLE_BROWSER) && !rm.isRoleHeld(RoleManager.ROLE_BROWSER)) {
                try {
                    activity.startActivityForResult(rm.createRequestRoleIntent(RoleManager.ROLE_BROWSER), 4201)
                    return
                } catch (_: Exception) { /* fall through */ }
            }
        }
        try {
            activity.startActivity(Intent(Settings.ACTION_MANAGE_DEFAULT_APPS_SETTINGS))
        } catch (_: Exception) {
            activity.startActivity(Intent(Settings.ACTION_SETTINGS))
        }
    }

    companion object {
        const val CHANNEL = "browser_router/core"
    }
}
