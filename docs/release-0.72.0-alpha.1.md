# ArtOfficeCraft Mobile 0.72.0

## What's New

- The new crossword logo appears on the workspace home screen and in the Android launcher. White start tiles distinguish the four format names with grayscale contrast.
- Excel can change gridline visibility and tab color for each sheet. These settings are saved in XLSX and can be undone. Rust now reuses sheet geometry during scrolling. In a Linux test on a 300,000-cell sheet, median native window reads fell from 2.48 ms to 1.89 ms.
- PDF can remove a confirmed range of pages in one undoable edit, preserving annotations on the pages that remain. Reopening a saved file for verification reuses its byte buffer. A Linux test with a 24 MiB PDF used about 24 MiB less peak memory and produced the same saved bytes.

## Known Limitations

- The Android preview targets ARM64 devices.
- PDF page removal requires at least one retained page and respects page organization permissions. Re-saving a PDF invalidates existing digital signatures.
