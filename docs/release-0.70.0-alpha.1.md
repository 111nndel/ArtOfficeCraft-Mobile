# ArtOfficeCraft Mobile 0.70.0

## What's New

- In the PDF editor, Pages / Merge PDFs appends the selected PDF to the open document and saves the result as a separate file. Page orientation, text, annotations, and bookmarks carry over.
- Opening a PDF gets page metadata, bookmarks, and notes when the renderer starts. For a 1,000-page document, the desktop benchmark measured a median native opening and metadata time of 88 ms, down from 107 ms.
- Updated PdfCraft to v0.23.2. The native core is v0.67.0, with ABI 1.

## Known Limitations

- The Android preview targets ARM64 devices.
- Merge takes two files at a time with a combined input limit of 64 MiB. It respects each PDF's page extraction permissions.
