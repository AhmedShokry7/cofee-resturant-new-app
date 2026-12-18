// Local visual QA entry point. Uses clearly labelled synthetic fixture data;
// this target is not referenced by production application startup.
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/features/payments/data/models/admin_payment.dart';
import 'package:admin_app/features/payments/data/models/moyasar_control_status.dart';
import 'package:admin_app/features/payments/data/repositories/moyasar_reliability_repository.dart';
import 'package:admin_app/features/payments/presentation/pages/payment_control_center_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final locale = Uri.base.queryParameters['locale'] == 'ar'
      ? AppLanguage.arabic
      : AppLanguage.english;
  // ignore: invalid_use_of_visible_for_testing_member
  AppLocale.instance.debugSet(locale);
  runApp(_PaymentControlPreview(locale: locale));
}

class _PaymentControlPreview extends StatelessWidget {
  const _PaymentControlPreview({required this.locale});
  final AppLanguage locale;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: Locale(locale.code),
    supportedLocales: const [Locale('en'), Locale('ar')],
    theme: ThemeClass.light(),
    home: Directionality(
      textDirection: locale.isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: LayoutBuilder(
          builder: (context, constraints) {
            final requested = Uri.base.queryParameters['viewport'];
            final mobile = requested == 'mobile';
            final size = mobile ? const Size(390, 844) : const Size(1280, 900);
            final width = mobile ? size.width : constraints.maxWidth;
            final height = mobile ? size.height : constraints.maxHeight;
            return Center(
              child: SizedBox(
                width: width,
                height: height,
                child: MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(size: Size(width, height)),
                  child: Column(
                    children: [
                      Container(
                        width: double.infinity,
                        color: Theme.of(context).colorScheme.tertiaryContainer,
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          locale.isArabic
                              ? 'بيانات اصطناعية لمعاينة الواجهة فقط — لا توجد بيانات مالية حقيقية'
                              : 'Synthetic visual fixture only — no real financial data',
                          textAlign: TextAlign.center,
                        ),
                      ),
                      Expanded(
                        child: PaymentControlCenterPage(
                          payments: const <AdminPayment>[],
                          onPrint: (_) {},
                          reliabilityRepository: _PreviewRepository(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}

class _PreviewRepository extends MoyasarReliabilityRepository {
  _PreviewRepository()
    : super(
        client: SupabaseClient(
          'https://visual-fixture.invalid',
          'visual-fixture-key',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );

  @override
  Future<List<MoyasarReliabilityItem>> load() async => const [];

  @override
  Future<List<MoyasarSettlementRow>> loadSettlements({
    int offset = 0,
    DateTime? dateFrom,
    DateTime? dateToExclusive,
    String? branchId,
  }) async => const [];

  @override
  Future<List<MoyasarUnsettledPayment>> loadUnsettled() async => const [];

  @override
  Future<MoyasarControlStatus> loadControlStatus() async =>
      const MoyasarControlStatus(
        mode: 'sandbox',
        credentialsConfigured: true,
        configurationVerifiedAt: null,
        methods: [
          MoyasarMethodStatus(
            code: 'card',
            databaseEnabled: true,
            online: true,
            requiresSavedCard: false,
            serverEnabled: true,
            merchantVerified: true,
          ),
          MoyasarMethodStatus(
            code: 'mada',
            databaseEnabled: true,
            online: true,
            requiresSavedCard: false,
            serverEnabled: true,
            merchantVerified: true,
          ),
          MoyasarMethodStatus(
            code: 'stc_pay',
            databaseEnabled: false,
            online: true,
            requiresSavedCard: false,
            serverEnabled: true,
            merchantVerified: false,
          ),
        ],
        workers: [
          MoyasarWorkerStatus(
            name: 'recovery',
            health: WorkerHealth.healthy,
            enabled: true,
          ),
          MoyasarWorkerStatus(
            name: 'settlement',
            health: WorkerHealth.disabled,
            enabled: false,
          ),
        ],
        transactionCount: 12,
        refundCount: 2,
        settlementCount: 4,
        recoveryIssueCount: 1,
        settlementIssueCount: 0,
        webhookReceiptCount: 32,
        webhookFailureCount: 1,
        webhookDuplicateCount: 5,
        webhookVisible: true,
        webhookReceipts: [],
        notificationPendingCount: 0,
        notificationEventCount: 4,
        notificationDeliveryCount: 4,
        notificationsActivated: false,
        suspended: false,
        suspensionReason: null,
        canManageMethods: true,
        canManageSuspension: true,
        canViewGlobalConfig: true,
        canViewAudit: true,
        webhookConfigured: true,
        merchantCapabilities: 'partially_verified',
      );

  @override
  Future<void> requestRecheck(String paymentId) async {}
}
