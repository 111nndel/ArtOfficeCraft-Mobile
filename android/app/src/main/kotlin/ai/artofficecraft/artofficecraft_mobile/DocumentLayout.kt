package ai.artofficecraft.artofficecraft_mobile

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import java.io.File
import java.nio.FloatBuffer

/** PP-DocLayoutV4 reads normalized RGB and returns source-image quadrilaterals. */
internal object DocumentLayout {
    private const val SIDE = 800
    private val labels = listOf(
        "abstract", "algorithm", "aside_text", "chart", "content", "display_formula",
        "doc_title", "figure_title", "footer", "footer_image", "footnote", "formula_number",
        "header", "header_image", "image", "inline_formula", "number", "paragraph_title",
        "reference", "reference_content", "seal", "table", "text", "vertical_text", "vision_footnote",
    )
    private val pictureLabels = setOf("image", "footer_image", "header_image")
    private val revisionPattern = Regex("[a-f0-9]{32}")
    private data class Region(val label: String, val query: Int, val points: List<Double>)

    fun read(context: Context, revision: String, photo: ByteArray): List<Map<String, Any>> {
        require(revisionPattern.matches(revision))
        val model = File(context.filesDir, "workspace/model-packs/scan/$revision/files/layout.onnx")
        require(model.isFile)
        val image = requireNotNull(BitmapFactory.decodeByteArray(photo, 0, photo.size))
        val width = image.width
        val height = image.height
        val pixels = try {
            require(width.toLong() * height in 1L..5_000_000L)
            val scaled = Bitmap.createScaledBitmap(image, SIDE, SIDE, true)
            try {
                IntArray(SIDE * SIDE).also { scaled.getPixels(it, 0, SIDE, 0, 0, SIDE, SIDE) }
            } finally {
                if (scaled !== image) scaled.recycle()
            }
        } finally {
            image.recycle()
        }
        val rgb = FloatArray(pixels.size * 3)
        for ((index, color) in pixels.withIndex()) {
            rgb[index] = ((color ushr 16) and 255) / 255f
            rgb[index + pixels.size] = ((color ushr 8) and 255) / 255f
            rgb[index + 2 * pixels.size] = (color and 255) / 255f
        }
        val environment = OrtEnvironment.getEnvironment()
        OrtSession.SessionOptions().use { options ->
            options.setIntraOpNumThreads(2)
            options.setSessionLogLevel(ai.onnxruntime.OrtLoggingLevel.ORT_LOGGING_LEVEL_ERROR)
            environment.createSession(model.absolutePath, options).use { session ->
                OnnxTensor.createTensor(environment, FloatBuffer.wrap(rgb), longArrayOf(1, 3, SIDE.toLong(), SIDE.toLong())).use { input ->
                    val shape = longArrayOf(1, 2)
                    OnnxTensor.createTensor(environment, FloatBuffer.wrap(floatArrayOf(SIDE.toFloat(), SIDE.toFloat())), shape).use { resized ->
                        val scale = floatArrayOf(SIDE.toFloat() / height, SIDE.toFloat() / width)
                        OnnxTensor.createTensor(environment, FloatBuffer.wrap(scale), shape).use { factors ->
                            session.run(mapOf("image" to input, "im_shape" to resized, "scale_factor" to factors)).use { output ->
                                return decode(output, width, height)
                            }
                        }
                    }
                }
            }
        }
    }

    @Suppress("UNCHECKED_CAST")
    private fun decode(output: OrtSession.Result, width: Int, height: Int): List<Map<String, Any>> {
        val boxes = output[0].value as Array<FloatArray>
        val queries = (output[2].value as Array<LongArray>).single()
        val precedence = (output[3].value as Array<Array<FloatArray>>).single()
        val seen = mutableSetOf<Int>()
        val regions = boxes.mapIndexedNotNull { index, box ->
            val label = labels.getOrNull(box[0].toInt())
            val query = queries[index].toInt()
            if (label == null || box[1] < .32f || !seen.add(query) ||
                label in pictureLabels) return@mapIndexedNotNull null
            val points = box.drop(2).mapIndexed { coordinate, value ->
                (value.toDouble() / (if (coordinate % 2 == 0) width else height)).coerceIn(0.0, 1.0)
            }
            if (points.any { !it.isFinite() }) null else Region(label, query, points)
        }.take(100)
        // Rank with the model's pairwise precedence scores. Use page position for ties.
        return regions.sortedWith(compareByDescending<Region> { region ->
            regions.count { it !== region && precedence[region.query][it.query] > 0f }
        }.thenBy { it.points[1] }.thenBy { it.points[0] }).map {
            mapOf("label" to it.label, "quad" to it.points)
        }
    }
}
