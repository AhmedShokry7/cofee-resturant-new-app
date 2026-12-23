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

For a production web build, put the production `SUPABASE_URL` and
`SUPABASE_PUBLISHABLE_KEY` in the ignored file `app/admin_app/.env.production`.
The web dashboard uses authenticated backend operations and does not consume
the Customer checkout SDK key. Run the build from the repository root.

```powershell
.\tools\build_admin_web.ps1
```

Both commands pass only an explicit public allowlist to Flutter. Server keys,
management tokens, and PostgreSQL credentials are never written to the
generated Flutter config.
Only the publishable (anon) key may be used. Never embed a service-role key.
