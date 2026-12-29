import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/features/identity/presentation/customer_identity_page.dart';

Widget _wrapIdentity(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('shows unavailable server status and hides suspension control', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    await tester.pumpWidget(
      _wrapIdentity(const CustomerIdentityPage(canManage: true)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Published policy unavailable'), findsOneWidget);
    expect(
      find.text('Operational status is unavailable from the server.'),
      findsOneWidget,
    );
    expect(find.byType(OutlinedButton), findsNothing);
  });
  testWidgets('read-only staff cannot see SMS mutation controls', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    await tester.pumpWidget(
      _wrapIdentity(const CustomerIdentityPage(canManage: false)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Read only'), findsOneWidget);
    expect(find.byType(OutlinedButton), findsNothing);
  });

  testWidgets(
    'manager cannot mutate SMS without the versioned server contract',
    (tester) async {
      AppLocale.instance.debugSet(AppLanguage.english);
      final client = SupabaseClient(
        'https://test-project.supabase.co',
        'test-publishable-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((request) async {
          if (request.url.path.endsWith('/rpc/admin_sms_operational_status')) {
            return http.Response(
              jsonEncode({
                'suspended': false,
                'usage_limits': {'daily_request_limit': 100},
              }),
              200,
              headers: const {'content-type': 'application/json'},
              request: request,
            );
          }
          return http.Response('{}', 200, request: request);
        }),
      );
      await tester.pumpWidget(
        _wrapIdentity(CustomerIdentityPage(canManage: true, client: client)),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          'SMS control contract is not verified; controls are disabled.',
        ),
        findsOneWidget,
      );
      expect(find.text('Suspend sending'), findsNothing);
      expect(find.text('Save usage limit'), findsNothing);
      expect(find.text('Refresh provider status'), findsNothing);
    },
  );

  testWidgets('manager suspension and usage controls call audited RPCs', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    var suspended = false;
    var dailyLimit = 100;
    var providerAvailability = 'unknown';
    var providerRefreshCalls = 0;
    final calls = <String, Map<String, dynamic>>{};
    final client = SupabaseClient(
      'https://test-project.supabase.co',
      'test-publishable-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        final rpc = request.url.pathSegments.last;
        if (request.method == 'POST') {
          calls[rpc] = request.body.isEmpty
              ? <String, dynamic>{}
              : jsonDecode(request.body) as Map<String, dynamic>;
        }
        if (rpc == 'customer_verification_policy') {
          return http.Response(
            jsonEncode({
              'mode': 'email_first',
              'version': 1,
              'services': {
                'cash_on_delivery': {'requires_verified_phone': true},
                'online_payment': {'requires_verified_phone': false},
                'reservation': {'requires_verified_phone': false},
              },
            }),
            200,
            headers: const {'content-type': 'application/json'},
            request: request,
          );
        }
        if (rpc == 'admin_sms_operational_status') {
          return http.Response(
            jsonEncode({
              'suspended': suspended,
              'sms_controls_version': 1,
              'selected_provider': 'infobip',
              'configured': null,
              'provider_availability': providerAvailability,
              'operating_mode': providerAvailability == 'available'
                  ? 'configured_available'
                  : 'configured_not_live_verified',
              'active_submissions': 2,
              'delivery_counts': {
                'submitted': 3,
                'delivered': 0,
                'rejected': 1,
                'failed': 0,
                'uncertain': 1,
              },
              'recent_audit': [
                {
                  'action': 'provider_status',
                  'reason': 'Admin requested provider status refresh',
                  'created_at': '2026-12-16T09:00:00Z',
                },
                {
                  'action': 'usage_limits',
                  'reason': 'Owner approved temporary cap',
                  'created_at': '2026-12-16T09:00:00Z',
                },
              ],
              'usage_limits': {
                'daily_request_limit': dailyLimit,
                'daily_attempts': 4,
                'phone_per_hour': 5,
                'account_per_hour': 8,
                'ip_per_hour': 30,
                'phone_resend_cooldown_seconds': 30,
              },
              'providers': [
                {
                  'name': 'infobip',
                  'configured': null,
                  'availability': providerAvailability,
                  'balance_availability': 'unavailable',
                  'balance_status': 'unavailable',
                },
              ],
            }),
            200,
            headers: const {'content-type': 'application/json'},
            request: request,
          );
        }
        if (rpc == 'admin_set_sms_suspension') {
          suspended =
              (jsonDecode(request.body) as Map<String, dynamic>)['p_suspended']
                  as bool;
          return http.Response('', 204, request: request);
        }
        if (rpc == 'admin_set_sms_daily_request_limit') {
          dailyLimit =
              (jsonDecode(request.body) as Map<String, dynamic>)['p_limit']
                  as int;
          return http.Response('', 204, request: request);
        }
        return http.Response('unexpected RPC', 404, request: request);
      }),
    );
    await tester.pumpWidget(
      _wrapIdentity(
        CustomerIdentityPage(
          canManage: true,
          client: client,
          refreshSmsProviderStatus: () async {
            providerRefreshCalls++;
            providerAvailability = 'available';
          },
        ),
      ),
    );
    expect(
      tester
          .widget<CustomerIdentityPage>(find.byType(CustomerIdentityPage))
          .client,
      same(client),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('availability: unknown'), findsWidgets);
    expect(find.textContaining('Submitted: 3'), findsOneWidget);
    expect(find.text('Unavailable'), findsOneWidget);
    expect(
      find.textContaining('Authorized submissions in progress: 2'),
      findsOneWidget,
    );
    expect(find.textContaining('Owner approved temporary cap'), findsOneWidget);
    expect(find.text('Refreshed provider status'), findsOneWidget);

    final refreshButton = find.text('Refresh provider status');
    await tester.ensureVisible(refreshButton);
    await tester.tap(refreshButton);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(providerRefreshCalls, 1);
    expect(find.textContaining('account API available'), findsWidgets);
    expect(
      find.textContaining('this does not mean an SMS was delivered'),
      findsOneWidget,
    );

    final smsReasonField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.labelText == 'Action reason (required for audit)',
    );
    await tester.enterText(smsReasonField, 'Emergency maintenance');
    final suspendButton = find.text('Suspend sending');
    await tester.ensureVisible(suspendButton);
    await tester.pump();
    await tester.tap(suspendButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(suspended, isTrue);
    expect(calls['admin_set_sms_suspension'], {
      'p_suspended': true,
      'p_reason': 'Emergency maintenance',
    });

    await tester.enterText(smsReasonField, 'Daily operating limit review');
    final dailyLimitField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.labelText ==
              'Daily provider-request cap (1–10000)',
    );
    await tester.enterText(dailyLimitField, '80');
    final saveLimitButton = find.text('Save usage limit');
    await tester.ensureVisible(saveLimitButton);
    await tester.pump();
    await tester.tap(saveLimitButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(dailyLimit, 80);
    expect(calls['admin_set_sms_daily_request_limit'], {
      'p_limit': 80,
      'p_reason': 'Daily operating limit review',
    });
  });

  testWidgets('permission denial is explicit and does not expose controls', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    final client = SupabaseClient(
      'https://test-project.supabase.co',
      'test-publishable-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/rpc/customer_verification_policy')) {
          return http.Response(
            jsonEncode({
              'mode': 'email_first',
              'version': 1,
              'services': {
                'cash_on_delivery': {'requires_verified_phone': true},
              },
            }),
            200,
            request: request,
          );
        }
        return http.Response(
          jsonEncode({'code': '42501', 'message': 'permission denied'}),
          403,
          headers: const {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    await tester.pumpWidget(
      _wrapIdentity(CustomerIdentityPage(canManage: true, client: client)),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('You do not have permission to view SMS operational status.'),
      findsOneWidget,
    );
    expect(find.text('Suspend sending'), findsNothing);
    expect(find.text('Save usage limit'), findsNothing);
  });

  testWidgets('manager controls verified phone for all customer workflows', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    Map<String, dynamic>? submittedPolicy;
    final client = SupabaseClient(
      'https://test-project.supabase.co',
      'test-publishable-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        final rpc = request.url.pathSegments.last;
        if (rpc == 'customer_verification_policy') {
          return http.Response(
            jsonEncode({
              'mode': 'email_first',
              'version': 2,
              'services': {
                'cash_on_delivery': {
                  'requires_verified_phone': true,
                  'requires_valid_contact_phone': true,
                  'requires_authenticated_customer': true,
                },
                'online_payment': {
                  'requires_verified_phone': true,
                  'requires_valid_contact_phone': true,
                  'requires_authenticated_customer': true,
                },
                'reservation': {
                  'requires_verified_phone': true,
                  'requires_valid_contact_phone': true,
                  'requires_authenticated_customer': true,
                },
              },
              'authentication': {
                'email_password_requires_verified_email': true,
                'email_otp_requires_verified_email': true,
                'approved_trusted_identity': [],
              },
              'contact': {
                'fulfillment_requires_valid_contact_phone': true,
                'contact_phone_requires_verification': false,
              },
              'sensitive_operations': {'require_recent_reauthentication': true},
              'phone_otp': {'available_only_when_provider_operational': true},
              'customer_phone_verification': {
                'required_for_customer_workflows': true,
              },
              'demo': {'enabled': false, 'authorized_customer_ids': []},
            }),
            200,
            request: request,
          );
        }
        if (rpc == 'admin_sms_operational_status') {
          return http.Response(
            jsonEncode({'suspended': true, 'providers': []}),
            200,
            request: request,
          );
        }
        if (rpc == 'admin_update_customer_verification_policy') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          submittedPolicy = body['p_policy'] as Map<String, dynamic>;
          return http.Response('3', 200, request: request);
        }
        return http.Response('{}', 200, request: request);
      }),
    );

    await tester.pumpWidget(
      _wrapIdentity(CustomerIdentityPage(canManage: true, client: client)),
    );
    await tester.pumpAndSettle();
    final toggle = find.byKey(
      const ValueKey('customer-phone-verification-toggle'),
    );
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    expect(find.text('Authorized demo customer Auth UUIDs'), findsNothing);
    final reason = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.labelText == 'Change reason (required for audit)',
    );
    await tester.ensureVisible(reason);
    await tester.enterText(reason, 'Temporarily allow email-first workflows');
    final save = find.text('Save policy');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(submittedPolicy?['customer_phone_verification'], {
      'required_for_customer_workflows': false,
    });
    expect(submittedPolicy?['demo'], {
      'enabled': false,
      'authorized_customer_ids': <dynamic>[],
    });
    final services = submittedPolicy?['services'] as Map;
    for (final service in [
      'online_payment',
      'cash_on_delivery',
      'reservation',
    ]) {
      expect((services[service] as Map)['requires_verified_phone'], isFalse);
      expect(
        (services[service] as Map)['requires_valid_contact_phone'],
        isTrue,
      );
    }
    expect(
      (services['cash_on_delivery'] as Map)['requires_authenticated_customer'],
      isTrue,
    );
  });
}
