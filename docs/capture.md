# Document capture in Omnialldoc

The plus menu opens the camera or photo picker, then shows a review screen. The user can correct text and fields before exporting. Blank files start from the format cards on Home.

| Input | Recognition | Result |
| --- | --- | --- |
| Camera or photo library | Bundled Russian and English Tesseract models, in the existing image OCR worker | Editable text |
| Current PDF page or all pages | PDFCraft extracts the existing text layer. Scanned pages use the bundled Russian and English OCR models. | Copy text or save UTF-8 TXT |
| Photo sent to a configured server | RussianDocsOCR through its in-memory recognition API | Editable fields with a review hint for low confidence |

The review screen can copy text or save UTF-8 TXT. In PDF, open the file menu and choose **Extract text**. Excel exports field names and values in two columns, or one line per row for text. Rust writes the values as literal strings in one pass. Word opens an editable document. The HTML report is generated from `assets/capture/record.html`, escapes all recognized text, and works without external images, fonts or scripts.

## RussianDocsOCR

Use a trusted deployment of [RussianDocsOCR](https://github.com/protei300/RussianDocsOCR), with its model pack installed, an operator API key and `PROCESSING_MODE=memory`. Put it behind HTTPS with a certificate accepted by the phone. Enter the origin and key in the **Russian document fields** dialog. Omnialldoc checks `/api/v1/auth/config` before posting the resized PNG to `/api/v1/recognize`. Redirects are refused. Ordinary photo OCR and microphone audio are processed on the device. The chosen provider and its model pack are managed separately from the Android APK. See the [upstream in-memory API](https://github.com/protei300/RussianDocsOCR/blob/8dcd35a0406dd94d3ea2f1a54a60398ddec07025/docs/in-memory.md).

An Android-native port of the structured model pipeline would need ARM64 inference, model and third-party license accounting, and tests on representative photos. The upstream MIT models are hundreds of megabytes, making a separately installed model pack a better fit for a future device-only implementation.

## Dictation in Word

Open a document in Word and tap the microphone. Download the 242 MB GigaAM-v4 model once, then start dictation. The same model handles Russian and English. Each recording lasts up to 25 seconds and the preview refreshes while you speak. Stop recording to edit the text, dictate another fragment, or insert it at the cursor or over the selection. Insertion is one undoable edit.

Omnialldoc uses GigaAM-v4 as its only dictation engine. Dart captures PCM from the platform microphone and runs the pinned [GigaAM-v4 CTC E2E INT8 export](https://k2-fsa.github.io/sherpa/onnx/pretrained_models/offline-ctc/nemo/gigaam-v4.html) in a worker isolate through sherpa-onnx. Preview updates use short intervals of recorded audio. Microphone audio is held in memory and processed locally. The dialog also lets you remove the downloaded model.

The public name is Omnialldoc. The existing GitHub update endpoint, Android package ID and signing certificate are preserved for upgrades. Published previews have an Omnialldoc download name and an identical compatibility asset for installed updaters.
