package ca.twinnin.twinnin

import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * The OAuth browser hand-off.
 *
 * Deliberately native and dependency-free. The app carries exactly one network
 * package (`http`) and `supabase_flutter` was rejected for its surface area;
 * adding two packages to open a browser and catch one URL would have been the
 * same trade in a smaller coat. This is the whole mechanism: an ACTION_VIEW
 * intent out, an intent-filter back in.
 *
 * **Rule 50.** The returning URI carries an access token in its fragment. It is
 * never logged here, never put in a crash breadcrumb and never stringified into
 * an exception message — platform logs are stored outside Canada, so a logged
 * callback URL is an exported credential. The only values this file ever emits
 * to the log are absent (there are none).
 *
 * The session arrives from the browser, so the activity may have been pushed to
 * the background in between. `singleTop` plus `onNewIntent` is what makes the
 * returning intent reach the live instance rather than a second one.
 */
class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private var channel: MethodChannel? = null
    private var picker: PhotoPicker? = null
    private var location: CoarseLocation? = null

    /** Delivered before Dart is listening if the app was cold-started by the link. */
    private var buffered: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Choosing a photo, on its own channel.
        picker = PhotoPicker(this)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "ca.twinnin/photo",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "pick" -> picker?.start(result) ?: result.success(null)
                else -> result.notImplemented()
            }
        }

        // Coarse location, on its own channel. One question, asked once, with
        // a permission prompt in front of it (CR-040).
        location = CoarseLocation(this)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "ca.twinnin/location",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "has_permission" -> result.success(location?.hasPermission() ?: false)
                "request" -> location?.request(result)
                    ?: result.success(mapOf("status" to "unavailable"))
                else -> result.notImplemented()
            }
        }

        // The resumable session, on its own channel. Separate from OAuth
        // because they are separate concerns with separate lifetimes: one
        // hands off to a browser, the other survives the process dying.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "ca.twinnin/session",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "read" -> result.success(SessionStore.read(applicationContext))
                "write" -> {
                    val value = call.argument<String>("value")
                    result.success(
                        value != null &&
                            SessionStore.write(applicationContext, value),
                    )
                }
                "clear" -> result.success(SessionStore.clear(applicationContext))
                else -> result.notImplemented()
            }
        }

        // The device's IANA timezone, on its own channel. M8-C.
        //
        // `java.util.TimeZone.getDefault().id` returns the IANA name —
        // "America/Toronto" — which is what the server stores and schedules
        // against (TDD B8). Dart's own `DateTime.timeZoneName` returns an
        // ABBREVIATION ("EST"), which is ambiguous across zones and useless to a
        // scheduler, so this question has to be asked of the platform.
        //
        // A method channel rather than a package: the app carries one network
        // dependency on purpose, and a package to read one string would be the
        // same trade in a smaller coat.
        //
        // Rule 50: a timezone is reported to the server and never logged here.
        // It is coarse, but it is still where somebody is.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "ca.twinnin/timezone",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "current" -> result.success(java.util.TimeZone.getDefault().id)
                else -> result.notImplemented()
            }
        }

        // DATE ACTIONS, on their own channel. M9-C — DT-14 and DT-16.
        //
        // Both hand the person's OWN approved details to the person's OWN app: the
        // calendar's insert sheet (editable, nothing written until they save) and the
        // system share sheet. No permission is requested — ACTION_INSERT needs none,
        // unlike writing the calendar provider directly — and nothing is sent or
        // stored by Twinnin. A package for this would be the same trade the OAuth
        // note above declines.
        //
        // Rule 50: titles, places and shared text are never logged here.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "ca.twinnin/date_actions",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "calendar" -> result.success(
                    launch(
                        Intent(Intent.ACTION_INSERT)
                            .setData(android.provider.CalendarContract.Events.CONTENT_URI)
                            .putExtra(
                                android.provider.CalendarContract.EXTRA_EVENT_BEGIN_TIME,
                                call.argument<Number>("begin")?.toLong() ?: 0L,
                            )
                            .putExtra(
                                android.provider.CalendarContract.EXTRA_EVENT_END_TIME,
                                call.argument<Number>("end")?.toLong() ?: 0L,
                            )
                            .putExtra(
                                android.provider.CalendarContract.Events.TITLE,
                                call.argument<String>("title") ?: "",
                            )
                            .putExtra(
                                android.provider.CalendarContract.Events.EVENT_LOCATION,
                                call.argument<String>("location") ?: "",
                            ),
                    ),
                )
                "share" -> result.success(
                    launch(
                        Intent.createChooser(
                            Intent(Intent.ACTION_SEND)
                                .setType("text/plain")
                                .putExtra(Intent.EXTRA_TEXT, call.argument<String>("text") ?: ""),
                            null,
                        ),
                    ),
                )
                else -> result.notImplemented()
            }
        }

        channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "ca.twinnin/oauth",
        ).also { ch ->
            ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> start(call.argument<String>("url"), result)
                    // Answers "is anything listening" without side effects.
                    // Deliberately NOT `takePending`: probing with a consuming
                    // call would throw away a cold-start callback to find out
                    // whether the channel exists.
                    "ping" -> result.success(true)
                    // Lets Dart claim a callback that arrived before it was ready.
                    "takePending" -> result.success(buffered.also { buffered = null })
                    else -> result.notImplemented()
                }
            }
        }
    }

    /** False when nothing on the device can take it — the caller says so; it never pretends. */
    private fun launch(intent: Intent): Boolean = try {
        startActivity(intent)
        true
    } catch (_: Exception) {
        false
    }

    private fun start(url: String?, result: MethodChannel.Result) {
        if (url.isNullOrEmpty()) {
            result.error("bad_request", null, null)
            return
        }
        // A second start while one is outstanding abandons the first rather than
        // leaving two results racing for one reply.
        pending?.success(null)
        pending = result
        try {
            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
        } catch (_: Exception) {
            // The exception is swallowed, not reported: its message can contain
            // the URL, and the URL identifies the account being signed in.
            pending = null
            result.error("no_browser", null, null)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (location?.onPermissionResult(requestCode, grantResults) == true) return
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == PhotoPicker.REQUEST && picker?.onResult(resultCode, data) == true) {
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        deliver(intent)
    }

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        deliver(intent)
    }

    private fun deliver(intent: Intent?) {
        val data = intent?.data ?: return
        if (data.scheme != "ca.twinnin.twinnin") return
        val uri = data.toString()
        // Consumed once. Without this the same callback replays on every
        // configuration change, and a spent token is retried forever.
        intent.data = null
        val waiting = pending
        if (waiting != null) {
            pending = null
            waiting.success(uri)
        } else {
            buffered = uri
        }
    }
}
