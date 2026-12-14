# Omnialldoc 0.81.0

## What's New

- Excel fits the height of selected rows and the width of selected columns to their contents. Hidden lines stay hidden.
- Word clears direct text formatting on a selection or the current paragraph, keeping the text and paragraph layout.
- PowerPoint changes the solid fill of a selected shape. Choose Edit objects, select the shape and open Design > Shape fill.
- PDF rotates a single page or a range by 180 degrees in one undoable edit.
- A release uses one full build and one Android 16 emulator. Pull requests run fast checks and merging starts no additional build.

## Upgrading

Install the signed Android ARM64 APK over the previous release to keep your workspace. On Windows and Linux, extract the portable archive and move the previous `Omnialldoc-data` folder beside the new executable after closing the old app.

## Known Limitations

- Desktop scanning opens image files from disk. Dictation requires a working microphone.
- Linux packages target Ubuntu 22.04 or a compatible GTK 3 desktop.
- Slide alignment uses the object's bounding box. Locked objects cannot be moved.
- Check complex PDF forms and bookmarks after reordering pages.
- AutoFit estimates text widths using the spreadsheet engine. Font metrics can differ across devices.
- Solid fill editing is available for movable shapes and text boxes. Pictures, rotated shapes and locked objects are excluded.
