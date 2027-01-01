// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

package io.github.vondor.jolokilo

import android.content.Context
import android.content.SharedPreferences
import android.os.Handler
import android.os.Looper
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.security.KeyStore
import java.security.UnrecoverableKeyException
import java.text.Normalizer
import java.util.UUID
import java.util.concurrent.Executors
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Keeps the key of the backups so that backups can be made without asking for
 * the password, and in a store of its own the sign-in to a Nextcloud. The other
 * half is `lib/platform/backup/phone_key_store.dart`.
 *
 * What is stored is locked with AES-256-GCM by a key that Android's Keystore
 * makes and never gives away. It lies in this app's own preferences, which
 * Android neither backs up nor copies to another phone (allowBackup and
 * data_extraction_rules.xml).
 *
 * If it can't be opened, nothing is deleted and nothing is replaced: that is
 * an error, never "there is none".
 */
internal class BackupKeyStore private constructor(
    private val app: Context,
    /** The name of the file and of the channel. */
    private val what: String,
    /** How its keys in the Keystore begin: no store touches those of another. */
    private val prefix: String,
) {
    private val store by lazy { app.getSharedPreferences(what, Context.MODE_PRIVATE) }
    private val keys by lazy { KeyStore.getInstance(PROVIDER).apply { load(null) } }

    fun listenTo(messenger: BinaryMessenger) {
        MethodChannel(messenger, "jolokilo/$what").setMethodCallHandler { call, result ->
            when (call.method) {
                "read" -> work(result) { read() }
                "write" -> work(result) { write(call.argument<ByteArray>("key")!!) }
                "clear" -> work(result) { clear() }
                "composed" -> work(result) {
                    Normalizer.normalize(call.argument<String>("text")!!, Normalizer.Form.NFC)
                }
                else -> result.notImplemented()
            }
        }
    }

    /** The Keystore can take long, so never on the thread of the screen. */
    private fun work(result: MethodChannel.Result, action: () -> Any?) {
        QUEUE.execute {
            val answer = try {
                Result.success(action())
            } catch (error: Exception) {
                Result.failure(error)
            }
            Handler(Looper.getMainLooper()).post {
                answer.fold(
                    { result.success(it) },
                    // Only the kind: a message could name what was asked for.
                    { result.error("failed", it.javaClass.name, null) },
                )
            }
        }
    }

    private fun read(): ByteArray? {
        val name = store.getString(NAME, null)
        val nonce = store.getString(NONCE, null)
        val locked = store.getString(LOCKED, null)
        if (name == null && nonce == null && locked == null) return null
        if (name == null || nonce == null || locked == null) throw IOException()
        val key = keys.getKey(name, null) as SecretKey? ?: throw UnrecoverableKeyException()
        val cipher = Cipher.getInstance(CIPHER)
        cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(TAG_BITS, bytes(nonce)))
        return cipher.doFinal(bytes(locked))
    }

    /**
     * With a new key of the Keystore each time: the one before may be what does
     * not work, and is needed until the new one is stored.
     */
    private fun write(content: ByteArray): Any? {
        val name = prefix + UUID.randomUUID()
        try {
            val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, PROVIDER)
            generator.init(
                KeyGenParameterSpec.Builder(
                    name,
                    KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
                )
                    .setKeySize(256)
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .build(),
            )
            val cipher = Cipher.getInstance(CIPHER)
            cipher.init(Cipher.ENCRYPT_MODE, generator.generateKey())
            val locked = cipher.doFinal(content)
            change {
                it.putString(NAME, name)
                    .putString(NONCE, text(cipher.iv))
                    .putString(LOCKED, text(locked))
            }
        } catch (error: Exception) {
            deleteKeys { it == name }
            throw error
        }
        deleteKeys { it != name }
        return null
    }

    private fun clear(): Any? {
        change { it.clear() }
        deleteKeys { true }
        return null
    }

    /**
     * If Android can't write the file, the old one stays, but what it has in
     * memory is the new one already. So that goes back, too: otherwise the key
     * from before would count as lost until the app starts again.
     */
    private fun change(edit: (SharedPreferences.Editor) -> Unit) {
        val before = listOf(NAME, NONCE, LOCKED).associateWith { store.getString(it, null) }
        if (store.edit().also(edit).commit()) return
        // Without a value, putString removes it. In memory this always works.
        store.edit().also { before.forEach { (name, value) -> it.putString(name, value) } }.commit()
        throw IOException()
    }

    /** One key too many does no harm; the next change deletes it. */
    private fun deleteKeys(which: (String) -> Boolean) {
        try {
            keys.aliases().toList()
                .filter { it.startsWith(prefix) && which(it) }
                .forEach { keys.deleteEntry(it) }
        } catch (_: Exception) {
            // See above.
        }
    }

    private fun text(bytes: ByteArray) = Base64.encodeToString(bytes, Base64.NO_WRAP)

    private fun bytes(text: String) = Base64.decode(text, Base64.NO_WRAP)

    companion object {
        fun ofBackups(app: Context) = BackupKeyStore(app, "backup_key", "backup-")

        fun ofNextcloud(app: Context) = BackupKeyStore(app, "nextcloud_sign_in", "nextcloud-")

        private const val PROVIDER = "AndroidKeyStore"
        private const val CIPHER = "AES/GCM/NoPadding"
        private const val TAG_BITS = 128
        private const val NAME = "name"
        private const val NONCE = "nonce"
        private const val LOCKED = "locked"

        /** One after the other, also if Android makes the page anew. */
        private val QUEUE = Executors.newSingleThreadExecutor()
    }
}
