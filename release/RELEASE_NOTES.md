# Neonote 1.0.7

Package: `io.aistra.neonote.note`  
versionName: `1.0.7`  
versionCode: `2008`

## MomoTalk student fixes

- Bundled the complete 518-entry student roster so the picker stays complete even when the Kivo Wiki API is unreachable.
- Removed the default-skin-only filter and now include student variants with localized variant labels.
- Avatar downloads are limited to four concurrent requests, resized off the UI isolate and cached on disk, reducing scroll jank.
- Student display names now update live when surname visibility, name order or name language changes.
- Corrected MomoTalk attribution: it is an unofficial fan-inspired local chat sandbox using third-party character data, not an official Blue Archive service.

## Verification

- `flutter analyze`: no issues
- `flutter test`: 49 tests passed
- APKs are debug-signed test builds. Production distributions should be re-signed.
