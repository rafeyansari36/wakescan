package com.wakescan.pro

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import android.util.Log

/// Opens the OEM-specific settings page for "Display pop-up windows while
/// running in the background" (Xiaomi / MIUI), and equivalents on other
/// aggressive-OEM skins. Falls back to the standard app-info page.
object BackgroundPopupsHelper {
    private const val TAG = "BgPopupsHelper"

    fun open(context: Context) {
        if (tryMiui(context)) return
        if (tryVivo(context)) return
        if (tryOppo(context)) return
        openAppDetails(context)
    }

    private fun tryMiui(context: Context): Boolean {
        val intents = listOf(
            Intent("miui.intent.action.APP_PERM_EDITOR").apply {
                setClassName(
                    "com.miui.securitycenter",
                    "com.miui.permcenter.permissions.PermissionsEditorActivity"
                )
                putExtra("extra_pkgname", context.packageName)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            },
            Intent("miui.intent.action.APP_PERM_EDITOR").apply {
                setClassName(
                    "com.miui.securitycenter",
                    "com.miui.permcenter.permissions.AppPermissionsEditorActivity"
                )
                putExtra("extra_pkgname", context.packageName)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
        )
        return intents.any { launch(context, it) }
    }

    private fun tryVivo(context: Context): Boolean {
        val candidates = listOf(
            ComponentName(
                "com.vivo.permissionmanager",
                "com.vivo.permissionmanager.activity.SoftPermissionDetailActivity"
            ),
            ComponentName(
                "com.iqoo.secure",
                "com.iqoo.secure.safeguard.SoftPermissionDetailActivity"
            )
        )
        for (cn in candidates) {
            val intent = Intent().apply {
                component = cn
                putExtra("packagename", context.packageName)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            if (launch(context, intent)) return true
        }
        return false
    }

    private fun tryOppo(context: Context): Boolean {
        val intent = Intent().apply {
            component = ComponentName(
                "com.coloros.safecenter",
                "com.coloros.privacypermissionsentry.PermissionTopActivity"
            )
            putExtra("packageName", context.packageName)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        return launch(context, intent)
    }

    private fun openAppDetails(context: Context) {
        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
            .setData(Uri.parse("package:${context.packageName}"))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        try { context.startActivity(intent) } catch (t: Throwable) {
            Log.w(TAG, "app-details fallback failed", t)
        }
    }

    private fun launch(context: Context, intent: Intent): Boolean = try {
        context.startActivity(intent)
        Log.i(TAG, "opened ${intent.component ?: intent.action}")
        true
    } catch (_: Throwable) {
        false
    }
}
