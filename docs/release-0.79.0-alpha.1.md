# Omnialldoc 0.79.0

## What's New

- Set spacing above or below a paragraph in the DOCX editor. WordCraft writes the values into the DOCX file, and the same controls work on Android, Windows and Linux.
- The document worker prepares immutable previews before sending them to Flutter, reducing work on the interface thread. Android streams the bundled OCR files to storage instead of loading them into Dart memory.
- Updated the PP-OCRv6 Medium Cyrillic recognizer. On a sample of 100 difficult Russian text crops, the new recognizer read 68 exactly versus 64 with the previous revision. This comparison measures cropped text recognition on a Linux CPU.
- Android CI covers API 36 and a 16 KB API 37 system image.

## Upgrading

Install the signed Android ARM64 APK over the previous release to keep your workspace. On Windows and Linux, extract the portable archive and move the previous `Omnialldoc-data` folder beside the new executable after closing the old app.

## Known Limitations

- Desktop scanning opens image files from disk. Dictation requires a working microphone.
- Linux packages target Ubuntu 22.04 or a compatible GTK 3 desktop.
