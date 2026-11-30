# ArtOfficeCraft Mobile 0.69.0

## What's New

- In the spreadsheet editor, Home / Paste / Paste transposed swaps rows and columns of a copied selection. It keeps cell formatting, adjusts relative references in formulas, and supports undo.
- The spreadsheet editor reuses number formats and style data while preparing visible cells, and skips duplicate work for the selected cell and merged anchors. A desktop benchmark using a synthetic workbook with 120,000 cells reduced the median native window response time from 49.7 ms to 35.8 ms. Both versions returned identical responses.
- Native core v0.66.0, ABI 1.

## Known Limitations

- The Android preview targets ARM64 devices.
- Transposed paste uses the range copied within the app. Both the source and destination must be free of merged cells.
