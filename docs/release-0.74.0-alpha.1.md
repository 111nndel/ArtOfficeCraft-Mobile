# ArtOfficeCraft Mobile 0.74.0

## What's New

- In PowerPoint object editing mode, select an object and open the layer menu to bring it to the front or send it to the back. The order is saved in PPTX and supports Undo and Redo.
- Excel calculates its read-ahead region only when it fetches new cells. During rapid scrolling it uses the latest visible region and keeps only one native read in flight.

## Known Limitations

- The Android preview targets ARM64 devices.
- Layer ordering is available for movable objects on slides whose object list fits the preview.
