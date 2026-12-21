# New Computer Setup

This guide restores the project on a second computer without copying secrets into Git.

## Clone the project

Install Git and Flutter, then clone the working branch:

```powershell
git clone --branch codex/backend-final-closure https://github.com/AhmedShokry7/cofee-resturant-new-app.git
Set-Location cofee-resturant-new-app
git switch codex/backend-final-closure
git status --short --branch
```

The clone command checks out the working branch and fetches the other remote
branches as well, including the recovery branches described below.

The customer Flutter app is at the repository root. The admin app is in
`app/admin_app`. `pubspec.lock` is tracked for both applications.

## macOS with zsh

Clone the current development branch and resolve both apps with the checked-in
lockfiles:

```zsh
git clone --branch codex/backend-final-closure https://github.com/AhmedShokry7/cofee-resturant-new-app.git
cd cofee-resturant-new-app
git status --short --branch
flutter --version
flutter pub get
(cd app/admin_app && flutter pub get)
```

The embedded Moyasar Flutter SDK is tracked in `third_party/moyasar`; the
checkout command supplies it with the rest of the source. A standalone Flutter
SDK, Xcode, CocoaPods, Android Studio, and platform toolchains remain local
installations and are not copied from the Windows workstation.

To build the same source for web without connecting to Supabase:

```zsh
flutter build web --no-pub
(cd app/admin_app && flutter build web --no-pub)
```

## Flutter and Dart

Both application `pubspec.yaml` files require Dart `^3.13.4`. The source
workspace used Flutter `3.51.0-1.0.pre-28` with Dart `3.14.0`; its Flutter
SDK was installed separately at `C:\dev\flutter`. The repository does not
vendor a Flutter SDK.

Install a Flutter SDK that provides Dart 3.13.4 or newer within the declared
constraint, then check the platform tools:

```powershell
flutter --version
dart --version
flutter doctor -v
```

For web development, enable the web target if needed:

```powershell
flutter config --enable-web
```

Android work also needs Android Studio and an Android SDK. iOS builds require
macOS with Xcode. The repository includes Android, iOS, web, Windows, macOS,
and Linux project configuration.

## Install dependencies

From the repository root:

```powershell
flutter pub get
Push-Location app/admin_app
flutter pub get
Pop-Location
```

Keep the lockfiles committed. Avoid `flutter pub upgrade` during setup because
it changes the dependency resolution.

## Configure Supabase access

The customer and admin Flutter apps read `SUPABASE_URL` and
`SUPABASE_PUBLISHABLE_KEY` from Dart defines. Get the project URL and
publishable key from the intended development Supabase project. Do not put a
service-role key, database password, or provider secret in a Flutter app.

Run the customer app from the repository root:

```powershell
flutter run -d chrome --dart-define=SUPABASE_URL=https://your-project-ref.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=your-publishable-key
```

Run the admin app:

```powershell
Push-Location app/admin_app
flutter run -d chrome --dart-define=SUPABASE_URL=https://your-project-ref.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=your-publishable-key
Pop-Location
```

The checked-in `.env.example` and `app/admin_app/.env.example` are templates
for local tooling. Copy only the template you need, fill it from the team's
secret manager, and keep the resulting `.env` file local.

For a local app run, configure `SUPABASE_URL` and
`SUPABASE_PUBLISHABLE_KEY` as Dart defines from the intended development
project. `CUSTOMER_PHONE_OTP_ENABLED` is an optional Customer build define.
The default Customer payment build uses Moyasar Sandbox and the checked-in
publishable sandbox configuration. A production payment build uses
`FLUTTER_BUILD_ENV`, `MOYASAR_MODE`, and `MOYASAR_PUBLISHABLE_KEY` from the
release workflow; Apple Pay and Samsung Pay also use their corresponding
merchant/service ID defines. Provider private keys, Supabase service-role keys,
database passwords, and function credentials stay server-side and must never
be added to Flutter defines or committed files.

## Supabase backend development

Database migrations are under `supabase/migrations`; this repository uses
the imperative migration workflow. Edge Function sources are under
`supabase/functions`, with a Deno lockfile at the repository root.

