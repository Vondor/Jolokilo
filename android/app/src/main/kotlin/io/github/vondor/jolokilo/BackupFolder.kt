// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

package io.github.vondor.jolokilo

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ContentResolver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.os.storage.StorageManager
import android.provider.DocumentsContract
import android.provider.DocumentsContract.Document
import android.system.ErrnoException
import android.system.Os
import android.system.OsConstants
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.IOException
import java.io.InputStream
import java.security.MessageDigest
import java.util.UUID
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicReference

/**
 * A folder the user picks in Android's own window, for the backups. The other
 * half is `lib/platform/backup/backup_folder.dart`.
 *
 * A file is written under a name that ends in ".part", read back and compared,
 * and only then gets its real name. So nothing unfinished ever looks finished,
 * also if Android ends the app or the phone goes off. What is left then is
 * removed the next time the folder is used.
 *
 * Android's answers about documents differ between versions: up to Android 7
 * most failures are only null or false, later they are exceptions. So this
 * looks at the folder again instead of trusting an answer.
 *
 * It can hold two folders: the one of the backups, and one the user only looks
 * into to get a backup back, so that looking never moves the backups.
 */
internal class BackupFolder(private val activity: Activity) {
    /** `word` is a name of `PlaceProblem` in backup_place.dart. */
    private class Problem(val word: String, detail: String) : Exception(detail)

    private enum class Slot(val tree: String, val folderName: String, val requestCode: Int) {
        BACKUP("tree", "name", 2514),
        LOOK("look_tree", "look_name", 2521);

        /** Chosen, but its turn to be stored has not come yet. */
        val newest = AtomicReference<Uri?>()
    }

    private class Entry(val uri: Uri, val name: String, val size: Long?)

    private val app: Context = activity.applicationContext
    private val resolver: ContentResolver = app.contentResolver
    private val store by lazy { app.getSharedPreferences("backup_folder", Context.MODE_PRIVATE) }

    /** Set while the window is open, unless Android ended the app meanwhile. */
    private var request: MethodChannel.Result? = null
    private var asked = Slot.BACKUP

    /**
     * Android quietly ignores a window opened while the app is in the
     * background. Then this waits until the user is back.
     */
    private var isToOpen = false
    private var isInFront = false

    fun onResume() {
        isInFront = true
        if (isToOpen) open()
    }

    fun onPause() {
        isInFront = false
    }

    fun listenTo(messenger: BinaryMessenger) {
        MethodChannel(messenger, "jolokilo/backup_folder").setMethodCallHandler { call, result ->
            val slot = if (call.argument<Boolean>("looks") == true) Slot.LOOK else Slot.BACKUP
            when (call.method) {
                "choose" -> choose(slot, result)
                // In its turn too: before that, a folder may just be chosen or
                // forgotten, and the answer would be the one before.
                "name" -> FILES.execute { answer(result, slot) { store.getString(slot.folderName, null) } }
                "forget" -> FILES.execute { answer(result, slot) { change(slot, null) } }
                "list" -> work(slot, result) { tree ->
                    files(tree).map { mapOf("name" to it.name, "bytes" to (it.size ?: 0L)) }
                }
                "write" -> work(slot, result, isWriting = true) { tree ->
                    write(tree, call.text("name"), File(call.text("path")))
                }
                "read" -> work(slot, result) { tree ->
                    read(tree, call.text("name"), File(call.text("path")))
                }
                "delete" -> work(slot, result) { tree -> delete(tree, call.text("name")) }
                else -> result.notImplemented()
            }
        }
    }

    private fun MethodCall.text(key: String): String = argument<String>(key)!!

    // The window.

    private fun choose(slot: Slot, result: MethodChannel.Result) {
        if (request != null) {
            result.error("failed", "The window is already open", null)
            return
        }
        request = result
        asked = slot
        if (isInFront) open() else isToOpen = true
    }

