package com.budget.tracker_app

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle

/** The settings button Android shows when a PocketSafe widget is long pressed: opens the app's widget settings. */
class WidgetSettingsActivity : Activity() {
    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        val id = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
        setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id))
        // Before Android 12 this also runs when the widget is added: only placed then, settings from the second time on.
        val seen = getSharedPreferences("widgets", MODE_PRIVATE)
        val adding = Build.VERSION.SDK_INT < 31 && !seen.getBoolean("$id", false)
        if (adding) seen.edit().putBoolean("$id", true).apply()
        else startActivity(Intent(this, MainActivity::class.java).setAction("es.antonborri.home_widget.action.LAUNCH")
            .setData(Uri.parse("widgetSettings")).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or
                // Closed by Android but still in recents, it would come back with its last intent and lose this one.
                if (Bridge.channel == null) Intent.FLAG_ACTIVITY_CLEAR_TASK else 0))
        finish()
    }
}
