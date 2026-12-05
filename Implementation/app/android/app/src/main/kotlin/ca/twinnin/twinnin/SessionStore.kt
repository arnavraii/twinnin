package ca.twinnin.twinnin

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Where the resumable session is kept on this device.
 *
 * **It holds a refresh grant**, which is a credential, so app-private storage
 * on its own is not the bar: a rooted device or an ADB backup reads those files
 * directly. The value is encrypted with a key that lives in the **Android
 * Keystore**, which is hardware-backed where the device provides it, and the
 * key material never enters this process — only the cipher does.
 *
 * Deliberately dependency-free, like the OAuth channel beside it. The project
 * carries one network package and rejected `supabase_flutter` for its surface
 * area; adding a storage package to call two platform APIs would be the same
 * trade in a smaller coat. This is the whole mechanism: one Keystore key, one
 * AES/GCM blob, one SharedPreferences entry.
 *
 * **Rule 50.** Nothing here is ever logged. The plaintext is a session token
 * and the ciphertext identifies the account; platform logs are stored outside
 * Canada, so either one in a log is an exported credential. Every failure is
 * swallowed and reported to Dart as "no session", which is the safe reading —
 * a store that cannot be read must send someone to sign in, never crash the
 * launch.
 */
object SessionStore {
    private const val PREFS = "ca.twinnin.session"
    private const val VALUE = "payload"
    private const val KEY_ALIAS = "ca.twinnin.session.key"
    private const val TRANSFORM = "AES/GCM/NoPadding"
    private const val TAG_BITS = 128
    private const val IV_BYTES = 12

    fun read(context: Context): String? = try {
        val stored = prefs(context).getString(VALUE, null)
        if (stored == null) {
            null
        } else {
            val blob = Base64.decode(stored, Base64.NO_WRAP)
            if (blob.size <= IV_BYTES) {
                null
            } else {
                val cipher = Cipher.getInstance(TRANSFORM)
                cipher.init(
                    Cipher.DECRYPT_MODE,
                    key(),
                    GCMParameterSpec(TAG_BITS, blob, 0, IV_BYTES),
                )
                String(
                    cipher.doFinal(blob, IV_BYTES, blob.size - IV_BYTES),
                    Charsets.UTF_8,
                )
            }
        }
    } catch (_: Exception) {
        // Includes the case where the Keystore key is gone — a device-level
        // credential reset, or the user removing their screen lock. The
        // ciphertext is then undecryptable by anyone, which is the point, and
        // the honest answer is that there is no session.
        null
    }

    fun write(context: Context, value: String): Boolean = try {
        val cipher = Cipher.getInstance(TRANSFORM)
        cipher.init(Cipher.ENCRYPT_MODE, key())
        val encrypted = cipher.doFinal(value.toByteArray(Charsets.UTF_8))
        val blob = cipher.iv + encrypted
        prefs(context)
            .edit()
            .putString(VALUE, Base64.encodeToString(blob, Base64.NO_WRAP))
            .commit()
    } catch (_: Exception) {
        false
    }

    fun clear(context: Context): Boolean = try {
        prefs(context).edit().remove(VALUE).commit()
    } catch (_: Exception) {
        false
    }

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /**
     * The Keystore key, created once and reused.
     *
     * No user authentication is required to use it. That is deliberate: a
     * session restored on launch has to work before anything is shown, and
     * requiring a biometric or PIN to read it would put an authentication
     * prompt in front of the splash screen for no security the account does
     * not already have.
     */
    private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getEntry(KEY_ALIAS, null) as? KeyStore.SecretKeyEntry)
            ?.let { return it.secretKey }

        val generator = KeyGenerator.getInstance(
            KeyProperties.KEY_ALGORITHM_AES,
            "AndroidKeyStore",
        )
        generator.init(
            KeyGenParameterSpec.Builder(
                KEY_ALIAS,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .build(),
        )
        return generator.generateKey()
    }
}
