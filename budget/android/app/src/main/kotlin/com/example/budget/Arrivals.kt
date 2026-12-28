package com.budget.tracker_app

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/**
 * Asks the app's own reconciliation (arrived.dart) whether a caught payment is already in the app, before notifying.
 * With the app alive its Dart side answers; closed, a small engine without plugins reads the database and goes away.
 * No answer in time, or any problem: the payment is asked about, as always. Main thread only.
 */
object Arrivals {
    private val main = Handler(Looper.getMainLooper())
    private val waiting = ArrayDeque<Pair<Long, (String, String) -> Unit>>()
    private var busy = false

    /** [done] gets there, due or ask, and the name of the app's line. The payment's state is already saved by then. */
    fun check(ctx: Context, id: Long, done: (state: String, name: String) -> Unit) {
        waiting.addLast(id to done)
        next(ctx.applicationContext)
    }

    private fun next(ctx: Context) {
        if (busy) return
        val (id, done) = waiting.removeFirstOrNull() ?: return
        busy = true
        var engine: FlutterEngine? = null
        var answered = false
        fun finish(answer: JSONObject?) {
            if (answered) return
            answered = true
            // not destroyed inside its own call
            main.post { engine?.destroy(); busy = false; next(ctx) }
            done(answer?.optString("state").takeUnless { it.isNullOrEmpty() } ?: "ask", answer?.optString("name") ?: "")
        }
        main.postDelayed({ finish(null) }, 12_000)
        val app = Bridge.channel
        if (app != null) {
            app.invokeMethod("caughtArrived", id, object : MethodChannel.Result {
                override fun success(r: Any?) = finish((r as? Map<*, *>)?.let { JSONObject(it) })
                override fun error(code: String, message: String?, details: Any?) = finish(null)
                override fun notImplemented() = finish(null)
            })
            return
        }
        try {
            val e = FlutterEngine(ctx, null, false)
            engine = e
            MethodChannel(e.dartExecutor.binaryMessenger, "pocketsafe/arrivals").setMethodCallHandler { call, result ->
                when (call.method) {
                    "take" -> result.success(JSONObject().put("id", id).put("caught", JSONArray(CatchStore.all(ctx)))
                        .put("db", File(ctx.getDir("flutter", Context.MODE_PRIVATE), "db.sqlite").path)
                        .put("settings", ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                            .getString("flutter.userSettings", null) ?: "{}").toString())
                    "answer" -> {
                        result.success(null)
                        val a = runCatching { JSONObject(call.arguments as String) }.getOrNull()
                        val state = a?.optString("state")
                        // written by the app itself the next time it opens, unless it opened meanwhile and did it already
                        if (!answered && (state == "there" || state == "due") && CatchStore.get(ctx, id)?.optString("state") == "new")
                            CatchStore.setState(ctx, id, state, a.optJSONArray("lines"))
                        finish(a)
                    }
                    else -> result.notImplemented()
                }
            }
            e.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint(
                FlutterInjector.instance().flutterLoader().findAppBundlePath(), "package:budget/pocketsafe/arrived.dart", "caughtInBackground"))
        } catch (e: Throwable) {
            finish(null)
        }
    }
}