For isolated local backend work, install the Supabase CLI, Deno, and a
Docker-compatible runtime using the [Supabase local development guide](https://supabase.com/docs/guides/local-development).
Start the local stack, then serve functions with local secrets as described in
the [Edge Function development guide](https://supabase.com/docs/guides/functions/development-environment):

```powershell
supabase start
supabase functions serve --env-file supabase/functions/.env
```

Run the Edge Function tests with the checked-in Deno configuration:

```powershell
deno test --config supabase/functions/deno.json supabase/functions
```

Keep `supabase/functions/.env` out of Git. Do not link a new computer to a
production project for routine setup. `supabase db reset` targets the local
stack by default; adding `--remote` is destructive. Review the target and
migration plan before any hosted database command. This synchronization did
not run migrations, change Supabase data, or deploy functions.
See [how the CLI selects local and hosted targets](https://supabase.com/docs/guides/local-development/local-and-hosted-projects)
before using commands that can modify a hosted project.

## Tests and analysis

Run Flutter checks from each app directory:

```powershell
flutter analyze
flutter test
```

For the admin app:

```powershell
Push-Location app/admin_app
flutter analyze
flutter test
Pop-Location
```

The sync workflow verified dependency resolution from a fresh clone; it did
not run the application test suites or create release builds.

## Local-only files to transfer securely

These files are intentionally excluded from Git and are not in the recovery
branches. Transfer only the items needed for the new computer using the
company password manager or an encrypted channel:

- `.env`, `.env.flutter.json`, `.env.llm`, `.env.phase2.local`, and
  `.env.phase2.manifest.local`.
- `android/key.properties` and `android/new_coffee_release.jks`, only if the
  new computer must sign Android releases. Never put these in GitHub.
- `tools/synthetic_seed/.seed_auth_credentials.json` and
  `tools/synthetic_seed/.seed_*_checkpoint.json` if continuing the optional
  synthetic-data workflow. They can contain credentials or execution state.
- `tools/synthetic_seed/*.sql` if that local-only fixture set is still
  needed. These files are deliberately ignored and must be reviewed before
  use; they are not part of the application migration baseline.
- Any private signing certificates, provider keys, or machine-specific
  Supabase CLI state.

Do not transfer `.dart_tool`, `build`, `.tmp`, browser profiles, or generated
test caches; the Flutter dependency commands recreate those. The local
`.tmp_flutter_sdk` folder is a separate SDK checkout, not project source.
It had been recorded as a Git link without a `.gitmodules` mapping, so the
link is removed from the repository and the local SDK folder remains on the
original computer. Install Flutter separately on the new computer.

## Recovery branches

Recovery branches are kept separate from the active development branch and
are not merged into `main`. After cloning, list them with:

```powershell
git fetch origin
git branch --remotes --list "origin/codex/recovery/*"
```

To work from a recovery branch, create a local branch from the selected
remote reference:

```powershell
git switch --create recover-worktree origin/codex/recovery/worktree-name
```

The `branch-*` backups preserve unpublished local branch tips, and the
`worktree-*` branches preserve combined staged, unstaged, and untracked
snapshots. The `stash-*` branch preserves the existing stash commit. The
original worktrees and stash remain intact on the source computer.

## Daily Git workflow

```powershell
git fetch origin
git switch codex/backend-final-closure
git pull --ff-only
git status --short --branch
# make and review changes
git add path/to/reviewed-file
git commit -m "Describe the change"
git push
```

`push.autoSetupRemote` is enabled in the source checkout. Keep work on the
feature branch until a maintainer approves a merge into `main`. Never add
`.env` files, signing keys, generated build folders, or unreviewed fixtures.

## Codex instructions

Open the repository root in Codex and keep the checked-in `AGENTS.md` files
with their project instructions. The admin app has its own
`app/admin_app/AGENTS.md`. Project skills live under `.agents/skills`; before
running the Momentic `qa` CLI, load the `mo-qa` skill as required by the root
instructions.
