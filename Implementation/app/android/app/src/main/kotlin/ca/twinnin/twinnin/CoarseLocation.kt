package ca.twinnin.twinnin

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.MethodChannel

/**
 * Coarse location, once, with permission.
 *
 * CR-040. Dependency-free on purpose: the app carries `http` and `intl` and
 * nothing else, and Play Services' location library would be a large dependency
 * for one question asked once per session. `LocationManager`'s last known
 * coarse fix is the platform API, and it is enough — the answer is quantised to
 * a ~3 km cell on the server regardless, so a better fix would be thrown away.
 *
 * **COARSE ONLY.** `ACCESS_COARSE_LOCATION` is the only permission declared and
 * the only one requested. `ACCESS_FINE_LOCATION` is deliberately absent from the
 * manifest, so this cannot be widened by changing one line here: a fine
 * permission would have to be added to the manifest, which is a reviewable
 * change (FDD E2, rule 43).
 *
 * **Rule 50.** A coordinate is a user location value. Nothing in this file logs,
 * no exception message carries a coordinate, and the value is handed straight to
 * Dart and then to the server, which quantises and discards it. It is never
 * written to preferences, a file, or a crash breadcrumb.
 *
 * **It never waits on a live fix.** Registering for updates would mean holding a
 * listener open and draining a battery for a value accurate to three kilometres.
 * Where there is no cached fix the answer is "unavailable", and the product asks
 * again later rather than blocking onboarding on a GPS lock.
 */
class CoarseLocation(private val activity: Activity) {

    companion object {
        const val REQUEST = 8122
    }

    private var pending: MethodChannel.Result? = null

    /** Whether permission is already granted. Asked before anything is drawn. */
    fun hasPermission(): Boolean =
        ContextCompat.checkSelfPermission(
            activity,
            Manifest.permission.ACCESS_COARSE_LOCATION,
        ) == PackageManager.PERMISSION_GRANTED

    /**
     * Requests permission if needed, then replies with a coarse fix.
     *
     * The reply is a map Dart reads: `{"status": ..., "latitude": ..., "longitude": ...}`
     * where status is `ok`, `denied` or `unavailable`. Three outcomes rather than
     * a null, because the product says something different for each: denied is a
     * decision to respect, unavailable is a condition to retry.
     */
    fun request(result: MethodChannel.Result) {
        if (hasPermission()) {
            reply(result)
            return
        }
        // A second request while one is outstanding abandons the first rather
        // than leaving two results racing for one reply.
        pending?.success(mapOf("status" to "denied"))
        pending = result
        ActivityCompat.requestPermissions(
            activity,
            arrayOf(Manifest.permission.ACCESS_COARSE_LOCATION),
            REQUEST,
        )
    }

    /** Returns true when this was our request. */
    fun onPermissionResult(requestCode: Int, granted: IntArray): Boolean {
        if (requestCode != REQUEST) return false
        val result = pending ?: return true
        pending = null
        if (granted.isNotEmpty() && granted[0] == PackageManager.PERMISSION_GRANTED) {
            reply(result)
        } else {
            // A refusal is an answer, not an error. The screen says what the
            // person can still do, and does not ask again on this screen.
            result.success(mapOf("status" to "denied"))
        }
        return true
    }

    private fun reply(result: MethodChannel.Result) {
        val fix = lastKnown()
        if (fix == null) {
            result.success(mapOf("status" to "unavailable"))
            return
        }
        result.success(
            mapOf(
                "status" to "ok",
                "latitude" to fix.latitude,
                "longitude" to fix.longitude,
            ),
        )
    }

    private fun lastKnown(): Location? {
        val manager =
            activity.getSystemService(Activity.LOCATION_SERVICE) as? LocationManager
                ?: return null
        // Network first: it is the coarse provider, it is usually warm, and with
        // coarse permission the platform fuzzes GPS to roughly this anyway.
        val providers = listOf(LocationManager.NETWORK_PROVIDER, LocationManager.PASSIVE_PROVIDER)
        var best: Location? = null
        for (provider in providers) {
            val fix =
                try {
                    @Suppress("MissingPermission")
                    manager.getLastKnownLocation(provider)
                } catch (_: SecurityException) {
                    // Permission revoked between the check and the call.
                    null
                } catch (_: IllegalArgumentException) {
                    // Provider absent on this device.
                    null
                }
            if (fix != null && (best == null || fix.time > best.time)) best = fix
        }
        return best
    }
}
