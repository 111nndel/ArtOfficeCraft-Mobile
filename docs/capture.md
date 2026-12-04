# Document capture in Omnialldoc

The plus menu opens the camera or photo picker, then shows a review screen. The user can correct text and fields before exporting. Blank files start from the format cards on Home.

| Input | Recognition | Result |
| --- | --- | --- |
| Camera or photo library | Bundled Russian and English Tesseract models, in the existing image OCR worker | Editable text |
| Photo sent to a configured server | RussianDocsOCR through its in-memory recognition API | Editable fields with a review hint for low confidence |

Excel exports field names and values in two columns, or one line per row for text. Rust writes the values as literal strings in one pass. Word opens an editable document. The HTML report is generated from `assets/capture/record.html`, escapes all recognized text, and works without external images, fonts or scripts.

## RussianDocsOCR

Use a trusted deployment of [RussianDocsOCR](https://github.com/protei300/RussianDocsOCR), with its model pack installed, an operator API key and `PROCESSING_MODE=memory`. Put it behind HTTPS with a certificate accepted by the phone. Enter the origin and key in the **Russian document fields** dialog. Omnialldoc checks `/api/v1/auth/config` before posting the resized PNG to `/api/v1/recognize`. Redirects are refused. No transport is used for ordinary photo OCR or dictation. The chosen provider and its model pack are managed separately from the Android APK. See the [upstream in-memory API](https://github.com/protei300/RussianDocsOCR/blob/8dcd35a0406dd94d3ea2f1a54a60398ddec07025/docs/in-memory.md).

An Android-native port of the structured model pipeline would need ARM64 inference, model and third-party license accounting, and tests on representative photos. The upstream MIT models are hundreds of megabytes, making a separately installed model pack a better fit for a future device-only implementation.

## Dictation in Word

The microphone in the Word toolbar opens a review panel attached to the current document. Select Russian or English, then start listening. Partial text appears when Android provides it. Final text can be edited before insertion at the cursor or replacement of a selection. The insertion is one undoable Word edit. Dictation uses the installed on-device service on Android 12 or newer.

GigaAM-v4 is a candidate for the same Word input flow. A mobile implementation would process microphone audio locally and supply incremental and final transcripts to the editor. RussianDocsOCR stays with document capture and receives photos only through its explicitly configured service flow.

The public name is Omnialldoc. The existing GitHub update endpoint, Android package ID and signing certificate are preserved for upgrades. Published previews have an Omnialldoc download name and an identical compatibility asset for installed updaters.
