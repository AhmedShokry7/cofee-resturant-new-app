import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/config/app_config.dart';
import 'package:new_coffee/core/services/session_repository.dart';
import 'package:new_coffee/core/services/shared_pref.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/core/startup/backend_health_check.dart';
import 'package:new_coffee/core/startup/preview_theme.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/design/data/repositories/design_repository.dart';
import 'package:new_coffee/core/startup/startup_logging.dart';
import 'package:new_coffee/features/notifications/data/services/push_service.dart';
import 'package:new_coffee/features/notifications/data/services/push_tap_opener.dart';
import 'package:new_coffee/features/location/data/services/location_permission_service.dart';
import 'package:new_coffee/firebase_options.dart';

/// Where the app resumes: the route the customer left, and whether the
/// onboarding is already behind them.
typedef StartupTarget = ({
  String? currentRoute,
  bool onboardingDone,
  bool backendReady,
  PublishedDesign? initialDesign,
});

Future<void>? _firebaseInitialization;

Future<void> _ensureFirebaseInitialized() =>
    _firebaseInitialization ??= _initFirebase();

/// Loads only the local state and backend client needed to compose the app.
///
/// Every step is guarded: none of them may stop the app from starting, because
/// each answers for a service the customer may not need in this session.
///
/// [lastKnownDesign] lets the caller share the single local design read it
/// already started, so the cache is not decoded twice during startup.
Future<StartupTarget> bootstrapApp({
  Future<PublishedDesign?>? lastKnownDesign,
}) async {
  // The reachability probe is a network round trip that only needs the
  // configured URL, so it runs alongside the local reads below instead of
  // waiting for them. Supabase.initialize still waits for its answer.
  final reachable = isSupabaseReachable(AppConfig.supabaseUrl);

  installErrorLogging();

  // Locale first: everything else renders through it.
  await runGuarded('AppLocale.init', () => AppLocale.instance.initialize());

  // آخر مستند منشور صالح على الجهاز قبل أي شبكة: بذرة تُرسم بها
  // الافتتاحية من أول إطار فلا تتبدل إعداداتها عند وصول القراءة.
  PublishedDesign? initialDesign;
  await runGuarded('Design.lastKnown', () async {
    initialDesign =
        await (lastKnownDesign ?? SupabaseDesignRepository().lastKnown());
  });

  // Supabase.initialize may restore an expired session and wait on token
  // refresh. Bound that wait so an offline device reaches an explicit startup
  // error screen instead of remaining on the native white launch surface.
  var backendReady = false;
  await runGuarded('Supabase.init', () async {
    // Supabase.initialize can create a client while its persisted auth session
    // is still failing in the background. Check reachability first so an
    // offline device does not mistake that client for a usable backend.
    if (!await reachable) return;
    final client = await SupabaseService.init().timeout(
      const Duration(seconds: 8),
    );
    backendReady = client != null;
  });

  final target = await _readSavedSession(
    backendReady: backendReady,
    initialDesign: initialDesign,
  );
  // Preview colours are local URL state and can be applied without waiting on
  // any network service.
  await runGuarded('PreviewTheme.apply', () async => applyPreviewTheme());

  return target;
}

/// Starts network and device services after the first frame is on screen.
/// DesignCubit loads the published design itself; this method only prepares
/// Firebase and push delivery, which are optional for rendering the catalogue.
Future<void> startBackgroundServices() async {
  await _ensureFirebaseInitialized();
  await runGuarded('Crashlytics.configure', () async {
    if (kIsWeb || Firebase.apps.isEmpty) return;
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
      kReleaseMode,
    );
  });
  await runGuarded(
    'Push.start',
    () => PushService.start(onOpened: openPushRoute),
  );
}

/// Restores the first-run permission prompts before a new customer reaches
/// Welcome. The OS owns the final decision; this flag only prevents asking on
/// every subsequent launch after the customer has answered once.
Future<void> requestFirstLaunchPermissions() async {
  if (kIsWeb ||
      await SharedPref.getValue(key: 'first_launch_permissions_requested') ==
          'true') {
    return;
  }

  // Save before opening system UI, so an app pause/restart while a prompt is
  // visible cannot cause the next launch to stack the same prompt again.
  await SharedPref.setValue(
    key: 'first_launch_permissions_requested',
    value: 'true',
  );

  await runGuarded(
    'Location.first_launch_permission',
    () async => LocationPermissionService.requestForUserIntent(),
  );

  await _ensureFirebaseInitialized();
  if (Firebase.apps.isEmpty) return;
  await runGuarded(
    'Push.first_launch_permission',
    () async => FirebaseMessaging.instance.requestPermission(),
  );
}

/// A missing platform setup is logged but never blocks the app from starting.
Future<void> _initFirebase() async {
  if (kIsWeb) return;
  final hasNativeFirebase =
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  if (!hasNativeFirebase) return;

  // Android uses generated Firebase options; iOS uses its native
  // GoogleService-Info.plist.
  await runGuarded(
    'Firebase.init',
    () => Firebase.initializeApp(
      options: defaultTargetPlatform == TargetPlatform.android
          ? DefaultFirebaseOptions.currentPlatform
          : null,
    ),
  );
}

/// The saved session decides where the app resumes. Reading it can fail on a
/// locked profile, and the app still has to start.
Future<StartupTarget> _readSavedSession({
  required bool backendReady,
  PublishedDesign? initialDesign,
}) async {
  const session = SessionRepository();
  String? currentRoute;
  var onboardingDone = false;
  await runGuarded('Session.read', () async {
    currentRoute = await session.currentRoute();
    onboardingDone = await session.hasCompletedOnboarding();
  });
  return (
    currentRoute: currentRoute,
    onboardingDone: onboardingDone,
    backendReady: backendReady,
    initialDesign: initialDesign,
  );
}
