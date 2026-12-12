# Omnialldoc 0.78.0

## What's New

- Portable Windows x64 and Linux x64 packages join the Android ARM64 preview. The portable workspace lives in `Omnialldoc-data` next to the executable.
- Scan with the Android camera or open a photo from disk on any supported platform. The bundled OCR reads Russian and English text and extracts editable fields from supported Russian forms, including SNILS and migration cards.
- Read names, passport numbers, dates and issuing countries from readable ICAO TD3 passport lines. Review the extracted values against the source.
- Use GigaAM-v4 for local dictation in Word. Android can import signed update packs for image OCR, passport MRZ recognition and dictation.
- WordCraft 0.21.0 is included in the DOCX editor. GridCraft 0.20.0, DeckCraft 0.20.0 and PDFCraft 0.23.2 support the other editors.
- The Android APK retains the public application identity and signing certificate. The separately identified QA edition keeps its own workspace.

## Desktop Packages

- [Windows x64 portable ZIP](https://github.com/111nndel/ArtOfficeCraft-Mobile/releases/download/v0.78.0-alpha.1/Omnialldoc-Windows-x64.zip)
- [Linux x64 portable archive](https://github.com/111nndel/ArtOfficeCraft-Mobile/releases/download/v0.78.0-alpha.1/Omnialldoc-Linux-x64.tar.gz)

Extract the entire archive to a writable folder and launch the executable. Close the previous copy before moving `Omnialldoc-data` to the new folder.

## Known Limitations

- The Android build is for ARM64. Linux targets Ubuntu 22.04 or a compatible GTK 3 desktop.
- Desktop scanning uses image files. Desktop microphone capture depends on the host recording setup.
- The scanner can extract ICAO TD3 passport fields from the machine-readable lines. Other foreign documents such as visas, ID cards and driving licences use general text recognition.
- OCR accuracy depends on photo quality. Check the extracted values before export.
