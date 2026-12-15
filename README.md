# Omnialldoc

An independent offline office preview for Android ARM64, Windows x64 and Linux x64. Flutter provides the interface and Rust engines handle DOCX, XLSX, PPTX and PDF.

**Current source version — 0.83.0.**

[Download previews](https://github.com/111nndel/ArtOfficeCraft-Mobile/releases)
· [Portable desktop instructions](docs/desktop-portable.txt)
· [Contribute or fork this app](CONTRIBUTING.md)

On Windows and Linux, extract the portable archive to a writable folder and launch the bundled application. The `Omnialldoc-data` folder stores working copies and settings next to the executable. Close the app before moving that folder to a new release.

English and Russian UI follow the Android language, with a persisted override in
Settings. Spreadsheets support pinch zoom and pan; PDF opens at page width in the
full available canvas, with optional thumbnails and fit controls. PDF and PPTX
offer horizontal or vertical single-page swipes and a continuous vertical strip. Large editor
tool targets and the approved nested slab navigation remain unchanged. Light/dark
appearance is saved locally and restored before the first Flutter frame.
Excel sorts selected rows and filters them by values or blank cells. Home / Cell format /
Merge cells provides merge, merge-and-center and unmerge. Clearing other occupied
cells requires confirmation; pending input and the operation form one undo step.
Find searches displayed values or formulas across the current sheet or the workbook,
including populated cells beyond the viewport. Match case and Match entire cell
work with both displayed values and formula text.
View / Manage sheets duplicates, renames, moves, hides, shows and deletes worksheets with
undo/redo. Copied ranges can also be pasted transposed with formatted cells and rebased formulas.
Cross-sheet references and scoped names follow the Rust engine commands;
hidden sheets stay out of tabs. The last visible sheet and protected structure are guarded.
PDF searches document text, including OCR layers, and highlights the matching text area.
PDF bookmarks are also searchable. PDF and PowerPoint can jump by page or slide number.
PowerPoint can move and resize supported objects and edit speaker notes. PDF can save notes, edit
supported paragraphs, insert text at a touched location and recognize
Russian and English on a scanned page. The recognized words can be copied or
added as invisible, searchable text in the exported PDF copy.
Word displays tables inline. Insert / Insert table creates a grid after the current
paragraph. Tap a cell to edit its text or change the rows and columns.
Excel / Formulas / Range totals writes formulas below columns or beside rows.
PowerPoint / Design supports solid slide backgrounds and a reset to the layout.
PDF / Pages / Page order moves a page or a continuous block to a new position.
Word builds only the document blocks near the viewport. View / Navigation filters imported
outline headings and jumps directly to a body-text paragraph, the beginning or end.
Pending paragraph text is committed before a jump; a failed commit retains the draft.
Repeated exact-search queries reuse the current paragraph snapshot results.
Spreadsheet reading windows, search batches and filter choices reuse the current
parsed Rust workbook; edits and closing release that read model. Recent spreadsheet
regions stay available on return trips, with read-ahead during movement and local
selection of loaded cells. Progress overlays the grid without moving the lower controls.
Home / Fill range repeats the first selected row down or the first column right,
preserving formatting and adjusting relative formula references. Filtered-out rows
stay unchanged; pending input and fill share one undo step. Fill is limited to
4096 cells outside merged cells, Excel tables and array/spill ranges.
Home / Recent file actions can remove selected records or clear all recents, with
Undo. Long-press a recent document to select it. Clearing history keeps working
copies in Files, favorites and recovery drafts; opening a retained copy adds it
back to Home without creating another working copy. Recent-history feedback expires
automatically after five seconds and closes when leaving the recent-list context.
PDF refines the visible page area at the current screen density and zoom instead
of stretching a fixed 1000-pixel preview. Single-page and continuous modes retain
the preview while a bounded detail crop is drawn; obsolete results are ignored.
Word navigation counts body words, including the current paragraph draft. Excel's
Formulas menu inserts AVERAGE, COUNT, MIN and MAX for adjacent numbers. PowerPoint
can search titles and text boxes across slides. PDF and PowerPoint can jump to the
beginning or end from the page or slide number panel. Files and Favorites remember
their shared sort order across restarts.
Reopening a workspace copy updates Recents without rewriting the document.
PDF and PowerPoint include a slider for jumping to a page or slide.
PowerPoint loads embedded images as they come into view and decodes smaller thumbnails.
PowerPoint duplicates a slide with its notes and embedded objects. PDF rotates (90°, 180° or 270°) or reverses a
page range in a single edit that can be undone or redone.
Word highlights, strikes through and clears direct formatting on selected text. It supports bulleted and numbered body paragraphs, with markers preserved in DOCX.
Word also supports page breaks before paragraphs. PowerPoint inserts rectangles,
rounded rectangles and ovals as editable slide objects.
Excel fits visible rows and columns to content and saves gridline visibility and tab color per sheet. PDF can remove a selected
page range in a single undoable edit.
Editors show loading progress while reading files opened from the workspace.
PDF prioritizes visible pages during rapid navigation and reuses cached previews.
PowerPoint changes solid shape fills and aligns objects to the slide edges and center. It can bring selected objects to the front or send them to the back.
Excel calculates its read-ahead window when it needs to fetch cells.
PDF text notes support editing and deletion from the comment list.
Word changes case on selected text or the current paragraph while retaining individual run styles.
Excel also fills up and left. Data / Remove duplicates compares displayed values across the selected columns and can skip a header row.
PowerPoint duplicates selected objects and moves them one layer at a time. PDF exports odd pages, even pages or a reversed range to a new document.
See the [0.83.0 release notes and limits](docs/release-0.83.0-alpha.1.md).
See [capture and recognition](docs/capture.md) for photo, dictation and export.
The workflow also runs the editors on an Android 16 emulator hosted by GitHub;
future tagged publication requires that job to pass. See
[Android CI coverage and evidence](docs/android-ci.md).

| Format | Current capability |
| --- | --- |
| DOCX / WordCraft | Create/read DOCX, edit plain paragraphs directly on the page with cursor/selection, selected bold/italic/underline/font size/color and paragraph alignment/spacing/left indent; undo/redo; exact case-sensitive find/replace in text paragraphs, with run preservation; save a new copy. Tables are excluded from search. No complete paginated layout. Inline objects/revisions/protected paragraphs are read-only. |
| XLSX / GridCraft | Create/read XLSX, edit cells/formulas with guarded Save As and undo/redo; persisted font/fill/borders/alignment/wrap/number formats. Two-axis virtual cells and bounded native window queries across A1–XFD1048576; edge headings with optional pinning and Go to cell inside View. Imported dimensions/hidden rows and columns/merged regions; finger-driven row/column resizing with undo/redo and saved XLSX sizes. Compact edge headings, imported shrink-to-fit and AutoSum/recalculate commands. Continuous 10–500% zoom, surrounding empty cells, exact visible-cell queries and touch inertia; no thumbnail/overview mode. Touch range handles with edge scrolling, range style/clear operations (4096 cells), named new sheets, sheet rename/reorder/hide/unhide/delete, positional undo/redo and reopening the saved active sheet are connected. Copy/paste ranges across files/sheets with rebased formulas and styles; values/formulas/formats-only modes and external TSV. Insert/delete whole rows and columns from the selected range, with adjusted references across sheets and undo/redo. Merge, merge-and-center and unmerge preserve styles and saved geometry; clearing other occupied cells requires confirmation. Structured Excel tables and array/spill ranges are excluded from merging. Charts and complex styles remain incomplete. |
| PPTX / DeckCraft | Create/import PPTX, add/delete/reorder slides, add/edit text, undo/redo and Save As. Approximate position/shape geometry with direct RGB fills/strokes; embedded PNG/JPEG/WebP and graphical thumbnails; no full theme/chart/animation rendering. |
| PDF / PDFCraft | Rust page rendering through a background worker; independent Rust image OCR adapter using the bundled ONNX Runtime; thumbnails and zoom; page ordering, rotation, page-range export and merging PDFs into a new copy, text notes, supported paragraph edits and touch-positioned text insertion. Undo/redo and Save As. On-device Russian and English OCR for viewing and copying text from one page or adding a searchable text layer to the saved PDF. Document-wide text search supports embedded text and OCR layers, with match navigation and a highlighted region. Forms and digital signing remain in progress. |

### Architecture and current limits

The Android and desktop apps share editors, document workers and offline OCR.
Android has a built-in camera. The desktop scanner opens an image from disk.
Windows and Linux runs verify native editor operations, Russian and English OCR,
structured passport and SNILS recognition, and starting from an unrelated directory.

Flutter owns touch interaction and display. `DocumentBackend` sends file parsing,
editing, recalculation and serialization to one persistent Dart worker per native
backend, where the bounded C ABI invokes the four pinned Rust adapters. Applied
edits return immutable bytes and their checked view together; PPTX picture reads
share that worker. Explicit shutdown drains accepted calls before exit. Native
buffers are released on success and on error. Each edit still serializes and reparses a whole document;
a persistent native document/session model and faithful page layout are future work.
Grid's mobile view bypasses the legacy first-1600-cell inspection limit: it reads
the requested rectangle plus the selected cell independently. Panning coalesces
reads while moving and does not replace pending formula input. Sparse geometry and visible index lists handle hidden lines. Hold a row/column heading and drag to resize; pinch zoom runs from 10% to 500%. Read windows reuse the current parsed workbook; edits still serialize/reparse it.
DOCX keeps the active paragraph draft locally while typing; moving to another
paragraph, Done, formatting and Save As flush it through the native adapter.
Failed commits keep the visible draft and block export of stale bytes.
Grid similarly flushes pending input before Save As or changing cells/sheets,
and preserves styles on value/formula replacement. Applied Grid edits update
the app-private working copy. Locally written recovery checkpoints retain pending
Word/Grid/Deck input and modified PDF bytes after process termination; Home offers
to resume them. Only the last completed checkpoint is recoverable, and undo history
is session-local. See docs/validation-0.24.0.md for current checks and limits.
Opening another file or creating a new one inside any editor starts a separate recent-file identity, preserving previous imports and favorites.
The shared panel navigation follows design/INTERACTION_SPEC.md.

The app integrates four independent upstream projects:

| Engine | Original source | Pinned version |
| --- | --- | --- |
| WordCraft | https://github.com/storytold/wordcraft | v0.21.0 |
| GridCraft | https://github.com/storytold/gridcraft | v0.20.0 |
| DeckCraft | https://github.com/storytold/deckcraft | v0.20.0 |
| PDFCraft | https://github.com/storytold/pdfcraft | v0.23.2 |

Exact commits are recorded in `upstream/engines.lock.json` and embedded in the
native binary (`ac_engine_info`). The About screen reads those binary values.
Builds collect the resolved Rust dependency licenses for the target platform.
Updating a native engine requires rebuilding and testing the APK or the portable
desktop bundle with the reviewed source revision.

### Independence and license

This project is **not affiliated with, sponsored, certified or endorsed by Microsoft, the ArtCraft Team, or the original Rust authors**. Their names are used to identify dependencies and file formats only. No proprietary installers, logos or screenshots from third-party products are distributed.

Original Rust engine sources are fetched from their own public GitHub repositories and pinned to exact Git commits in upstream/engines.lock.json. Their notices and MIT/Apache-2.0 license texts are preserved in licenses/upstream/. Read THIRD_PARTY_NOTICES.md and LICENSE.

### Build locally

Prerequisites: Flutter SDK, Android SDK with NDK, Rust, Python 3, Git.
Official download instructions: https://docs.flutter.dev/get-started/install , https://rustup.rs/ and https://developer.android.com/studio .

Install Rust Android ARM64 target:

    rustup target add aarch64-linux-android

Then from a PowerShell prompt in this repository:

    .\stage-rust-engines.ps1
    flutter pub get
    flutter analyze
    flutter test
    python tools/collect_rust_licenses.py
    .\native\build_android_arm64.ps1 -Release
    flutter build apk --debug --target-platform android-arm64

The native build verifies locked source commits and refuses modified upstream checkouts. ANDROID_HOME should point to Android SDK; ANDROID_NDK_HOME is optional if Android NDK is installed under SDK/ndk.

Before a manual Android build, run `python tools/offline_models.py` and
`python tools/structured_ocr.py --abi arm64-v8a` to stage the pinned offline
models and JNI bridge. Use `--abi x86_64 --test-fixtures` for the Android
emulator checks. Staging requires JDK 21, Git and the pinned Android NDK.

The Windows `build_native_preview.ps1` script builds an Android debug APK. The release workflow signs the Android preview separately using the established project certificate.

### Upstream updates

- check-rust-engines.ps1 — check whether newer upstream tags exist.
- stage-rust-engines.ps1 -Latest — download new stable source revisions into ignored staging folders.
- Update the pinned commit only after reviewing licenses and API compatibility, building and testing all document formats.

GitHub Actions runs Flutter, Python and Rust checks, builds an ARM64 APK, and
exercises the editors on an Android 16 emulator. Tagged previews also build and
check the portable Windows and Linux archives. An isolated job signs the Android
APK and publishes all three packages on GitHub. See
[CI and signing](docs/CI_AND_SIGNING.md) for Android signing and provenance.

### Updates and local document processing

Document editing, rendering and OCR remain local and work without a network.
Android INTERNET is used only for optional checks/downloads from this repository's
GitHub Releases. Manual mode is the default and makes no startup network request.
Automatic mode checks and downloads on launch/resume, at most once daily.
Android confirms installation; REQUEST_INSTALL_PACKAGES permits that system handoff.
The updater verifies SHA-256, package identity, increasing versionCode, device ABI
and the installed signing certificate before offering the APK. No document upload,
Wi-Fi control, network-state or broad storage permission is added.

### PDF rasterization (0.57.0)

The viewer uses PDFCraft's CPU renderer through the existing C ABI and document
worker. It keeps a parsed document between page requests, bounds raster memory,
and closes sessions before draining the worker. Rust is the only application PDF
renderer. The Android PdfRenderer adapter and Dart fallback lifecycle have been
removed; unsupported pages report a rendering error. On-device image OCR consumes
Rust page rasters through the bundled ONNX Runtime. Dart no longer retains a
second PDF byte snapshot for compatibility rendering.
Other native platforms can use Rust rendering when their core library is packaged;
this does not supply complete Windows/Linux Flutter applications.

### Earlier release validation and history

The version-specific results below describe earlier builds. They are not a
claim of complete compatibility or of testing on Vivo hardware.

### PDF session lifecycle (0.7.0)

The Android platform renderer opens one PDF in an app-private temporary file
and reuses that PdfRenderer for successive page and thumbnail requests.
Flutter passes only a session token/page/width after opening; the worker
serializes rendering and closes/deletes the document on replace or dispose.
Network and Wi-Fi permissions remain absent from the APKs.

DeckCraft's simplified slide preview now paints rectangles and oval-like
shapes with explicit RGB fills and outlines. This does not render a PPTX
with full PowerPoint fidelity: theme inheritance, external-linked images,
animations, effects and complex groups are still unsupported.

0.7.0 has been compiled for ARM64 and x86_64. Full GUI validation on a
running emulator or physical ARM64 hardware is still pending.

### Android file picker compatibility (0.7.1)

The Android system file picker may supply a private temporary path without
the original extension. The previous XLSX, PPTX and PDF screens erroneously
rejected those paths before their document parsers could inspect file bytes.
The editor now validates file contents through its corresponding Rust engine
rather than the cache filename, with a neutral Save As filename fallback
for DOCX, XLSX, PPTX and PDF. Originals are still not overwritten.
The end-to-end open/edit/save workflow for 0.7.1 is pending Android UI
verification; Flutter regression tests pass.

### PPTX text dialog lifecycle and tested Save As (0.7.2)

An Android GUI test revealed a Flutter framework assertion caused by
prematurely disposing the edit dialog's TextEditingController.
The dialog uses a self-owned TextFormField now, with two widget regression
tests for applying and cancelling changes.

In a dedicated Android 15 x86_64 QA emulator, the real application:
opened an existing 2-slide PPTX through Android SAF; displayed slide 2;
edited a text shape; saved a new PPTX copy via Android Save As.
The copied PPTX was pulled back and its ZIP integrity and actual edited
slide XML were verified. The original file was not overwritten.

PDF opening and page display were also confirmed on this emulator with a
real text PDF. These targeted GUI checks do not establish full document
round-trip fidelity, exact PowerPoint rendering, complex PDF editing, or
behavior on a physical ARM64 phone.

### Embedded PPTX graphics (0.8.0)

DeckCraft can now read embedded PNG/JPEG/WebP from actual PPTX slides
via a slide-authorized, offline, bounded Rust FFI call. Flutter paints
pictures in approximate slide positions and renders real slide
thumbnails. Image extraction runs in background isolates. A generated
original colored PNG was visible in the Android 15 emulator, and
Windows Dart FFI tests established byte-identical preservation after
a DeckCraft text edit, despite media ID renumbering on export.

Create a test picture PPTX with the standard-library-only script
tools/make_pptx_image_fixture.py (input two-slide PPTX, output PPTX).
Then test with tools/smoke_deck_images_ffi.dart and the Windows Rust DLL.
Neither external media links nor hidden online requests are used.
Full crop, effects, themes, grouping and animation fidelity remain
future work. A physical ARM64 phone has not been tested.

### Small-screen usability (0.8.1)

The four document cards now open editors under a truthful heading,
without duplicate navigation or outdated no-real-file claims. For
narrow (under 330 dp usable width) phones, the grid becomes a single
column to avoid text overflow. The PDF page actions are labelled and
use 48 dp minimum-height buttons in a horizontally scrollable strip.
Tests cover small-width layouts, disabled operations and scrolling.

The agreed original HTML mockup remains in design/ as documentation,
explicitly excluded from GitHub Linguist language percentages via
.gitattributes. This does not change the actual language mix of the
running Flutter/Rust Android application. See MOBILE_USABILITY.md for
mobile interaction guidelines and outstanding real-device UX checks.

### Editor action ergonomics (0.8.2)

Native DOCX, XLSX and PPTX screen controls have been adjusted for
one-handed use on smaller devices. DOCX Append paragraph / Save copy
buttons are vertically stacked below 440 dp, XLSX table cells and
headers now measure 48 dp in height, and XLSX/PPTX action labels are
visible in a horizontally scrollable 48 dp touch toolbar. The XLSX
New workbook action is explicitly labelled so it is not mistaken
for adding a sheet. The formula input hint fits narrow screens.

The QA Android 15 emulator at 320 dp equivalent successfully showed
DOCX and XLSX editor layouts using newly created documents. The QA
emulator then exited during a keyboard test, so PPTX toolbar
verification and the keyboard flow remain pending. See
MOBILE_USABILITY.md for unfinished validation. This release does not
claim new file-format capabilities, full layout fidelity, or a
physical ARM64 hardware test.

### Large-text accessibility and editor help (0.8.3)

The home editor cards now handle 320 dp layouts at Flutter text scale
160% and 200% without widget overflow. For a larger accessibility
font, the landing banner becomes compact so document choices remain
reachable. The DOCX text field now releases keyboard focus after
successfully adding a paragraph, revealing its result.

Long format limitations in DOCX, XLSX, PPTX and PDF are still
clearly available, but now open in a bounded scrollable bottom sheet
instead of permanently occupying the editing canvas. This avoids
the 24 px vertical overflow discovered on Android when expanding
a long PPTX warning at 150% system font scale. The final bottom
sheet was tested on the Android 15 QA emulator for scrolling and
closing; no Flutter error was observed.

Four widget tests verify the 160%/200% Home layout and both outcomes
of the unsaved changes dialog. Another widget test checks the
format-limits sheet at 200%. Native engine behavior is unchanged.
Full accessibility auditing and testing on physical ARM64 hardware
are outstanding.

### Limitations and safe handling

WordCraft now supports in-page paragraph edits and selected character/paragraph formatting. Images, tables and page layout are not rendered faithfully. Round-trip behavior for complex DOCX has not been established. Keep originals and save edited files as new copies.

XLSX uses native GridCraft for actual file operations and, since 0.17.0, windowed
cell reads across the full Excel address range. Version 0.18.0 connects imported
dimensions, hidden lines and merged regions, plus touch resizing. Conditional/table
styles, images/charts and several other layout features remain incomplete. PPTX uses real DeckCraft operations with limited preview; PDF displays
real page contents through the portable Rust renderer. Advanced PDF editing is unfinished.
No format is yet fully featured.

Never publish personal documents in issues, secret keys, signing files, source caches, third-party branding or third-party installers. Read NATIVE_INTEGRATION_STATUS.md for the exact integration status.

Contributions are welcome subject to license notices and safe source review.


### Approved mobile workspace design (0.9.0)

The Flutter home screen now follows `design/ArtOfficeCraft_Mobile.html`:
light workspace, four format colors, search, recent files, favorites,
format filters, templates, and bottom navigation. This HTML is a design
reference, never the running editor. The unused in-memory demo editor
has been removed; every document card opens the existing native screen.

Primary controls use 52 dp touch targets with 14–18 sp labels. Cards
switch between one, two and four columns; large system text causes
reflow rather than forced font shrinking. Spreadsheet cells are now
56 dp high with 16 sp values. All four native headers share a readable
filename and status. Native file editing capabilities remain limited
as described above; this is not the complete HTML feature catalog.

Successfully opened files and successful Save As results receive an
app-private local copy. The file list, search and favorites use this
persistent index and reopen the private copy through the native engine.
Unsaved edits are **not** silently autosaved; the existing exit guard
and explicit Save As workflow remain. Clearing app data/uninstalling
removes private copies. Export important files through Save copy.
The storage channel requests no broad storage or network permissions.

Plan document, team budget and idea presentation starters are created
through WordCraft, GridCraft and DeckCraft. Their content is basic and
not an exact reproduction of the HTML formatting.

Validation: Flutter analyze reports no issues; all 33 Flutter tests pass.
New checks cover 320/360/393 dp at 100%/200% text, editor navigation,
search/favorites, storage restart, concurrent imports and corrupt-index
handling. ARM64 and x86_64 debug APKs compile with the existing pinned
native libraries; aapt confirms no INTERNET/Wi-Fi permission in ARM64.
This iteration has not completed a physical Android phone / TalkBack /
keyboard-and-SAF end-to-end test. Full Office fidelity remains unverified.
