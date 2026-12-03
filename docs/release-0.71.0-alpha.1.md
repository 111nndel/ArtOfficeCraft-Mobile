# ArtOfficeCraft Mobile 0.71.0

## What's New

- Word can start the selected paragraph on a new page. Page breaks can be removed, undone, and redone. They are saved in DOCX and marked in the continuous mobile view.
- PowerPoint can insert rectangles, rounded rectangles, and ovals. Each inserted shape can be moved and resized and is saved in PPTX. Editing slide text preserves untouched formatting and text-box settings.
- PowerPoint indexes embedded images once when opening a presentation. In a Linux benchmark with 80 slides and 3,840 images, median native preview preparation fell from 113.1 ms to 106.5 ms.
- Android cleans up an incoming file's temporary copy when the editor closes before the import completes.

## Known Limitations

- The Android preview targets ARM64 devices.
- Word displays page-break markers in a continuous document view. PowerPoint shape insertion is available within the 120-object-per-slide preview limit.
