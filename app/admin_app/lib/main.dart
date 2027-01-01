import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:toastification/toastification.dart';
import 'package:admin_app/core/config/app_config.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/error/admin_error_log.dart';
import 'package:admin_app/core/startup/preferences_recovery.dart'
    as preferences_recovery;
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/core/theme/admin_readable_text_scaler.dart';
import 'package:admin_app/core/theme/app_theme.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:admin_app/features/auth/domain/usecases/check_session.dart';
import 'package:admin_app/features/auth/domain/usecases/sign_in.dart';
import 'package:admin_app/features/auth/domain/usecases/sign_out.dart';
import 'package:admin_app/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:admin_app/features/auth/presentation/bloc/auth_event.dart';
import 'package:admin_app/features/auth/presentation/pages/auth_gate.dart';
import 'package:admin_app/features/auth/presentation/services/invitation_link_dispatcher.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _installErrorHandlers();

  await _guard(
    'preferences.recovery',
    () => preferences_recovery.repairZeroFilledPreferences(),
  );

  await initializeAdminPreferencesAndLinks(
    locale: AppLocale.instance.initialize,
    theme: AppTheme.instance.initialize,
    links: InvitationLinkDispatcher.instance.start,
  );
  // Supabase may wait while restoring a persisted web session. Keep the
  // unauthenticated login screen reachable even if that restore stalls.
  await _guard(
    'supabase.init',
    () => SupabaseService.init().timeout(const Duration(seconds: 8)),
  );

  AppConfig.debugLogConfiguration();
  runApp(const AdminApp());
}

Future<void> initializeAdminPreferencesAndLinks({
  required AsyncCallback locale,
  required AsyncCallback theme,
  required AsyncCallback links,
}) async {
  // Preferences have been repaired. Complete link setup before Supabase.
  await Future.wait<void>([
    _guard('locale.init', locale),
    _guard('theme.init', theme),
    _guard('invitation_links.init', links),
  ]);
}

/// معالجات الأخطاء العامة: بدونها يبتلع الإصدار المُطلَق كل خطأ بعد
/// `runApp` ويخرج الأدمن من الشاشة دون أثر يُقرأ، فيبقى العطل بلا شاهد.
///
/// أخطاء الـ framework تُعرض تفصيليًا في وضع التطوير فقط، أما السجلات
/// المحلية فتحتفظ باسم العملية ونوع الاستثناء دون نص الرسالة.
void _installErrorHandlers() {
  FlutterError.onError = (details) {
    if (kDebugMode) FlutterError.presentError(details);
    _logUncaught('FlutterError', details.exception, details.stack);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    _logUncaught('UncaughtError', error, stack);
    return true;
  };
}

Future<void> _guard(String label, Future<void> Function() action) async {
  try {
    await action();
  } catch (error, stackTrace) {
    _logUncaught(label, error, stackTrace);
  }
}

/// Emits bounded diagnostics without serializing provider or user text.
void _logUncaught(String label, Object error, StackTrace? stackTrace) {
  logAdminError(operation: label, error: error, stackTrace: stackTrace);
}

/// جذر التطبيق: يبني الاعتماديات مرة واحدة ويوفرها لشجرة الواجهة.
class AdminApp extends StatefulWidget {
  const AdminApp({super.key});

  @override
  State<AdminApp> createState() => _AdminAppState();
}

class _AdminAppState extends State<AdminApp> {
  late final AuthBloc _authBloc = _createAuthBloc();

  /// نقطة تركيب الاعتماديات: الطبقات تُبنى هنا فقط، لا داخل الواجهات.
  AuthBloc _createAuthBloc() {
    final repository = SupabaseAuthRepository();
    return AuthBloc(
      checkSessionUseCase: CheckSessionUseCase(repository),
      signInUseCase: SignInUseCase(repository),
      signOutUseCase: SignOutUseCase(repository),
    )..add(const AuthSessionCheckRequested());
  }

  @override
  void dispose() {
    _authBloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AuthBloc>.value(
      value: _authBloc,
      child: ListenableBuilder(
        listenable: Listenable.merge([AppLocale.instance, AppTheme.instance]),
        builder: (context, _) {
          return ToastificationWrapper(
            config: const ToastificationConfig(
              alignment: AlignmentDirectional.topCenter,
              itemWidth: AppDimensions.toastWidth,
              maxToastLimit: 4,
            ),
            child: MaterialApp(
              title: S.appName,
              debugShowCheckedModeBanner: false,
              theme: ThemeClass.light(),
              darkTheme: ThemeClass.dark(),
              themeMode: AppTheme.instance.materialThemeMode,
              locale: AppLocale.instance.locale,
              supportedLocales: const <Locale>[Locale('en'), Locale('ar')],
              // `material_ui` has its own localization classes; Flutter's
              // delegates are not recognized by its Material widgets.
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              builder: (context, child) {
                final mediaQuery = MediaQuery.of(context);
                return MediaQuery(
                  data: mediaQuery.copyWith(
                    textScaler: AdminReadableTextScaler(mediaQuery.textScaler),
                  ),
                  child: Directionality(
                    textDirection: AppLocale.instance.textDirection,
                    child: child ?? const SizedBox.shrink(),
                  ),
                );
              },
              home: const AuthGate(),
            ),
          );
        },
      ),
    );
  }
}
