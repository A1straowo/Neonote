# Neonote 1.0.8

Package: `io.aistra.neonote.note`  
versionName: `1.0.8`  
versionCode: `2009`

## UI fixes

- Removed the extra highlighted accent border from note cards.
- Reworked the text toolbar so formatting controls fit in one non-scrollable row.
- Gave the insert toolbar a stable order and a single-row layout.
- Image-note workbench now supports editable body text alongside images.
- DeepSeek mode selection opens in a dialog consistent with DeepSeek settings.
- Color-scheme controls in Interface settings now match the theme segmented control.
- Moved the student search bar to a floating bottom row; refresh now uses a refresh icon to its right.
- Drawing canvas treats two-finger input as pan/zoom instead of drawing stray strokes.

## MomoTalk student fixes

- Bundled the complete 518-entry student roster so the picker stays complete offline.
- Include student variants and localized variant labels.
- Student avatars use bounded concurrency, off-isolate image processing and persistent caching.
- Student-name settings update live across MomoTalk.
- Corrected the MomoTalk attribution and fan-content notice.

## Verification

- `flutter analyze`: no issues
- `flutter test`: 52 tests passed
- APKs are debug-signed test builds. Production distributions should be re-signed.
