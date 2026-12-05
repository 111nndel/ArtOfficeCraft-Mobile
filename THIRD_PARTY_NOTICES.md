# Third-party licenses and attribution

This is an independent community project. It is NOT affiliated with, sponsored,
certified, or endorsed by Microsoft, the ArtCraft Team, or the original Rust
project authors. Their names identify dependencies and document formats.
No third-party official logos or installers are distributed here.

This repository stores our Flutter, FFI and integration source, not copies
of the four upstream source trees. The source updater retrieves tagged commits
directly from their original public repositories.

| Dependency | Original authors | License | Source |
| --- | --- | --- | --- |
| WordCraft | ArtCraft Team and WordCraft contributors | MIT or Apache-2.0 | https://github.com/storytold/wordcraft |
| GridCraft | ArtCraft Team and GridCraft contributors | MIT or Apache-2.0 | https://github.com/storytold/gridcraft |
| DeckCraft | ArtCraft Team and DeckCraft contributors | MIT or Apache-2.0 | https://github.com/storytold/deckcraft |
| PDFCraft | ArtCraft Team and PDFCraft contributors | MIT or Apache-2.0 | https://github.com/storytold/pdfcraft |

Exact revisions are recorded in upstream/engines.lock.json.

The offline OCR and dictation artifacts are pinned in
`assets/offline-models.json`, including their upstream origins and the digests
of their license and notice files. The app includes these texts in its licenses.

| Bundled artifact | Terms and provenance |
| --- | --- |
| PP-OCRv5 Mobile detection and East Slavic recognition | Apache-2.0, PaddlePaddle's published ONNX exports and the matching alphabet |
| RussianDocsOCR Latin recognizer and configuration | MIT grant from the copyright holder's pinned source and NOTICE. The same bytes are listed in its model lock under `models-v4`, whose historical tag carries Apache-2.0. |
| GigaAM-v4 CTC E2E INT8 and tokens | MIT, GigaAM authors' model and ai-babai's pinned ONNX export |
| ONNX Runtime 1.28.2 in sherpa-onnx 2.0.3 | MIT and upstream third-party notices from revision `33ca9628233dc8f002435e868d4c2e9f82766ca1`, identified by the Android binary's embedded build metadata |

Copies of each upstream NOTICE, LICENSE-MIT, and LICENSE-APACHE from pinned
revisions are included in licenses/upstream/. Selected crates from all four
engines are compiled into Android binaries. A binary release must include all required license
and notice text, including for transitive dependencies actually bundled.
Asset, font, and icon licensing must be re-audited whenever included.

Flutter, Dart and flutter_file_dialog are separately licensed components;
consult their respective licenses and resolved dependency manifests.
Rust package dependencies are described in native/artoffice_core/Cargo.lock.
`tools/collect_rust_licenses.py` collects the resolved Android Rust dependencies'
license and notice texts into `assets/legal/rust-licenses.json`. This file is
bundled in the APK and exposed through the About / Licenses screen. The collector
fails if a resolved package has no license text. Flutter's normal license registry
also remains available.
Before any binary production release, review a complete dependency license
report. No user-supplied video, proprietary Microsoft resources, ArtCraft
branding, or original third-party installers are bundled in this source repository.

The original integration code is distributed under the repository's MIT LICENSE.
This does not override any third-party copyright or trademark requirements.

RaTeX 0.1.14 (ratex-font/layout/lexer/parser/types) is introduced by GridCraft's
math support. Published crates omit their standalone license files. Exact source
commit `08cae05377938391117913ca4f278e6a3ffb6a8a` provides the MIT license and font
notices copied verbatim under `licenses/third-party/ratex-0.1.14/`.
`overrides.json` binds these supplemental texts to the exact package versions,
repository, declared license, Cargo VCS commit and SHA-256 of each text. Unknown
versions/sources still fail license collection; collection stays offline.
