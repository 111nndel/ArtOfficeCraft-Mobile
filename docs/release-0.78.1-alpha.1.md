# Omnialldoc 0.78.1

## What's New

- Removed the optional Word proofreading feature and its inference runtime. The app clears the old model download from its private workspace on startup.
- Word dictation uses GigaAM-v4. Photo and PDF text recognition use PP-OCR, and supported document fields use RussianDocsOCR. All three work locally.
- The Android update retains the existing package identity and signing certificate.

## Upgrading

Install the signed APK over the previous public app to keep the workspace. For Windows and Linux, extract the full portable archive, close the previous copy, and move `Omnialldoc-data` to the new folder.

## Known Limitations

- The Android APK targets ARM64. Linux targets Ubuntu 22.04 or a compatible GTK 3 desktop.
- Desktop scanning uses image files. Desktop dictation depends on the host microphone setup.
- Field recognition depends on the document type and photo quality. Check extracted values before export.