    private fun open() {
        isToOpen = false
        // A folder in the internet would need the network for every step and
        // could keep the app waiting; such places get their own way.
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
            .putExtra(Intent.EXTRA_LOCAL_ONLY, true)
            // Without it Android 7 opens an empty window, and the phone's own
            // storage is hidden behind a menu. Only in Android's source, not in
            // its documentation: the first name up to Android 9, the second
            // after that. A window that does not know them ignores them.
            .putExtra("android.content.extra.SHOW_ADVANCED", true)
            .putExtra("android.provider.extra.SHOW_ADVANCED", true)
        try {
            activity.startActivityForResult(intent, asked.requestCode)
        } catch (_: ActivityNotFoundException) {
            answerChoice("noWindow")
        } catch (_: SecurityException) {
            answerChoice("noWindow")
        }
    }

    /** Returns false if the answer is not for this class. */
    fun onAnswer(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        // Not `asked`: Android may have ended the app behind the window.
        val slot = Slot.entries.find { it.requestCode == requestCode } ?: return false
        val tree = data?.data?.takeIf { resultCode == Activity.RESULT_OK }
        if (tree == null) {
            answerChoice("cancelled")
            return true
        }
        // Before the right is taken: a "forget" that waits behind a long copy
        // must not give it back.
        slot.newest.set(tree)
        try {
            // At once: the first right ends with this activity.
            resolver.takePersistableUriPermission(tree, READ_AND_WRITE)
        } catch (_: SecurityException) {
            slot.newest.set(null)
            answerChoice("failed")
            return true
        }
        // Also if nobody waits because Android had ended the app: the user has
        // chosen this folder.
        FILES.execute {
            val word = try {
                change(slot, tree)
                "chosen"
            } catch (_: Exception) {
                "failed"
            }
            // Not if yet another one was chosen meanwhile.
            slot.newest.compareAndSet(tree, null)
            onMainThread { answerChoice(word) }
        }
        return true
    }

    private fun answerChoice(word: String) {
        val waiting = request
        request = null
        waiting?.success(word)
    }

    // Which folder.

    private fun chosen(slot: Slot): Uri? = store.getString(slot.tree, null)?.let(Uri::parse)

    /** Stores the folder, or none, and gives back every right nobody needs now. */
    private fun change(slot: Slot, tree: Uri?) {
        val edit = store.edit().remove(slot.tree).remove(slot.folderName)
        if (slot == Slot.BACKUP) {
            chosen(slot)?.let(::removeUnfinished)
            edit.remove(UNFINISHED)
        }
        if (tree != null) {
            edit.putString(slot.tree, tree.toString()).putString(slot.folderName, nameOf(tree))
        }
        if (!edit.commit()) throw IOException("The choice can't be stored")
        val needed = Slot.entries.flatMap { listOf(chosen(it), it.newest.get()) }
        for (right in resolver.persistedUriPermissions) {
            if (right.uri in needed) continue
            try {
                resolver.releasePersistableUriPermission(right.uri, READ_AND_WRITE)
            } catch (_: SecurityException) {
                // Already given back.
            }
        }
    }

    private fun nameOf(tree: Uri): String {
        val id = DocumentsContract.getTreeDocumentId(tree)
        // The whole storage: Android calls it "0" or "1A2B-3C4D" here, and by
        // a real name in its settings.
        if (tree.authority == PHONE_AND_CARDS && id.endsWith(":")) {
            val storage = app.getSystemService(Context.STORAGE_SERVICE) as StorageManager
            val volume = storage.storageVolumes.find {
                id == if (it.isPrimary) "primary:" else "${it.uuid}:"
            }
            volume?.getDescription(app)?.let { return it }
        }
        return nameOfDocument(folder(tree)) ?: id.substringAfterLast('/').substringAfterLast(':')
    }

    private fun nameOfDocument(document: Uri): String? = try {
        resolver.query(document, arrayOf(Document.COLUMN_DISPLAY_NAME), null, null, null)?.use {
            if (it.moveToFirst()) it.getString(0) else null
        }
    } catch (_: Exception) {
        null
    }

    // The files.

