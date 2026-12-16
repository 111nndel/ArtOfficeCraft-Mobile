# Omnialldoc 0.84.0

On Android 0.83.0 or earlier, install this APK over your current app once to restore update checks. Word can jump to a table by number. Document scanning uses updated offline models.

## What's New

- In Word, open Navigation, select Tables and enter a table number. Start and End now reach tables at either edge of a document.
- Android, Windows and Linux use the matching RussianDocsOCR 4.14.0 ports and v16 model set for document fields.
- Android checks the release catalog by repository ID and validates downloads against the Omnialldoc address. Releases now provide one signed Android APK.
- Android uses the same file size and integrity checks when unpacking bundled and imported models.

## Upgrading

- **Android ARM64** — Download the APK from this release and install it over the existing app. Keep the app installed to preserve its workspace. Versions through 0.83.0 expect the previous GitHub address and cannot complete this update from inside the app.
- **Windows and Linux x64** — Close Omnialldoc, unpack the portable archive and copy your existing `Omnialldoc-data` folder beside the new executable.

## Known Limitations

- This is a preview. Keep a backup of important files and check complex layouts after editing.
- Word can navigate to read-only tables. Editing remains limited to simple rectangular tables with unmerged cells.
- Check recognized fields against the original document before exporting them. Desktop scanning uses images from disk.
