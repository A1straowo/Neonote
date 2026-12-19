# Neonote 1.0.10

Package: `io.aistra.neonote.note`  
versionName: `1.0.10`  
versionCode: `2011`

## Screenshot-driven fixes

- Removed the outlined input border from the note editor title and all editable text fields, including image-note title/body.
- Converted the Interface settings "Theme" brightness selector from a capsule segmented control to the same popup-menu row used by "Color scheme".
- Removed vertical text wrapping in the theme selector.
- Preserved the icon-only insert toolbar and single-row text format toolbar.
- Preserved restored note preview-card accent styling and existing 1.0.9 editor-border removals.

## Verification

- `flutter analyze`: no issues
- `flutter test`: all tests passed
- APKs are debug-signed test builds. Production distributions should be re-signed.
