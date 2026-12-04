# ArtOfficeCraft Mobile 0.73.0

## What's New

- DOCX, XLSX, PPTX, and PDF open the editor while a workspace copy or a file selected in the workspace is read. The editor shows progress during loading.
- PDF skips queued renders for pages that have already left view and prioritizes the reading area over the thumbnail strip. Cached pages can be shown immediately when you go back.
- Continuous PDF and PowerPoint reading reuse the viewport coordinates calculated by Flutter during scrolling and zooming.
- The DOCX engine is based on WordCraft 0.20.0.

## Known Limitations

- The Android preview targets ARM64 devices.
- The time to read and parse a document depends on its size and complexity. Complex PDF pages may still take time to render on first view.
