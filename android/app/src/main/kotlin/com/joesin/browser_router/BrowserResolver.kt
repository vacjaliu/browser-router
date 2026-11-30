package com.joesin.browser_router

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ResolveInfo
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import android.net.Uri
import android.os.Build
import java.io.ByteArrayOutputStream

/** Finds installed browsers / link handlers and launches URLs in a specific one. */
class BrowserResolver(context: Context) {
    private val ctx = context.applicationContext
    private val pm: PackageManager = ctx.packageManager

    /**
     * Returns every installed browser (apps that can open an arbitrary https URL),
     * followed by non-browser apps that claim this particular [url] (e.g. the X app for x.com).
     */
    fun list(url: String?): List<Map<String, Any?>> {
        val browsers = query(GENERIC_URL)
        val browserPkgs = browsers.map { it.activityInfo.packageName }.toSet()
        val defaultPkg = defaultBrowserPackage()

        val result = mutableListOf<Map<String, Any?>>()
        browsers.distinctBy { it.activityInfo.packageName }.forEach { ri ->
            result += toMap(ri, kind = "browser", isSystemDefault = ri.activityInfo.packageName == defaultPkg)
        }
        if (!url.isNullOrBlank() && (url.startsWith("http://") || url.startsWith("https://"))) {
            query(url)
                .filter { it.activityInfo.packageName !in browserPkgs }
                .distinctBy { it.activityInfo.packageName }
                .forEach { result += toMap(it, kind = "app", isSystemDefault = false) }
        }
        val sorted = result.sortedWith(
            compareBy({ it["kind"] != "browser" }, { (it["name"] as String).lowercase() })
        ).toMutableList()
        sorted += mapOf(
            "id" to RuleStore.SELF_BROWSER_ID,
            "name" to "内置解析跳转",
            "kind" to "builtin",
            "icon" to null,
            "isSystemDefault" to false,
            "isCustom" to false,
        )
        return sorted
    }

    fun isInstalled(pkg: String): Boolean {
        if (pkg == RuleStore.SELF_BROWSER_ID) return true
        return try {
            pm.getPackageInfo(pkg, 0); true
        } catch (_: PackageManager.NameNotFoundException) {
            false
        }
    }

    /** Opens [url] with the app identified by package name [pkg]. */
    fun open(url: String, pkg: String): Boolean {
        if (pkg == RuleStore.SELF_BROWSER_ID) {
            val intent = Intent(ctx, ResolveBrowserActivity::class.java).apply {
                putExtra(ResolveBrowserActivity.EXTRA_URL, url)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            return try {
                ctx.startActivity(intent); true
            } catch (_: Exception) {
                false
            }
        }
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
            addCategory(Intent.CATEGORY_BROWSABLE)
            setPackage(pkg)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        return try {
            ctx.startActivity(intent); true
        } catch (_: ActivityNotFoundException) {
            false
        } catch (_: SecurityException) {
            false
        }
    }

    /** Package currently set as the system default browser (may be us), or null. */
    fun defaultBrowserPackage(): String? {
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(GENERIC_URL)).addCategory(Intent.CATEGORY_BROWSABLE)
        val ri = pm.resolveActivity(intent, PackageManager.MATCH_DEFAULT_ONLY) ?: return null
        val pkg = ri.activityInfo?.packageName ?: return null
        // "android" means the system disambiguation dialog => no default chosen.
        return if (pkg == "android") null else pkg
    }

    private fun query(url: String): List<ResolveInfo> {
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).addCategory(Intent.CATEGORY_BROWSABLE)
        val flags = PackageManager.MATCH_ALL
        val list = if (Build.VERSION.SDK_INT >= 33) {
            pm.queryIntentActivities(intent, PackageManager.ResolveInfoFlags.of(flags.toLong()))
        } else {
            @Suppress("DEPRECATION")
            pm.queryIntentActivities(intent, flags)
        }
        return list.filter { it.activityInfo.packageName != ctx.packageName }
    }

    private fun toMap(ri: ResolveInfo, kind: String, isSystemDefault: Boolean): Map<String, Any?> {
        val pkg = ri.activityInfo.packageName
        val label = try {
            pm.getApplicationLabel(pm.getApplicationInfo(pkg, 0)).toString()
        } catch (_: Exception) {
            ri.loadLabel(pm).toString()
        }
        return mapOf(
            "id" to pkg,
            "name" to label,
            "kind" to kind,
            "icon" to iconCache.getOrPut(pkg) { iconPng(ri) },
            "isSystemDefault" to isSystemDefault,
            "isCustom" to false,
        )
    }

    private fun iconPng(ri: ResolveInfo): ByteArray? = try {
        drawableToPng(ri.loadIcon(pm))
    } catch (_: Exception) {
        null
    }

    private fun drawableToPng(d: Drawable, size: Int = 144): ByteArray {
        val bmp = if (d is BitmapDrawable && d.bitmap != null) {
            Bitmap.createScaledBitmap(d.bitmap, size, size, true)
        } else {
            Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888).also {
                val c = Canvas(it)
                d.setBounds(0, 0, size, size)
                d.draw(c)
            }
        }
        return ByteArrayOutputStream().use { out ->
            bmp.compress(Bitmap.CompressFormat.PNG, 100, out)
            out.toByteArray()
        }
    }

    companion object {
        const val GENERIC_URL = "https://www.example.com/"
        private val iconCache = HashMap<String, ByteArray?>()
    }
}
