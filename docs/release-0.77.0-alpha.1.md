# Omnialldoc 0.77.0 alpha

## What's New

- Bilingual image and scanned PDF recognition uses bundled PP-OCRv5 models and the existing ONNX Runtime.
- Russian passport machine-readable lines use the bundled RussianDocsOCR Latin model and check-digit validation.
- Word dictation includes the GigaAM-v4 model in the APK. First-time setup works offline and requires 242 MB of free space.
- Longer dictation sessions retain audio windows locally while the recognizer catches up; fixed Russian word spacing in scans.
- Removed the server-based photo recognition option and the legacy image OCR runtime.

## Known Limitations

- Structured passport output covers fields available in the machine-readable lines. Other document types produce editable text.
- Accuracy depends on legibility, lighting, and page orientation. Review the recognized text before export.
- Dictation inserts into a single Word paragraph (64 KiB maximum); oversized transcripts remain available for review and copying.
- This preview targets Android ARM64.