    private fun files(tree: Uri): List<Entry> {
        val children = DocumentsContract.buildChildDocumentsUriUsingTree(
            tree,
            DocumentsContract.getTreeDocumentId(tree),
        )
        val columns = arrayOf(
            Document.COLUMN_DOCUMENT_ID,
            Document.COLUMN_DISPLAY_NAME,
            Document.COLUMN_MIME_TYPE,
            Document.COLUMN_SIZE,
        )
        val found = mutableListOf<Entry>()
        val rows = resolver.query(children, columns, null, null, null)
            ?: throw IOException("The folder gives no list")
        rows.use {
            if (it.extras.getBoolean(DocumentsContract.EXTRA_LOADING) ||
                it.extras.getString(DocumentsContract.EXTRA_ERROR) != null
            ) {
                throw IOException("The list is not complete")
            }
            while (it.moveToNext()) {
                if (it.getString(2) == Document.MIME_TYPE_DIR) continue
                val uri = DocumentsContract.buildDocumentUriUsingTree(tree, it.getString(0))
                val size = if (it.isNull(3)) null else it.getLong(3)
                found.add(Entry(uri, it.getString(1) ?: continue, size))
            }
        }
        // A folder that is no longer one gives an empty list on some versions.
        if (!isFolderThere(tree)) throw IOException("The folder is not there")
        return found
    }

    private fun write(tree: Uri, name: String, from: File) {
        // On most storage "A.zip" and "a.zip" are the same file.
        if (files(tree).any { it.name.equals(name, ignoreCase = true) }) {
            throw IOException("There is already a file with this name")
        }
        // Nobody else has this name, so it is safe to delete later.
        val partName = "$name.${UUID.randomUUID().toString().take(8)}.part"
        if (!store.edit().putString(UNFINISHED, partName).commit()) {
            throw IOException("The app's own storage takes nothing")
        }
        // Every document of ours; the last one is the file at the end.
        var ours: Uri? = null
        try {
            val part = DocumentsContract.createDocument(
                resolver,
                folder(tree),
                "application/octet-stream",
                partName,
            ) ?: throw IOException("The folder makes no new file")
            ours = part
            if (nameOfDocument(part) != partName) {
                throw IOException("The folder does not take this name")
            }
            val sent = FileInputStream(from).use { input ->
                val place = resolver.openFileDescriptor(part, "w")
                    ?: throw IOException("The new file can't be opened")
                place.use {
                    val output = FileOutputStream(it.fileDescriptor)
                    val digest = digest(input, output::write)
                    writeThrough(it)
                    digest
                }
            }
            if (!digestOf(part).contentEquals(sent)) {
                throw IOException("The file is not complete at its new place")
            }

            var failure: Exception? = null
            val renamed = try {
                DocumentsContract.renameDocument(resolver, part, name)
            } catch (error: Exception) {
                failure = error
                null
            }
            if (renamed != null) ours = renamed
            // The answer can be lost although the file has its name, and some
            // places turn a name that is taken into "name (1)".
            val now = files(tree)
            val placed = now.find { it.name == name }
            if (placed == null || now.any { it.name == partName } ||
                !digestOf(placed.uri).contentEquals(sent)
            ) {
                throw IOException("The file did not get its name", failure)
            }
        } catch (error: Exception) {
            ours?.let(::remove)
            throw error
        } finally {
            removeUnfinished(tree)
        }
    }

    private fun read(tree: Uri, name: String, to: File) {
        val entry = find(tree, name)
        val part = File("${to.path}.part")
        try {
            FileOutputStream(part).use { output ->
                open(entry.uri).use { it.copyTo(output, BUFFER) }
                output.fd.sync()
            }
            if (entry.size != null && part.length() != entry.size) {
                throw IOException("The file came with ${part.length()} of ${entry.size} bytes")
            }
            if (!part.renameTo(to)) throw IOException("The copy can't get its name")
        } finally {
            part.delete()
        }
    }

    private fun delete(tree: Uri, name: String) {
        val entry = find(tree, name)
        val failure = remove(entry.uri)
        if (files(tree).any { it.name == name }) {
            throw IOException("The file is still there", failure)
        }
    }

    private fun find(tree: Uri, name: String): Entry = files(tree).find { it.name == name }
        ?: throw Problem("noSuchFile", "There is no file with this name")

    /** Whether it worked is for the caller to look; this only says why not. */
    private fun remove(document: Uri): Exception? = try {
        DocumentsContract.deleteDocument(resolver, document)
        null
    } catch (error: Exception) {
        error
    }

    /** What is left if the app was ended while it wrote. */
    private fun removeUnfinished(tree: Uri) {
        val name = store.getString(UNFINISHED, null) ?: return
        try {
            files(tree).find { it.name == name }?.let {
                remove(it.uri)
                if (files(tree).any { left -> left.name == name }) return
            }
            store.edit().remove(UNFINISHED).commit()
        } catch (_: Exception) {
            // The next time.
        }
    }

