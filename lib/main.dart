import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/app.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/startup/app_bootstrap.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/features/design/data/model/native_section.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/design/data/repositories/design_repository.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';

/// The entry point.
///
/// Render the startup surface immediately, then bootstrap local state and the
/// backend. A stalled session refresh must not leave a white launch screen.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const StartupGate());
}

class StartupGate extends StatefulWidget {
  const StartupGate({
    super.key,
    this.load,
    this.startupTimeout = const Duration(seconds: 15),
    this.designReadTimeout = const Duration(seconds: 1),
  });

  @visibleForTesting
  final Future<StartupTarget> Function()? load;
  @visibleForTesting
  final Duration startupTimeout;
  @visibleForTesting
  final Duration designReadTimeout;

  @override
  State<StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<StartupGate> {
  StartupTarget? _startup;
  bool _loading = true;
  int _startGeneration = 0;

  /// آخر مستند منشور صالح على الجهاز: تُقرأ محليًا أولًا فتُرسم شاشة
  /// البدء بعلامة الافتتاحية المنشورة نفسها من أول إطار، لا بدوّار
  /// ونص مؤقتين يختفيان ثم تظهر الافتتاحية بشكل مختلف.
  PublishedDesign? _initialDesign;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final generation = ++_startGeneration;
    setState(() {
      _startup = null;
      _loading = true;
      _initialDesign = null;
    });
    // One local read serves both the splash colours here and the startup
    // target, so the design cache is decoded once per launch. Bound the Future
    // itself because bootstrapApp awaits it again after this first frame.
    final designRead = SupabaseDesignRepository().lastKnown().timeout(
      widget.designReadTimeout,
      onTimeout: () => null,
    );
    // Start backend/session bootstrap alongside the cosmetic splash cache read.
    // Waiting for that read first used to add its full timeout to cold starts.
    final startupFuture =
        (widget.load ?? () => bootstrapApp(lastKnownDesign: designRead))();
    PublishedDesign? cachedDesign;
    try {
      cachedDesign = await designRead;
      if (mounted && generation == _startGeneration && cachedDesign != null) {
        setState(() => _initialDesign = cachedDesign);
      }
    } catch (_) {
      // قراءة محلية فاشلة تعني علامة افتراضية كما هي، لا عطل إقلاع.
    }
    try {
      final startup = await startupFuture.timeout(
        widget.startupTimeout,
        onTimeout: () => (
          currentRoute: null,
          onboardingDone: false,
          backendReady: false,
          initialDesign: cachedDesign,
        ),
      );
      if (!mounted || generation != _startGeneration) return;
      setState(() => _startup = startup);
      if (startup.backendReady) unawaited(startBackgroundServices());
    } catch (_) {
      if (!mounted || generation != _startGeneration) return;
    } finally {
      if (mounted && generation == _startGeneration) {
        setState(() => _loading = false);
      }
    }
  }

  /// لون خلفية البدء من إعدادات الافتتاحية المنشورة بالكاش إن وُجدت:
  /// شاشة البدء نفسها فارغة بهذا اللون، والعلامة تظهر مرة واحدة
  /// بحركتها المنشورة في شاشة الافتتاحية بعدها — لا تظهر صورتان
  /// متتاليتان (واحدة هنا وأخرى هناك) ولا تعاد حركتها مرتين.
  SplashSettings get _gateSettings {
    final cached = _initialDesign;
    return cached == null
        ? const SplashSettings()
        : SplashSettings.fromSections(cached.sectionsFor('splash'));
  }

  @override
  Widget build(BuildContext context) {
    final startup = _startup;
    if (startup?.backendReady == true) {
      return MyApp(
        currentRoute: startup!.currentRoute,
        onboardingDone: startup.onboardingDone,
        initialDesign: startup.initialDesign ?? _initialDesign,
      );
    }

    // أثناء الإقلاع: خلفية فارغة بلون الافتتاحية المنشورة نفسه،
    // فلا تُرى مرحلة وسيطة ولا تظهر العلامة إلا مرة واحدة في
    // شاشة الافتتاحية بحركتها المنشورة. نص «جارٍ إعداد التطبيق»
    // حُذف من هذه الحالة تمامًا؛ ويبقى نص عدم الاتصال لحالة
    // الفشل الوظيفية وحدها مع زر إعادة المحاولة.
    final gateSettings = _gateSettings;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeClass.light(),
      home: Directionality(
        textDirection: AppLocale.instance.textDirection,
        child: Scaffold(
          backgroundColor: SplashSettings.colorFromHex(
            gateSettings.backgroundColor,
            fallback: AppColor.background,
          ),
          body: SafeArea(
            child: Center(
              child: _loading
                  ? Semantics(
                      label: S.startupConnecting,
                      liveRegion: true,
                      child: const CircularProgressIndicator(),
                    )
                  : Padding(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.cloud_off_outlined,
                            size: AppIconSize.block,
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          Text(S.startupOffline, textAlign: TextAlign.center),
                          const SizedBox(height: AppSpacing.lg),
                          CustomFilledButton(
                            onPressed: _start,
                            child: Text(S.retry),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
