import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/app.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/startup/app_bootstrap.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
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
  const StartupGate({super.key, this.load});

  @visibleForTesting
  final Future<StartupTarget> Function()? load;

  @override
  State<StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<StartupGate> {
  StartupTarget? _startup;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    setState(() {
      _startup = null;
      _loading = true;
    });
    try {
      final startup = await (widget.load ?? bootstrapApp)();
      if (!mounted) return;
      setState(() => _startup = startup);
      if (startup.backendReady) unawaited(startBackgroundServices());
    } catch (_) {
      if (!mounted) return;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final startup = _startup;
    if (startup?.backendReady == true) {
      return MyApp(
        currentRoute: startup!.currentRoute,
        onboardingDone: startup.onboardingDone,
      );
    }

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeClass.light(),
      home: Directionality(
        textDirection: AppLocale.instance.textDirection,
        child: Scaffold(
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_loading)
                      const CircularProgressIndicator()
                    else
                      const Icon(
                        Icons.cloud_off_outlined,
                        size: AppIconSize.block,
                      ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      _loading ? S.startupConnecting : S.startupOffline,
                      textAlign: TextAlign.center,
                    ),
                    if (!_loading) ...[
                      const SizedBox(height: AppSpacing.lg),
                      CustomFilledButton(
                        onPressed: _start,
                        child: Text(S.retry),
                      ),
                    ],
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
