# Document scanning and offline models

Install the signed scan pack from the same build as the APK. In **Settings → Offline models**, choose **Install a pack from a file** and select `Omnialldoc-scan-model.zip`. The app verifies the publisher's signature, file sizes and SHA-256 hashes before activating the pack. The model files occupy approximately 1.95 GB. Installation needs space for the selected archive, the app's temporary copy and the extracted model files.

The scanner opens the camera directly over the workspace. **Choose photo** is in the same sheet. Camera photos, imported images and raster PDF pages use the same offline PaddleOCR-VL-1.8 pipeline. The layout detector locates page regions and their reading order. The recognizer reads text and tables from perspective-corrected regions. PDF pages with an existing text layer can export that text directly.

In the scanner, edit the text or the detected document fields before exporting. Passports with a readable machine-readable zone can produce checksum-verified numeric fields. Other explicit label-value pairs are shown for review. **Open in Excel** sends detected table cells to separate columns. Values such as `001234` remain literal strings. **Open in Word**, **Save TXT** and copy use the reviewed text or fields.

## Updating offline models

`assets/offline-models.json` pins the layout detector, paired GGUF files, dictation weights and upstream notices. Update a compatible pack by reviewing the weights, sources, byte counts, digests and licenses together. Stage the scan files with `python tools/offline_models.py --include-scan` and export with `python tools/offline_models.py --export-packs path/to/packages`. Sign the archive with the certificate matching the APK. Changes to the model interface require an updated adapter and an Android check.

GigaAM dictation is included in the APK. The offline models settings also allow a compatible, signed replacement dictation pack to be installed.
