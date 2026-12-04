# Omnialldoc 0.76.0

## What's New

- Omnialldoc is the new application name. The preview keeps its Android package and signing identity so existing installations can update in place.
- The plus menu opens the camera and photo picker. Use the microphone in Word to dictate into the current document. Blank DOCX, XLSX, PPTX and PDF files are available from the home cards.
- Recognize ordinary text from photos locally. Correct the result and open it in Excel or Word, or save a standalone HTML report. Excel stores recognized values as text, including identifiers that begin with zeros.
- A separately hosted RussianDocsOCR server can supply structured fields from Russian documents. The app checks for in-memory processing before sending a photo to the chosen HTTPS server.

- The DOCX engine is based on WordCraft 0.20.1.

## Known Limitations

- The Android preview targets ARM64 devices.
- Offline dictation requires Android 12 or newer, a compatible on-device speech service, and the selected language installed on the device.
- Structured Russian document fields require a RussianDocsOCR server with models installed. Photo text recognition works with the bundled OCR engine.
