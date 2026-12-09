$ErrorActionPreference = "Stop"
$flutter = if ($env:FLUTTER_ROOT) { Join-Path $env:FLUTTER_ROOT "bin\flutter.bat" } else { "flutter" }
$dart = if ($env:FLUTTER_ROOT) { Join-Path $env:FLUTTER_ROOT "bin\dart.bat" } else { "dart" }
& $flutter clean
& $flutter pub get
& $flutter gen-l10n
& $dart format --output=none --set-exit-if-changed lib test
& $flutter analyze
& $flutter test
