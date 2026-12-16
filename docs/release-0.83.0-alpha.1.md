# Omnialldoc 0.83.0

Edit Word tables, calculate Excel totals, change slide backgrounds and move PDF page ranges. Android now targets Android 17 without requesting local network access.

## What's New

- Android now targets Android 17 (API 37). The app keeps internet access for updates and requests no local network or Bluetooth permissions.
- Word displays tables in the document. Insert a table after a paragraph, tap a cell to edit its text, add or delete rows and columns, or delete the table. Undo and redo work for table edits.
- Excel can place a formula below each selected column or to the right of each selected row in one step. Choose Sum, Average, Count, Count non-empty cells, Min, Max, Median or Product. Occupied destinations stop the entire operation.
- PowerPoint supports solid slide backgrounds, a reset to the layout background and confirmed deletion of supported shapes, pictures and text boxes.
- PDF can move a whole page range while keeping its internal order. Enter the desired final position of the first page.

## Upgrading

Install the signed Android ARM64 APK over the previous release to keep your workspace. On Windows and Linux, extract the portable archive and move the previous `Omnialldoc-data` folder beside the new executable after closing the old app.

## Known Limitations

- Word table editing requires an unmerged rectangular grid with a single simple paragraph in each cell. The preview allows up to 100 rows, 16 columns and 512 cells per table, with up to 4,096 displayed cells per document. Larger tables are indicated by size. Table content is excluded from body search and word counts.
- Range totals require visible cells outside merges, structured tables and array formulas. Select up to 4,096 source cells.
- PowerPoint object deletion excludes placeholders, locked and rotated objects, and slides with groups, connectors, comments, animations or unsupported embedded objects. The preview shows direct solid colors and simplifies inherited styles.
- Review bookmarks and forms after moving PDF pages.
- Desktop scanning uses images from disk. Linux packages target Ubuntu 22.04 or a compatible GTK 3 desktop.
