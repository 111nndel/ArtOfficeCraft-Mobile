# Omnialldoc 0.76.0

## What's New

- Omnialldoc is the new application name. The preview keeps its Android package and signing identity so existing installations can update in place.
- The plus menu opens the camera and photo picker. Blank DOCX, XLSX, PPTX and PDF files are available from the home cards.
- Dictate in Russian or English in Word using GigaAM-v4 on the device. Review and edit the transcript before inserting it at the cursor or replacing the selection.
- Recognize text from photos locally. Copy it, save as TXT, or open the result in Excel or Word. Excel stores recognized values as text, including identifiers that begin with zeros.
- Russian internal passports with readable machine-readable lines can be scanned locally into editable fields.
- Extract text from the current PDF page or the entire file. The app uses the PDF text layer when available and runs OCR on scanned pages. The result can be copied or saved as UTF-8 TXT.
- A separately hosted RussianDocsOCR server can supply structured fields from Russian documents. The app checks for in-memory processing before sending a photo to the chosen HTTPS server.
- The DOCX engine is based on WordCraft 0.20.1.

## Known Limitations

- The Android preview targets ARM64 devices.
- Dictation requires a one-time 242 MB model download.
- Structured Russian document fields require a RussianDocsOCR server with models installed. Photo text recognition works with the bundled OCR engine.
