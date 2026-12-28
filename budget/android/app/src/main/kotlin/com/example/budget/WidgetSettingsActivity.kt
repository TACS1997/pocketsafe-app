package com.budget.tracker_app

import android.app.Activity
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.widget.RemoteViews

/** Opens the app's widget settings: from the button Android shows on a long press, Xiaomi's Edit, or a widget's gear. */
class WidgetSettingsActivity : Activity() {
    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        val id = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
        setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id))
        // Before Android 12 this also runs when the widget is added: only placed then, settings from the second time on.
        val seen = getSharedPreferences("widgets", MODE_PRIVATE)
        val adding = intent.action == AppWidgetManager.ACTION_APPWIDGET_CONFIGURE && Build.VERSION.SDK_INT < 31 && !seen.getBoolean("$id", false)
        if (adding) seen.edit().putBoolean("$id", true).apply()
        else startActivity(Intent(this, MainActivity::class.java).setAction("es.antonborri.home_widget.action.LAUNCH")
            .setData(Uri.parse("widgetSettings")).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or
                // Closed by Android but still in recents, it would come back with its last intent and lose this one.
                if (Bridge.channel == null) Intent.FLAG_ACTIVITY_CLEAR_TASK else 0))
        finish()
    }
}

/** The gear on the bigger widgets, in the colour of their text. */
fun RemoteViews.settingsGear(ctx: Context, colour: String?) {
    setInt(R.id.ps_gear, "setColorFilter", runCatching { android.graphics.Color.parseColor(colour) }.getOrDefault(android.graphics.Color.BLACK))
    setOnClickPendingIntent(R.id.ps_gear, PendingIntent.getActivity(ctx, 0, Intent(ctx, WidgetSettingsActivity::class.java),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
}

/**
 * Xiaomi's home screen ignores Android's settings button and has its own Edit, given by this option (dev.mi.com, pId=1584, 3.2).
 * shortcut: without Xiaomi's "miuiWidget" mark, which wants other sizes and a process of its own, it may be ignored; try the mark
 * with a Xiaomi phone at hand.
 */
fun AppWidgetManager.xiaomiEdit(ctx: Context, id: Int) {
    if (!Build.MANUFACTURER.equals("xiaomi", true)) return
    runCatching { updateAppWidgetOptions(id, Bundle().apply { putString("miuiEditUri", "${ctx.packageName}://widget/settings") }) }
}
