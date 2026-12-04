# Document capture in Omnialldoc

The plus menu opens the camera, photo picker or offline dictation. All three routes lead to a review screen. The user can correct text and individual fields before exporting. Blank files start from the format cards on Home.

| Input | Recognition | Result |
| --- | --- | --- |
| Camera or photo library | Bundled Russian and English Tesseract models, in the existing image OCR worker | Editable text |
| Photo sent to a configured server | RussianDocsOCR through its in-memory recognition API | Editable fields with a review hint for low confidence |
| Microphone | Android's on-device speech recognizer and the selected installed language | Editable text |

Excel exports field names and values in two columns, or one line per row for text. Rust writes the values as literal strings in one pass. Word opens an editable document. The HTML report is generated from `assets/capture/record.html`, escapes all recognized text, and works without external images, fonts or scripts.

## RussianDocsOCR

Use a trusted deployment of [RussianDocsOCR](https://github.com/protei300/RussianDocsOCR), with its model pack installed, an operator API key and `PROCESSING_MODE=memory`. Put it behind HTTPS with a certificate accepted by the phone. Enter the origin and key in the **Russian document fields** dialog. Omnialldoc checks `/api/v1/auth/config` before posting the resized PNG to `/api/v1/recognize`. Redirects are refused. No transport is used for ordinary photo OCR or dictation. The chosen provider and its model pack are managed separately from the Android APK. See the [upstream in-memory API](https://github.com/protei300/RussianDocsOCR/blob/8dcd35a0406dd94d3ea2f1a54a60398ddec07025/docs/in-memory.md).

An Android-native port of the structured model pipeline would need ARM64 inference, model and third-party license accounting, and tests on representative photos. The upstream MIT models are hundreds of megabytes, making a separately installed model pack a better fit for a future device-only implementation. Offline dictation currently uses Android's on-device service. Bundling a speech model such as Vosk or Whisper would make dictation independent of the installed service, at the cost of a separate model download and a device performance check.

The public name is Omnialldoc. The existing GitHub update endpoint, Android package ID and signing certificate are preserved for upgrades. Published previews have an Omnialldoc download name and an identical compatibility asset for installed updaters.
