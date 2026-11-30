# ArtOfficeCraft Mobile 0.68.0

## What's New

- In the PDF editor, Pages / Export page range saves selected pages to a separate PDF. Text, orientation and bookmarks for the selected pages are preserved.
- The PDF renderer encodes PNGs row by row and uses up to about 12 MiB less temporary memory per raster.
- PDFCraft was updated to v0.23.0. The native core is v0.65.0, with ABI 1.
- Removed the duplicate worksheet-creation command, the old Android reading-mode bridge and an unused Android PDF renderer probe.

## Known Limitations

- The Android preview targets ARM64 devices.
- PDF and presentation reading modes saved only by older Android versions reset to the editor defaults. Modes already saved by newer versions carry over.
- Page extraction respects PDF document permissions. PDF merging and digital signing are still pending.
