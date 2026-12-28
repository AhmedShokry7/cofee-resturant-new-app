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
import 'package:new_coffee/features/notifications/data/repositories/push_repository.dart';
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
  // The reachability probe and Supabase initialization are independent startup
  // work. Running them together avoids serially paying the reachability retry
  // delay and then the session-refresh timeout on a cold connection.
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
    // Supabase.initialize may restore an expired session and wait on token
    // refresh. Bound it while the unauthenticated health probe runs in parallel.
    final results = await Future.wait<Object?>([
      reachable,
      SupabaseService.init().timeout(const Duration(seconds: 8)),
    ]);
    backendReady = results[0] == true && results[1] != null;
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

/// Requests first-run permissions after Welcome is visible. The OS owns the
/// final decision; record completion only after both system APIs return, so a
/// startup interruption or missing Firebase setup does not permanently skip
/// a permission request that never reached the operating system.
Future<void> requestFirstLaunchPermissions() async {
  if (kIsWeb ||
      await SharedPref.getValue(key: 'first_launch_permissions_requested') ==
          'true') {
    return;
  }

  var locationResponded = false;
  var pushResponded = false;
  try {
    await LocationPermissionService.requestForUserIntent();
    locationResponded = true;
  } catch (error, stackTrace) {
    logFailure('Location.first_launch_permission', error, stackTrace);
  }

  await _ensureFirebaseInitialized();
  if (Firebase.apps.isNotEmpty) {
    try {
      // The location sheet's result can reach us a beat before the host
      // activity has fully resumed, and the messaging plugin answers
      // denied without ever showing its sheet in that window. Give the
      // resume a moment, and retry once if the first answer was not a
      // grant, so the notification sheet actually gets its chance.
      await Future<void>.delayed(const Duration(milliseconds: 600));
      var settings = await FirebaseMessaging.instance.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        await Future<void>.delayed(const Duration(milliseconds: 800));
        settings = await FirebaseMessaging.instance.requestPermission();
      }
      if (kDebugMode) {
        debugPrint(
          '[Push.first_launch_permission] ${settings.authorizationStatus}',
        );
      }
      pushResponded = true;
      // Sign-in may finish while the OS prompt is open. Reconcile after its
      // answer as well, otherwise the earlier auth callback can have checked
      // the device before permission was granted and never register the token.
      if (SupabaseService.isSignedIn) {
        await PushService.syncGrantedPermission(const PushRepositoryImpl());
      }
    } catch (error, stackTrace) {
      logFailure('Push.first_launch_permission', error, stackTrace);
    }
  }

  if (locationResponded && pushResponded) {
    await SharedPref.setValueConfirmed(
      key: 'first_launch_permissions_requested',
      value: 'true',
    );
  }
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
