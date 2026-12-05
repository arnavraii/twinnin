package ca.twinnin.twinnin

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.MediaStore
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

/**
 * Choosing a photo, using the system picker.
 *
 * Deliberately dependency-free, like the OAuth hand-off and the session store
 * beside it. `ACTION_PICK` on the media store is the whole mechanism.
 *
 * **It asks for no permission, and that is the point.** `ACTION_PICK` hands back
 * one URI the user themselves selected; the app never gains access to the
 * gallery, so there is no READ_MEDIA_IMAGES grant to request and nothing to
 * explain in a permission rationale. A dating app that asked for the whole photo
 * library in order to upload one picture would be asking for far more than it
 * needs, and store review would be right to ask why.
 *
 * **Rule 50.** The chosen URI identifies a file on this person's device and the
 * bytes are a photograph of them. Neither is ever logged, and no exception
 * message carrying either is propagated.
 */
class PhotoPicker(private val activity: Activity) {
    companion object {
        const val REQUEST = 0x7071
        /** Bigger than any profile photo needs to be, and the server refuses more. */
        private const val MAX_BYTES = 8 * 1024 * 1024
    }

    private var pending: MethodChannel.Result? = null

    fun start(result: MethodChannel.Result) {
        // A second request while one is outstanding abandons the first rather
        // than leaving two results racing for one reply.
        pending?.success(null)
        pending = result
        try {
            activity.startActivityForResult(
                Intent(Intent.ACTION_PICK, MediaStore.Images.Media.EXTERNAL_CONTENT_URI),
                REQUEST,
            )
        } catch (_: Exception) {
            pending = null
            result.error("no_picker", null, null)
        }
    }

    fun onResult(resultCode: Int, data: Intent?): Boolean {
        val waiting = pending ?: return false
        pending = null
        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            // Cancelling is an ordinary outcome, not an error.
            waiting.success(null)
            return true
        }
        waiting.success(read(data.data!!))
        return true
    }

    /**
     * The bytes and the type, read once.
     *
     * Returned to Dart rather than a path: a content URI is a grant scoped to
     * this activity's result, and handing one across would give Dart something
     * that stops working the moment the activity does.
     */
    private fun read(uri: Uri): Map<String, Any>? = try {
        val type = activity.contentResolver.getType(uri) ?: "image/jpeg"
        activity.contentResolver.openInputStream(uri)?.use { input ->
            val buffer = ByteArrayOutputStream()
            val chunk = ByteArray(32 * 1024)
            var total = 0
            while (true) {
                val read = input.read(chunk)
                if (read <= 0) break
                total += read
                if (total > MAX_BYTES) return@use null
                buffer.write(chunk, 0, read)
            }
            mapOf("bytes" to buffer.toByteArray(), "content_type" to type)
        }
    } catch (_: Exception) {
        // The exception is swallowed, not reported: its message can contain the
        // file's path, which is information about this person's device.
        null
    }
}
