# Omnialldoc 0.85.0

Duplicate a range of PDF pages in one step on Android, Windows and Linux. The copies appear immediately after the selected pages in their original order.

## What's New

- In the PDF editor, open Pages, choose Duplicate page range and select the first and last pages. The editor takes you to the first copy.
- Copies preserve page rotation. Undo or redo the entire operation in one step.
- Android build 2095 keeps the existing package ID and signing certificate. This release retains the document recognition components used in 0.84.1.

## Upgrading

Install the signed ARM64 APK over the existing Android app to keep your workspace. If you use 0.83.0 or earlier, download the APK from this release for the first update after the repository rename.

## Known Limitations

- Duplication is unavailable for pages with annotations or other unsupported structures, and for documents that restrict editing. The resulting PDF can contain at most 10,000 pages.
- The cause of the installation failure reported on Android 17 with 0.84.0 remains unconfirmed.
