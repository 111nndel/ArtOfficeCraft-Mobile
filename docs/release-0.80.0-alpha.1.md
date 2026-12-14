# Omnialldoc 0.80.0

## What's New

- Excel can duplicate the current worksheet next to the original. The copy keeps the cell data, formulas, row heights and merged ranges.
- Word can highlight text in five colors, clear the highlight and toggle strikethrough. Highlight, underline and strikethrough work together.
- PowerPoint can align a movable object to either edge or the center of each slide axis without resizing it.
- PDF can reverse the entire document or a page range in one undoable edit. The viewer follows the page you were reading.

## Upgrading

Install the signed Android ARM64 APK over the previous release to keep your workspace. On Windows and Linux, extract the portable archive and move the previous `Omnialldoc-data` folder beside the new executable after closing the old app.

## Known Limitations

- Desktop scanning opens image files from disk. Dictation requires a working microphone.
- Linux packages target Ubuntu 22.04 or a compatible GTK 3 desktop.
- Slide alignment uses the object's bounding box. Locked objects cannot be moved.
- Check complex PDF forms and bookmarks after reordering pages.
