# Ghem & Sohob design system catalog

Isolated Flutter Widgetbook approval workspace. It consumes the customer app's
real shared widgets, AppIcons, product/banner/logo assets, and IBM Plex Sans
Arabic font through the local `new_coffee` path dependency. Candidate values are
catalog-only. No database write path is present.

## Run locally

From the repository root, reuse the workspace-local Flutter directories:

```powershell
$env:APPDATA = Join-Path $PWD '.tmp/flutter-appdata'
$env:LOCALAPPDATA = Join-Path $PWD '.tmp/flutter-localappdata'
$env:PUB_CACHE = Join-Path $PWD '.tmp/pub-cache'
& .\.tmp_flutter_sdk\bin\flutter.bat -C tools/design_system_catalog run -d web-server --web-hostname 127.0.0.1 --web-port 5877
```

Open <http://127.0.0.1:5877> and select **Ghem & Sohob · V3 review / Approval
studio / Interactive catalog and route comparisons**. The toolbar controls
appearance, Arabic RTL/English LTR, viewport width, text scaling, current versus
proposed comparison, component family and customer journey. Editable token
controls expose exact values and the JSON action displays a copyable export.

The published theme snapshot in `assets/review/published_theme_snapshot.json`
was read through a read-only public settings query. Re-read it before another
approval round; the admin panel remains the only theme publishing surface.

## Local validation

```powershell
$repoRoot = (Get-Location).Path
$env:APPDATA = Join-Path $repoRoot '.tmp/flutter-appdata'
$env:LOCALAPPDATA = Join-Path $repoRoot '.tmp/flutter-localappdata'
$env:PUB_CACHE = Join-Path $repoRoot '.tmp/pub-cache'
Push-Location tools/design_system_catalog
& "$repoRoot\.tmp_flutter_sdk\bin\flutter.bat" analyze --no-pub
& "$repoRoot\.tmp_flutter_sdk\bin\flutter.bat" test --no-pub
& "$repoRoot\.tmp_flutter_sdk\bin\cache\dart-sdk\bin\dart.exe" run tool/lint_v3_tokens.dart
Pop-Location
```

Golden comparisons live under `test/goldens/v3_routes/`. The test suite checks
current and candidate routes, text scaling, RTL/LTR, the named phone widths,
tablet widths, the OTP single-field hit region, responsive columns and
candidate/published contrast pairs.
