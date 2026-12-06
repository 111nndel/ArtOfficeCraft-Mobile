package ai.artofficecraft.artofficecraft_mobile

import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.InputStream
import java.security.DigestInputStream
import java.security.MessageDigest
import java.util.jar.JarEntry
import java.util.UUID
import java.util.jar.JarFile

private const val MAX_PACK_BYTES = 2L * 1024 * 1024 * 1024
private const val MAX_DICTATION_BYTES = 512L * 1024 * 1024
private const val MANIFEST = "model-pack.json"
private val packId = Regex("[a-zA-Z][a-zA-Z0-9]{0,23}")
private val assetName = Regex("[A-Za-z0-9][A-Za-z0-9._-]{0,79}")
private val hashString = Regex("[0-9a-f]{64}")

private fun sha256(bytes: ByteArray): String =
    MessageDigest.getInstance("SHA-256").digest(bytes).toHex()

private fun ByteArray.toHex() = joinToString("") { "%02x".format(it) }

/** Installs model data signed by the publisher of the running Android app. */
@Suppress("DEPRECATION")
internal class OfflineModelArchive(private val context: Context) {
    private val storage = File(context.filesDir, "workspace/model-packs")
    private val bundled by lazy {
        context.assets.open("flutter_assets/assets/offline-models.json")
            .bufferedReader().use { JSONObject(it.readText()).getJSONObject("packs") }
    }

    fun install(path: String) = synchronized(lock) {
        val source = File(path).canonicalFile
        require(source.path.startsWith(context.cacheDir.canonicalPath + File.separator))
        try {
            require(source.isFile && source.length() in 1L..MAX_PACK_BYTES)
            val signers = installedSigners()
            require(signers.isNotEmpty())
            JarFile(source, true).use { archive ->
                require(archive.size() in 4..40)
                val names = archive.entries().toList().map { it.name }
                require(names.size == names.toSet().size)
                val manifest = requireNotNull(archive.getJarEntry(MANIFEST))
                require(manifest.size in 1L..16_384L)
                val bytes = archive.getInputStream(manifest).use {
                    it.readBounded(manifest.size.toInt())
                }
                require(manifest.signers() == signers)
                val payload = JSONObject(bytes.toString(Charsets.UTF_8))
                require(payload.getInt("schema") == 1)
                val id = payload.getString("id")
                require(packId.matches(id))
                val base = bundled.getJSONObject(id)
                val update = payload.getJSONObject("pack")
                require(update.getString("format") == base.getString("format"))
                require(update.getString("name").length in 1..80)
                require(update.getString("license") in setOf("MIT", "Apache-2.0"))
                require(update.getString("source").startsWith("https://"))
                val files = update.getJSONArray("files").objects()
                val expected = base.getJSONArray("files").objects().map { it.fileName() }.toSet()
                require(files.size == expected.size && files.map { it.fileName() }.toSet() == expected)
                val notices = update.getJSONArray("notices").objects()
                require(notices.size in 1..12)
                val entries = files.map { "files" to it } + notices.map { "licenses" to it }
                val required = entries.map { (group, file) -> "$group/${file.fileName()}" }.toSet()
                require(required.size == entries.size && names.filterNot {
                    it == MANIFEST || it.startsWith("META-INF/")
                }.toSet() == required)
                val total = entries.sumOf { (_, file) ->
                    file.getLong("size").also { require(it in 1L..MAX_PACK_BYTES) }
                }
                require(total <= if (id == "scan") MAX_PACK_BYTES else MAX_DICTATION_BYTES)

                val root = File(storage, id)
                check(root.isDirectory || root.mkdirs())
                require(root.usableSpace >= total + 32L * 1024 * 1024)
                val revision = UUID.randomUUID().toString().replace("-", "")
                val destination = File(root, revision)
                val stage = File.createTempFile("pack-", ".pending", root)
                try {
                    check(stage.delete() && stage.mkdir())
                    for ((group, file) in entries) {
                        val folder = File(stage, group)
                        check(folder.isDirectory || folder.mkdir())
                        val name = file.fileName()
                        val size = file.getLong("size")
                        val digest = file.getString("sha256")
                        require(hashString.matches(digest))
                        val entry = requireNotNull(archive.getJarEntry("$group/$name"))
                        require(entry.size == size)
                        val hash = MessageDigest.getInstance("SHA-256")
                        DigestInputStream(archive.getInputStream(entry), hash).use { input ->
                            File(folder, name).outputStream().use { output ->
                                val buffer = ByteArray(64 * 1024)
                                var remaining = size
                                while (remaining > 0) {
                                    val count = input.read(buffer, 0, minOf(buffer.size.toLong(), remaining).toInt())
                                    require(count > 0)
                                    output.write(buffer, 0, count)
                                    remaining -= count
                                }
                                require(input.read() == -1)
                                output.fd.sync()
                            }
                        }
                        require(hash.digest().toHex() == digest)
                        require(entry.signers() == signers)
                    }
                    File(stage, MANIFEST).outputStream().use {
                        it.write(bytes)
                        it.fd.sync()
                    }
                    // Keep previous revisions intact for any existing recognition session.
                    check(stage.renameTo(destination))
                    val pending = File.createTempFile("active-", ".pending", root)
                    try {
                        pending.outputStream().use {
                            it.write(revision.toByteArray(Charsets.US_ASCII))
                            it.fd.sync()
                        }
                        check(pending.renameTo(File(root, "active")))
                    } finally {
                        pending.delete()
                    }
                    id
                } finally {
                    stage.deleteRecursively()
                }
            }
        } finally {
            source.delete()
        }
    }

    fun restore(id: String) = synchronized(lock) {
        require(packId.matches(id) && bundled.has(id))
        val pointer = File(storage, "$id/active")
        check(!pointer.exists() || pointer.delete())
    }

    fun collectInactive() {
        synchronized(lock) {
            if (collected) return
            collected = true
            storage.listFiles()?.filter { it.isDirectory && packId.matches(it.name) }?.forEach { group ->
                if (!bundled.has(group.name)) {
                    group.deleteRecursively()
                    return@forEach
                }
                val active = File(group, "active").takeIf { it.isFile && it.length() == 32L }?.readText()
                group.listFiles()?.filter { it.name != active && it.name != "active" }
                    ?.forEach { it.deleteRecursively() }
            }
        }
    }

    private fun installedSigners(): Set<String> {
        val flags = if (Build.VERSION.SDK_INT >= 28) PackageManager.GET_SIGNING_CERTIFICATES
            else PackageManager.GET_SIGNATURES
        val info = context.packageManager.getPackageInfo(context.packageName, flags)
        val signers = if (Build.VERSION.SDK_INT >= 28) info.signingInfo?.apkContentsSigners
            else info.signatures
        return signers?.map { sha256(it.toByteArray()) }?.toSet().orEmpty()
    }

    private fun JSONArray.objects() = (0 until length()).map { getJSONObject(it) }

    private fun JarEntry.signers(): Set<String> = codeSigners?.map {
        sha256(it.signerCertPath.certificates.first().encoded)
    }?.toSet().orEmpty()

    private fun JSONObject.fileName(): String =
        getString("path").substringAfterLast('/').also { require(assetName.matches(it)) }

    private fun InputStream.readBounded(size: Int): ByteArray {
        val data = ByteArray(size)
        var offset = 0
        while (offset < size) {
            val count = read(data, offset, size - offset)
            require(count > 0)
            offset += count
        }
        require(read() == -1)
        return data
    }

    private companion object {
        val lock = Any()
        var collected = false
    }
}
