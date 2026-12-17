# Omnialldoc 0.86.0

Duplicate and move Word paragraphs, extend number series in Excel, move slide ranges and collate two-sided PDF scans. Offline document recognition now uses RussianDocsOCR models-v17.

## What's New

- Word — open Home → Paragraph to duplicate a paragraph with its formatting, or move it up or down. Undo restores the previous order.
- Excel — select one row or column and open Home → Fill range. Enter one starting number to count up by one, or two to set a custom step. The remaining cells must be empty.
- PowerPoint — open View → Slide order to move a contiguous group. The destination is the final position of its first slide.
- PDF — open Pages → Page order to interleave a batch of fronts with the matching backs. Choose forward or reverse order for the backs.
- Drafts — reopening an unchanged draft reuses its saved document. Subsequent text edits only update the recovery journal until the document changes.
- Export — copy and TXT save confirmations appear next to the controls so they no longer cover the Word and Excel buttons.
- Scanning — upgraded the document field recognizer on Android, Windows and Linux to models-v17. Desktop now also returns recognized registration address lines for review.

## Upgrading

Install the signed ARM64 APK over the existing Android app to keep its workspace. Android build 2096 uses the existing package and certificate. The structured recognition models are included. No model download is needed.

## Known Limitations

- Paragraph moves stop at tables, section boundaries and protected content.
- For a number series, select a single visible line without formulas, images, merges or Excel tables.
- Duplex collation requires equal numbers of fronts and backs, with at least two sheets. Scan both sides of blank-backed sheets as well.
- The cause of the earlier installation failure reported on one Android 17 device remains unconfirmed.
