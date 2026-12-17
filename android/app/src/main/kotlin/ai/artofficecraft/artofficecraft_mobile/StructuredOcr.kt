package ai.artofficecraft.artofficecraft_mobile

import android.content.Context
import org.json.JSONArray
import java.io.File
import net.russiandocs.docproc.imaging.Io
import net.russiandocs.docproc.pipeline.Device
import net.russiandocs.docproc.pipeline.Recognizer
import net.russiandocs.docproc.pipeline.RunOptions

/** Keeps one CPU recognizer per process and takes pictures through memory only. */
internal object StructuredOcr {
    private const val ASSET_ROOT = "structured-ocr"
    private var recognizer: Recognizer? = null

    @Synchronized
    fun read(context: Context, photo: ByteArray): Map<String, Any>? {
        require(photo.size in 1..MAX_CAPTURE_BYTES)
        try {
            val engine = recognizer ?: create(context).also { recognizer = it }
            val frame = Io.decodeRgbWiping(photo) ?: return null
            try {
                return engine.run(frame, RunOptions(wipeImages = true)).use { result ->
                    val view = engine.buildViewModel(result, includeDebug = false)
                    val type = view.docType ?: return null
                    if (!view.recognised) return null
                    val fields = view.fields.mapNotNull { field ->
                        val value = (field.normalized ?: field.value)?.trim()
                        if (value.isNullOrEmpty()) null else mapOf(
                            "id" to field.name,
                            "label" to field.display,
                            "value" to value,
                            "needsReview" to (result.fieldChecks[field.name]?.status != "verified"),
                        )
                    }.toMutableList()
                    val address = view.address?.lines.orEmpty()
                        .mapNotNull { it.text?.trim()?.takeIf(String::isNotEmpty) }
                        .joinToString(" ")
                    if (address.isNotEmpty()) {
                        fields.add(mapOf("id" to "Address", "label" to "Адрес регистрации", "value" to address, "needsReview" to true))
                    }
                    if (fields.isEmpty()) null else mapOf("type" to type, "fields" to fields)
                }
            } finally {
                frame.zeroAndClose()
            }
        } finally {
            photo.fill(0)
        }
    }

    @Synchronized
    fun close() {
        val engine = recognizer
        recognizer = null
        engine?.close()
    }

    fun licenses(context: Context): List<String> =
        context.assets.list("$ASSET_ROOT/licenses").orEmpty().sorted().map { name ->
            context.assets.open("$ASSET_ROOT/licenses/$name").bufferedReader().use { it.readText() }
        }

    private fun create(context: Context): Recognizer {
        System.loadLibrary("opencv_java4")
        val root = extractModels(context)
        System.setProperty("omnialldoc.russiandocs.root", root.absolutePath)
        return Recognizer(Device.CPU, intraOpThreads = 2)
    }

    private fun extractModels(context: Context): File {
        val index = context.assets.open("$ASSET_ROOT/index.json").use { it.readBytes() }
        val version = sha256(index)
        val storage = File(context.filesDir, "structured-ocr")
        check(storage.isDirectory || storage.mkdirs())
        val target = File(storage, version)
        if (target.isDirectory) return target
        val pending = File.createTempFile("models-", ".pending", storage)
        try {
            check(pending.delete() && pending.mkdir())
            val files = JSONArray(index.toString(Charsets.UTF_8))
            for (position in 0 until files.length()) {
                val file = files.getJSONObject(position)
                val name = file.getString("path")
                require(name.startsWith("document_processing/") &&
                    name.split('/').all { it.matches(Regex("[A-Za-z0-9_.-]+")) && it !in setOf(".", "..") })
                val destination = File(pending, name)
                val parent = requireNotNull(destination.parentFile)
                check(parent.isDirectory || parent.mkdirs())
                val size = file.getLong("size")
                val expected = file.getString("sha256")
                context.assets.open("$ASSET_ROOT/$name").copyVerified(destination, size, expected)
            }
            check(pending.renameTo(target))
            storage.listFiles()?.filter { it != target }?.forEach { it.deleteRecursively() }
            return target
        } finally {
            pending.deleteRecursively()
        }
    }
}
