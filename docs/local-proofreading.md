# Local proofreading in Word

Edit an editable paragraph and open **Review → Offline proofreading**. The
tool uses the selected text, or the current paragraph when the selection is
empty. It accepts Russian and English text, including mixed passages up to
600 UTF-16 code units and 1,024 UTF-8 bytes. Review the suggestion before applying
it. Undo works through the editor's document history. Unchanged text keeps its
original Word formatting.

The optional [Qwen3.5-2B Q4_K_M model](https://huggingface.co/SoAIHQ/Qwen3.5-2B-GGUF)
takes 1.31 GB. Omnialldoc downloads the pinned model only after the user requests it,
verifies its SHA-256 and stores it in its private workspace. The same dialog can
remove the model. Generation opens the local file with the CPU build of
[llamadart](https://github.com/leehack/llamadart) and llama.cpp. It requires no
account or inference service. Suggestions that alter numeric expressions or
currency symbols are rejected. Names, meaning and punctuation still need review.

The proofreading model handles text. Photo and scanned PDF recognition use the
existing OCR path. GigaAM-v4 is being evaluated separately for bilingual
streaming dictation. The upstream [streaming ONNX example](https://github.com/salute-developers/GigaAM#onnx-export-and-inference)
provides a way to evaluate the model without embedding Python in Android.
