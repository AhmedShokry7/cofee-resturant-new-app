import 'package:new_coffee/core/feedback/app_toastification.dart';
import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/payment/data/moyasar_checkout_config.dart';
import 'package:new_coffee/features/payment/data/payment_redirect_policy.dart';
import 'package:new_coffee/features/payment/data/repositories/moyasar_recovery_repository.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:url_launcher/url_launcher.dart';

class MoyasarRecoveryBanner extends StatefulWidget {
  const MoyasarRecoveryBanner({
    super.key,
    this.repository,
    this.blockedAttempts,
  });

  final List<MoyasarRecoverableAttempt>? blockedAttempts;

  static Future<void> showBlocked(
    BuildContext context,
    MoyasarRecoveryRepository repository,
    List<MoyasarRecoverableAttempt> attempts,
  ) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      content: MoyasarRecoveryBanner(
        repository: repository,
        blockedAttempts: attempts,
      ),
      actions: [CloseButton(onPressed: () => Navigator.pop(context))],
    ),
  );

  final MoyasarRecoveryRepository? repository;

  @override
  State<MoyasarRecoveryBanner> createState() => _MoyasarRecoveryBannerState();
}

class _MoyasarRecoveryBannerState extends State<MoyasarRecoveryBanner>
    with WidgetsBindingObserver {
  late Future<List<MoyasarRecoverableAttempt>> _recovery;
  MoyasarRecoveryRepository? _repository;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _repository =
        widget.repository ??
        (MoyasarCheckoutConfig.isConfigured &&
                SupabaseService.isReady &&
                SupabaseService.isSignedIn
            ? MoyasarRecoveryRepository()
            : null);
    final initial = widget.blockedAttempts;
    if (initial == null) {
      _reload();
    } else {
      _recovery = Future.value(initial);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) setState(_reload);
  }

  void _reload() {
    _recovery =
        _repository?.recover() ??
        Future.value(const <MoyasarRecoverableAttempt>[]);
  }

  @override
  Widget build(BuildContext context) {
    if (!MoyasarCheckoutConfig.isConfigured) return const SizedBox.shrink();
    return FutureBuilder<List<MoyasarRecoverableAttempt>>(
      future: _recovery,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Text(S.paymentRecoveryChecking),
          );
        }
        final blocked = widget.blockedAttempts;
        final attempts = (snapshot.data ?? const <MoyasarRecoverableAttempt>[])
            .where(
              (item) =>
                  blocked == null ||
                  blocked.any(
                    (old) =>
                        old.paymentId == item.paymentId &&
                        old.kind == item.kind,
                  ),
            )
            .toList();
        final unresolved = attempts.where((item) => item.isUnresolved).toList();
        final recovered = attempts
            .where((item) => item.status == 'finalized')
            .toList();
        final redirect = unresolved.isEmpty
            ? null
            : PaymentRedirectPolicy.parseMoyasarTransaction(
                _repository?.transactionUrlFor(unresolved.first.paymentId) ??
                    '',
              );
        if (unresolved.isEmpty && recovered.isEmpty && !snapshot.hasError) {
          if (blocked != null) {
            final failed =
                attempts.length == blocked.length &&
                attempts.every((a) => a.status == 'failed');
            return Text(
              failed ? S.previousPaymentFailed : S.paymentRecoveryUnavailable,
            );
          }
          return const SizedBox.shrink();
        }
        return Container(
          margin: const EdgeInsets.only(bottom: AppSpacing.lg),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColor.lightGreyColor,
            borderRadius: BorderRadius.circular(AppRadius.r16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                snapshot.hasError
                    ? S.paymentRecoveryUnavailable
                    : unresolved.isNotEmpty
                    ? S.paymentRecoveryPending
                    : S.paymentRecoveryCompleted,
              ),
              if (unresolved.isNotEmpty)
                SelectableText(unresolved.first.paymentId),
              if (redirect != null)
                CustomTextButton(
                  onPressed: () async {
                    var opened = false;
                    try {
                      opened = await launchUrl(
                        redirect,
                        mode: LaunchMode.externalApplication,
                      );
                    } catch (_) {
                      // Keep the unresolved attempt visible and retryable.
                    }
                    if (!opened && context.mounted) {
                      ScaffoldMessenger.of(context).showAppToast(
                        SnackBar(content: Text(S.paymentRetryLater)),
                      );
                    }
                  },
                  child: Text(S.paymentContinueAuthentication),
                ),
              CustomTextButton(
                onPressed: () => setState(_reload),
                child: Text(S.retry),
              ),
            ],
          ),
        );
      },
    );
  }
}
