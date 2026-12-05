# Document capture in Omnialldoc

The scanner button opens the Recognition menu. Choose **Take document photo** to start capture. The review screen also offers **Choose photo** and allows text and fields to be corrected before exporting. Blank files start from the format cards on Home.

| Input | Recognition | Result |
| --- | --- | --- |
| Camera or photo library | Bundled PP-OCRv5 detection and Russian/English text recognition, in the existing image OCR worker | Editable text |
| Russian internal passport or ICAO TD3 passport with readable machine-readable lines | Local cropped OCR and check digits | Editable passport fields |
| Current PDF page or all pages | PDFCraft extracts the existing text layer. Scanned pages use the bundled Russian and English OCR models. | Copy text or save UTF-8 TXT |

The review screen can copy text or save UTF-8 TXT. In PDF, open the file menu and choose **Extract text**. Excel exports field names and values in two columns, or one line per row for text. Rust writes the values as literal strings in one pass. Word opens an editable document. A passport goes to editable fields after its machine-readable line passes the check digits. Inspect the exported values against the photo.

## RussianDocsOCR

The bundled Latin model from [RussianDocsOCR](https://github.com/protei300/RussianDocsOCR) reads the two machine-readable lines on Russian internal and ICAO TD3 passports. Omnialldoc checks the printed digits before displaying document fields. Names remain marked for review because their line has no check digit. Other photos use the bilingual page reader and return editable text. The full RussianDocsOCR form-classification and field-detection pipeline is outside this build.

## Dictation in Word

Open a document in Word and tap the microphone. Prepare the bundled GigaAM-v4 model once, then start dictation. The app shows the space needed to unpack the current model. The same model handles Russian and English. Dictation runs in one session until you stop. The preview refreshes while you speak. Pause briefly between phrases for the clearest boundaries. Review the transcript before inserting at the cursor or over the selection. Insertion is one undoable edit.

Omnialldoc uses GigaAM-v4 as its only dictation engine. Dart captures PCM from the platform microphone and runs the pinned [GigaAM-v4 CTC E2E INT8 export](https://k2-fsa.github.io/sherpa/onnx/pretrained_models/offline-ctc/nemo/gigaam-v4.html) in a worker isolate through sherpa-onnx. The offline model receives short utterances split at pauses, or at the model window limit during uninterrupted speech. Silent fragments are skipped. Microphone audio is processed locally. Completed PCM windows waiting for inference use temporary app-local files, deleted after decoding or closing the session, so a slow recognizer does not stop the microphone or accumulate an unbounded RAM queue. A dictated Word paragraph is bounded by the document editor; an oversized transcript remains available for editing or copying. The dialog also lets you remove the unpacked copy to free space.

The public name is Omnialldoc. The existing GitHub update endpoint, Android package ID and signing certificate are preserved for upgrades. Published previews have an Omnialldoc download name and an identical compatibility asset for installed updaters.

## Updating model assets

`assets/offline-models.json` pins the PP-OCR detector, recognizer and alphabet, the RussianDocsOCR Latin recognizer and its configuration, and the GigaAM dictation model and tokens. To update a compatible pack, edit its source, artifact URLs, byte counts, SHA‑256 digests and attribution together. Update paired files together when the new version changes their layout. `python tools/offline_models.py` stages the files before a build. CI checks the exact manifest and the asset bytes inside the APK. The app validates the unpacked files locally before use. New architectures or tensor contracts require an adapter change and a fresh on-device comparison before release.

In Android, open **Settings → Offline models** and install a model ZIP from the release assets. You can copy the file to an offline device before importing it. Omnialldoc verifies the signature against its installed application's signer, checks the model format and each file's hash, and activates the pack after validation. The restore button switches the selected feature back to its bundled model. Unused pack revisions are cleaned when the app process next starts.

`python tools/offline_models.py --export-packs build/model-packs` prepares model ZIPs. The release signing job signs each with the same certificate as the APK.
