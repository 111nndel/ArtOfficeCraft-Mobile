# Document capture in Omnialldoc

The plus menu opens the camera or photo picker, then shows a review screen. The user can correct text and fields before exporting. Blank files start from the format cards on Home.

| Input | Recognition | Result |
| --- | --- | --- |
| Camera or photo library | Bundled PP-OCRv5 detection and Russian/English text recognition, in the existing image OCR worker | Editable text |
| Russian internal passport with readable machine-readable lines | Local cropped OCR and check digits | Editable passport fields |
| Current PDF page or all pages | PDFCraft extracts the existing text layer. Scanned pages use the bundled Russian and English OCR models. | Copy text or save UTF-8 TXT |

The review screen can copy text or save UTF-8 TXT. In PDF, open the file menu and choose **Extract text**. Excel exports field names and values in two columns, or one line per row for text. Rust writes the values as literal strings in one pass. Word opens an editable document. A passport goes to editable fields after its machine-readable line passes the check digits. Inspect the exported values against the photo.

## RussianDocsOCR

The bundled Latin model from [RussianDocsOCR](https://github.com/protei300/RussianDocsOCR) reads the two machine-readable lines of an internal Russian passport. Omnialldoc validates their check digits before displaying fields. Other photos use the bilingual page reader and return editable text. The full RussianDocsOCR form-classification and field-detection pipeline is outside this build.

## Dictation in Word

Open a document in Word and tap the microphone. Prepare the bundled GigaAM-v4 model once, then start dictation. The app needs 242 MB of free space to unpack the model. The same model handles Russian and English. Dictation runs in one session until you stop. The preview refreshes while you speak. Pause briefly between phrases for the clearest boundaries. Review the transcript before inserting at the cursor or over the selection. Insertion is one undoable edit.

Omnialldoc uses GigaAM-v4 as its only dictation engine. Dart captures PCM from the platform microphone and runs the pinned [GigaAM-v4 CTC E2E INT8 export](https://k2-fsa.github.io/sherpa/onnx/pretrained_models/offline-ctc/nemo/gigaam-v4.html) in a worker isolate through sherpa-onnx. The offline model receives short utterances split at pauses, or at the model window limit during uninterrupted speech. Silent fragments are skipped. Microphone audio is processed locally. Completed PCM windows waiting for inference use temporary app-local files, deleted after decoding or closing the session, so a slow recognizer does not stop the microphone or accumulate an unbounded RAM queue. A dictated Word paragraph is bounded by the document editor; an oversized transcript remains available for editing or copying. The dialog also lets you remove the unpacked copy to free space.

The public name is Omnialldoc. The existing GitHub update endpoint, Android package ID and signing certificate are preserved for upgrades. Published previews have an Omnialldoc download name and an identical compatibility asset for installed updaters.
