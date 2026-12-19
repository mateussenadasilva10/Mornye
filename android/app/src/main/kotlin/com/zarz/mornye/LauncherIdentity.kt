package com.zarz.mornye

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.BitmapFactory
import android.graphics.drawable.Icon
import android.os.Build
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

private const val shortcutId = "mornye.personal"
private val icons = mapOf(
    "original" to R.mipmap.ic_launcher,
    "spotify" to R.drawable.identity_spotify,
    "tidal" to R.drawable.identity_tidal,
    "deezer" to R.drawable.identity_deezer,
)

// The shared playback engine may outlive MainActivity.
internal fun MainActivity.registerLauncherIdentity(messenger: BinaryMessenger) {
    val app = applicationContext
    runCatching { app.migrateLauncherIcon() }.onFailure {
        Log.w("LauncherIdentity", "Could not migrate launcher icon", it)
    }
    MethodChannel(messenger, "mornye/identity").setMethodCallHandler { call, result ->
        if (call.method !in setOf("apply", "pin", "matches", "entry", "shortcut")) {
            result.notImplemented()
            return@setMethodCallHandler
        }
        try {
            val name = requireNotNull(call.argument<String>("name"))
            val icon = requireNotNull(call.argument<String>("icon"))
            require(name in icons && icon in icons)
            if (call.method == "matches") {
                val expected = app.launcherAlias(name, icon)
                val intent = Intent(Intent.ACTION_MAIN)
                    .addCategory(Intent.CATEGORY_LAUNCHER)
                    .setPackage(app.packageName)
                @Suppress("DEPRECATION")
                val entries = app.packageManager.queryIntentActivities(intent, 0)
                result.success(entries.singleOrNull()?.activityInfo?.name == expected.className)
                return@setMethodCallHandler
            }
            val target = if (call.method == "shortcut") app.launcherAlias(name, icon)
                else app.selectLauncher(name, icon)
            if (call.method == "entry") {
                result.success(true)
                return@setMethodCallHandler
            }
            val pin = call.method == "pin" || call.method == "shortcut"
            if (Build.VERSION.SDK_INT < 26) {
                result.success(!pin)
                return@setMethodCallHandler
            }
            val manager = app.getSystemService(ShortcutManager::class.java)
            val pinned = manager?.pinnedShortcuts?.any { it.id == shortcutId } == true
            if (!pin && !pinned) {
                result.success(true)
                return@setMethodCallHandler
            }
            if (manager == null || (!pinned && !manager.isRequestPinShortcutSupported)) {
                result.success(false)
                return@setMethodCallHandler
            }
            val label = requireNotNull(call.argument<String>("label")).trim()
            require(label.isNotEmpty())
            val png = call.argument<ByteArray>("image")
            val badge = if (png == null) {
                Icon.createWithResource(app, icons.getValue(icon))
            } else {
                require(png.size <= 512 * 1024)
                val bitmap = requireNotNull(BitmapFactory.decodeByteArray(png, 0, png.size))
                Icon.createWithBitmap(bitmap)
            }
            val info = ShortcutInfo.Builder(app, shortcutId)
                .setActivity(target)
                .setShortLabel(label)
                .setIcon(badge)
                .setIntent(Intent(app, MainActivity::class.java).setAction(Intent.ACTION_MAIN))
                .build()
            result.success(
                if (pinned) manager.updateShortcuts(listOf(info))
                else manager.requestPinShortcut(info, null)
            )
        } catch (_: Exception) {
            result.error("launcher", "Não foi possível atualizar o iniciador.", null)
        }
    }
}

private fun Context.launcherAlias(name: String, icon: String, legacy: Boolean = false): ComponentName {
    val suffix = if (icon != "original" && !legacy) "_v2" else ""
    return ComponentName(this, "com.zarz.mornye.launcher.${name}_$icon$suffix")
}

// Some launchers cache artwork by component through package replacement.
// Retain the old component until the app can enable the new one in its place.
private fun Context.migrateLauncherIcon() {
    for (name in icons.keys) for (icon in icons.keys) {
        if (icon == "original") continue
        val previous = launcherAlias(name, icon, legacy = true)
        if (packageManager.getComponentEnabledSetting(previous) !=
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED) continue
        val current = selectLauncher(name, icon)
        if (Build.VERSION.SDK_INT >= 26) {
            val manager = getSystemService(ShortcutManager::class.java)
            if (manager?.pinnedShortcuts?.any { it.id == shortcutId && it.activity == previous } == true) {
                // Change just the associated activity. The shortcut's name,
                // icon and explicit MainActivity intent remain as saved.
                manager.updateShortcuts(listOf(ShortcutInfo.Builder(this, shortcutId)
                    .setActivity(current).build()))
            }
        }
        return
    }
}

private fun Context.selectLauncher(name: String, icon: String): ComponentName {
    val pm = packageManager
    val target = launcherAlias(name, icon)
    val original = launcherAlias("original", "original")
    val changes = mutableMapOf<ComponentName, Int>()
    for (n in icons.keys) for (i in icons.keys) {
        val entry = launcherAlias(n, i)
        val enabled = when (pm.getComponentEnabledSetting(entry)) {
            PackageManager.COMPONENT_ENABLED_STATE_DEFAULT -> entry == original
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED -> true
            else -> false
        }
        if (enabled != (entry == target)) {
            changes[entry] = if (entry == target) PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                else PackageManager.COMPONENT_ENABLED_STATE_DISABLED
        }
        if (i != "original") {
            val previous = launcherAlias(n, i, legacy = true)
            if (pm.getComponentEnabledSetting(previous) == PackageManager.COMPONENT_ENABLED_STATE_ENABLED) {
                changes[previous] = PackageManager.COMPONENT_ENABLED_STATE_DISABLED
            }
        }
    }
    if (changes.isEmpty()) return target
    val flags = PackageManager.DONT_KILL_APP
    if (Build.VERSION.SDK_INT >= 33) {
        pm.setComponentEnabledSettings(changes.map { (entry, state) ->
            PackageManager.ComponentEnabledSetting(entry, state, flags)
        })
    } else {
        // On older Android, always make the destination visible first.
        changes[target]?.let { pm.setComponentEnabledSetting(target, it, flags) }
        for ((entry, state) in changes) {
            if (entry != target) pm.setComponentEnabledSetting(entry, state, flags)
        }
    }
    return target
}
