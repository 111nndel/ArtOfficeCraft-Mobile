# Omnialldoc 0.84.1

This compatibility release restores the Android code and document recognition components from 0.83.0. It keeps Word table navigation and the new update address.

## What's New

- Restored the Android implementation and matching document recognition engine and models used in 0.83.0 after an installation failure was reported with 0.84.0.
- Kept table navigation in Word and support for the renamed GitHub repository.
- Android build 2094 keeps the existing package ID and signing certificate.

## Upgrading

Install the signed ARM64 APK over your existing installation to keep its workspace. Versions through 0.83.0 require this manual update once. Do not uninstall the app before upgrading.

## Known Limitations

- The device-specific reason for the reported installation failure is still unknown.
- The document recognition changes introduced in 0.84.0 are on hold across all platforms.
