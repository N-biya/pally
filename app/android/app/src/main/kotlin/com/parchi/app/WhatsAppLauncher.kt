package com.parchi.app

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri

/**
 * Opens a wa.me link in a specific WhatsApp app (ARCH §8, MSG-02):
 * WhatsApp Business is `com.whatsapp.w4b`. Returns false if that app
 * isn't installed or can't take the link, so Dart can fall back to the
 * default handler. Needs the `<queries>` entries (Android 11+).
 */
object WhatsAppLauncher {
    fun isInstalled(context: Context, pkg: String): Boolean = try {
        context.packageManager.getPackageInfo(pkg, 0)
        true
    } catch (e: PackageManager.NameNotFoundException) {
        false
    }

    fun open(context: Context, url: String, pkg: String): Boolean {
        if (!isInstalled(context, pkg)) return false
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
            .setPackage(pkg)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return try {
            context.startActivity(intent)
            true
        } catch (e: Exception) {
            false
        }
    }
}
