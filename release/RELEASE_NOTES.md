# Neonote 1.0.9

Package: `io.aistra.neonote.note`  
versionName: `1.0.9`  
versionCode: `2010`

## Corrections

- Removed the extra highlighted border from the note editing surfaces, including image-note and drawing editors.
- Restored the original accent styling on note preview cards; the previous change targeted the wrong border.
- Insert-content tools now show icons only, matching the text-format toolbar.
- Reverted the color-scheme option menu from the capsule-style segmented control back to the original popup menu.
- Kept the text-format toolbar as one non-scrollable row.

## Previous 1.0.8 fixes retained

- Image notes support editable body text alongside images.
- DeepSeek mode selection opens in a dialog.
- Student search sits at the bottom with a refresh button on its right.
- Student-name settings update live across MomoTalk.
- Two-finger canvas input zooms/pans without drawing stray strokes.
- Complete 518-entry student roster and optimized avatar cache.

## Verification

- `flutter analyze`: no issues
- `flutter test`: 52 tests passed
- APKs are debug-signed test builds. Production distributions should be re-signed.
