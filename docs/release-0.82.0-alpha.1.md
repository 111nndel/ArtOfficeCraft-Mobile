# Omnialldoc 0.82.0

## What's New

- Word can change the selected text or the active paragraph to uppercase, lowercase or title case, or toggle each letter. Mixed text formatting is preserved.
- Excel fills in all four directions and adjusts relative references. Use Data > Remove duplicates to keep the first occurrence of each row, with an option to exclude the header.
- PowerPoint can duplicate a selected shape, text box or picture and move objects one layer forward or backward in Edit objects mode.
- PDF can save odd pages, even pages or a reversed range to a separate file. The original PDF stays unchanged.

## Upgrading

Install the signed Android ARM64 APK over the previous release to keep your workspace. On Windows and Linux, extract the portable archive and move the previous `Omnialldoc-data` folder beside the new executable after closing the old app.

## Known Limitations

- Desktop scanning opens image files from disk. Dictation requires a working microphone.
- Linux packages target Ubuntu 22.04 or a compatible GTK 3 desktop.
- Slide alignment uses the object's bounding box. Locked objects cannot be moved.
- Check complex PDF forms and bookmarks after reordering pages.
- AutoFit estimates text widths using the spreadsheet engine. Font metrics can differ across devices.
- Solid fill editing is available for movable shapes and text boxes. Pictures, rotated shapes and locked objects are excluded.
- Duplicate removal compares displayed values without case distinctions within the selected cells. Include all related columns. Use visible values outside merged cells and Excel tables, without formulas or pictures.
- PowerPoint duplication requires an unlocked, unrotated object with its own position and size, outside layout placeholders.
- PDF page numbers start at one in the original document, even when the range starts later.
