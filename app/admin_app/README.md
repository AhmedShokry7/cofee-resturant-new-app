# admin_app

Separate Flutter Web admin application for the coffee platform.

## Build and test

```powershell
flutter pub get
flutter analyze
flutter test
flutter build web
```

## Configuration

From the repository root, prepare the public client configuration from the
root `.env` and launch the admin app without typing credentials into the
command line:

```powershell
.\tools\run_admin_flutter.ps1 -d chrome
```

Build the production web release with:

```powershell
.\tools\build_admin_web.ps1
```

Both commands pass only an explicit public allowlist to Flutter. Server keys,
management tokens, and PostgreSQL credentials are never written to the
generated Flutter config.
Only the publishable (anon) key may be used. Never embed a service-role key.