    /** A full place is sometimes only noticed here, not while writing. */
    private fun writeThrough(place: ParcelFileDescriptor) {
        try {
            Os.fsync(place.fileDescriptor)
        } catch (error: ErrnoException) {
            // Not possible where the file goes straight to another app.
            if (error.errno != OsConstants.EINVAL && error.errno != OsConstants.ENOSYS) throw error
        }
    }

    private fun open(document: Uri): InputStream = resolver.openInputStream(document)
        ?: throw IOException("The file can't be opened")

    private fun digestOf(document: Uri): ByteArray = open(document).use { digest(it) }

    private fun digest(
        input: InputStream,
        also: (ByteArray, Int, Int) -> Unit = { _, _, _ -> },
    ): ByteArray {
        val digest = MessageDigest.getInstance("SHA-256")
        val buffer = ByteArray(BUFFER)
        while (true) {
            val count = input.read(buffer)
            if (count < 0) return digest.digest()
            also(buffer, 0, count)
            digest.update(buffer, 0, count)
        }
    }

    private fun folder(tree: Uri): Uri = DocumentsContract.buildDocumentUriUsingTree(
        tree,
        DocumentsContract.getTreeDocumentId(tree),
    )

    private fun isFolderThere(tree: Uri): Boolean = try {
        resolver.query(folder(tree), arrayOf(Document.COLUMN_MIME_TYPE), null, null, null)?.use {
            it.moveToFirst() && it.getString(0) == Document.MIME_TYPE_DIR
        } ?: false
    } catch (_: Exception) {
        false
    }

    // Answers.

    /** Away from the screen, and one after the other. */
    private fun work(
        slot: Slot,
        result: MethodChannel.Result,
        isWriting: Boolean = false,
        task: (Uri) -> Any?,
    ) = FILES.execute {
        answer(result, slot, isWriting) {
            val tree = chosen(slot) ?: throw Problem("gone", "No folder is chosen")
            // Where the user only looks, the app never wrote anything.
            if (slot == Slot.BACKUP) removeUnfinished(tree)
            task(tree)
        }
    }

    private fun answer(
        result: MethodChannel.Result,
        slot: Slot = Slot.BACKUP,
        isWriting: Boolean = false,
        task: () -> Any?,
    ) {
        try {
            val value = task()
            onMainThread { result.success(if (value == Unit) null else value) }
        } catch (error: Exception) {
            // Not only IOException: the folder belongs to another app, and what
            // goes wrong there can arrive here as anything.
            val word = whyNot(error, slot, isWriting)
            onMainThread { result.error(word, error.toString(), null) }
        }
    }

    private fun whyNot(error: Exception, slot: Slot, isWriting: Boolean): String {
        if (error is Problem) return error.word
        // While reading, it is the app's own storage that is full.
        if (isWriting && isFull(error)) return "full"
        val tree = chosen(slot) ?: return "failed"
        val hasRight = resolver.persistedUriPermissions.any {
            it.uri == tree && it.isReadPermission && it.isWritePermission
        }
        if (!hasRight) return "gone"
        if (isFolderThere(tree)) return "failed"
        // Android's part for files may only have been starting again.
        Thread.sleep(1000)
        return if (isFolderThere(tree)) "failed" else "gone"
    }

    private fun isFull(error: Throwable): Boolean = generateSequence(error) { it.cause }.any {
        (it is ErrnoException && (it.errno == OsConstants.ENOSPC || it.errno == OsConstants.EDQUOT)) ||
            // From the app that makes the file only the words arrive.
            it.message?.contains(Os.strerror(OsConstants.ENOSPC)) == true
    }

    private fun onMainThread(task: () -> Unit) {
        Handler(Looper.getMainLooper()).post(task)
    }

    private companion object {
        const val READ_AND_WRITE =
            Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
        const val PHONE_AND_CARDS = "com.android.externalstorage.documents"
        const val UNFINISHED = "unfinished"
        const val BUFFER = 64 * 1024

        /** One for the whole app, also if Android makes a new activity. */
        val FILES = Executors.newSingleThreadExecutor { Thread(it, "backup folder") }
    }
}
