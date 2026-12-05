# Document capture in Omnialldoc

The plus menu opens the camera or photo picker, then shows a review screen. The user can correct text and fields before exporting. Blank files start from the format cards on Home.

| Input | Recognition | Result |
| --- | --- | --- |
| Camera or photo library | Bundled Russian and English Tesseract models, in the existing image OCR worker | Editable text |
| Russian internal passport with readable machine-readable lines | Local cropped OCR and check digits | Editable passport fields |
| Current PDF page or all pages | PDFCraft extracts the existing text layer. Scanned pages use the bundled Russian and English OCR models. | Copy text or save UTF-8 TXT |
| Photo sent to a configured server | RussianDocsOCR through its in-memory recognition API | Editable fields with a review hint for low confidence |

The review screen can copy text or save UTF-8 TXT. In PDF, open the file menu and choose **Extract text**. Excel exports field names and values in two columns, or one line per row for text. Rust writes the values as literal strings in one pass. Word opens an editable document. A passport goes to editable fields after its machine-readable line passes the check digits. Inspect the exported values against the photo.

## RussianDocsOCR

Use a trusted deployment of [RussianDocsOCR](https://github.com/protei300/RussianDocsOCR), with its model pack installed, an operator API key and `PROCESSING_MODE=memory`. Put it behind HTTPS with a certificate accepted by the phone. Enter the origin and key in the **Russian document fields** dialog. Omnialldoc checks `/api/v1/auth/config` before posting the resized PNG to `/api/v1/recognize`. Redirects are refused. Ordinary photo OCR and microphone audio are processed on the device. The chosen provider and its model pack are managed separately from the Android APK. See the [upstream in-memory API](https://github.com/protei300/RussianDocsOCR/blob/8dcd35a0406dd94d3ea2f1a54a60398ddec07025/docs/in-memory.md).

The local internal-passport reader handles the two machine-readable lines. RussianDocsOCR remains available through the configured server for broader document types and fields such as the issuing authority name.

## Dictation in Word

Open a document in Word and tap the microphone. Download the 242 MB GigaAM-v4 model once, then start dictation. The same model handles Russian and English. Dictation runs in one session until you stop. The preview refreshes while you speak. Pause briefly between phrases for the clearest boundaries. Review the transcript before inserting at the cursor or over the selection. Insertion is one undoable edit.

Omnialldoc uses GigaAM-v4 as its only dictation engine. Dart captures PCM from the platform microphone and runs the pinned [GigaAM-v4 CTC E2E INT8 export](https://k2-fsa.github.io/sherpa/onnx/pretrained_models/offline-ctc/nemo/gigaam-v4.html) in a worker isolate through sherpa-onnx. The offline model receives short utterances split at pauses, or at the model window limit during uninterrupted speech. Silent fragments are skipped. Microphone audio is held in memory and processed locally. The dialog also lets you remove the downloaded model.

The public name is Omnialldoc. The existing GitHub update endpoint, Android package ID and signing certificate are preserved for upgrades. Published previews have an Omnialldoc download name and an identical compatibility asset for installed updaters.
