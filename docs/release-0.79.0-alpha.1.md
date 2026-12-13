# Omnialldoc 0.79.0

## What's New

- Set spacing above or below a paragraph in the DOCX editor. WordCraft writes the values into the DOCX file, and the same controls work on Android, Windows and Linux.
- The document worker prepares immutable previews before sending them to Flutter, reducing work on the interface thread. Android streams the bundled OCR files to storage instead of loading them into Dart memory.
- Updated the PP-OCRv6 Medium Cyrillic recognizer. On 100 difficult Russian text crops, whole-line matches ignoring whitespace rose from 64 to 68. This comparison measures cropped text recognition on a Linux CPU.
- CI runs the editor, offline recognition and update scenarios on one Android API 36 emulator. APK verification checks 16 KB alignment of native libraries.

## Upgrading

Install the signed Android ARM64 APK over the previous release to keep your workspace. On Windows and Linux, extract the portable archive and move the previous `Omnialldoc-data` folder beside the new executable after closing the old app.

## Known Limitations

- Desktop scanning opens image files from disk. Dictation requires a working microphone.
- Linux packages target Ubuntu 22.04 or a compatible GTK 3 desktop.
