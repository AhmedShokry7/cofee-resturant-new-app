import 'dart:convert';

import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/features/admin_assistant/presentation/manager/admin_assistant_cubit.dart';
import 'package:admin_app/main.dart' as admin_app;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('authorized owner creates, verifies, and cancels test products', (
    tester,
  ) async {
    if (!const bool.fromEnvironment('RUN_LIVE_ADMIN_ASSISTANT_TEST')) {
      fail('Pass --dart-define=RUN_LIVE_ADMIN_ASSISTANT_TEST=true explicitly.');
    }

    final testFlutterErrorHandler = FlutterError.onError;
    await admin_app.main();
    FlutterError.onError = testFlutterErrorHandler;
    await _pumpUntil(
      tester,
      () => SupabaseService.isReady,
      const Duration(seconds: 45),
      'Supabase client did not initialize.',
    );
    expect(SupabaseService.isSignedIn, isTrue);

    final launcher = find.byKey(const ValueKey('assistant_launcher_image'));
    await _pumpUntil(
      tester,
      () => launcher.evaluate().isNotEmpty,
      const Duration(seconds: 45),
      'Admin assistant launcher did not render.',
    );
    await tester.tap(launcher);
    await tester.pump(const Duration(milliseconds: 300));
    final input = find.byKey(const ValueKey('admin_assistant_message_input'));
    await _pumpUntil(
      tester,
      () => input.evaluate().isNotEmpty,
      const Duration(seconds: 15),
      'Assistant composer did not open.',
    );
    final cubit = tester.element(input).read<AdminAssistantCubit>();

    final suffix = DateTime.now().microsecondsSinceEpoch.toString();
    final alreadyCreated = await _findTestProduct('AI_TEST_ONLY_');
    final createEnglish =
        alreadyCreated?['name_en'] as String? ?? 'AI_TEST_ONLY_$suffix';
    final createArabic =
        alreadyCreated?['name_ar'] as String? ?? 'اختبار فقط لا يباع $suffix';
    if (alreadyCreated == null) {
      final preview = await _ask(
        tester,
        cubit,
        'جهز معاينة فقط لإنشاء منتج اختبار باسم "$createEnglish" والاسم العربي "$createArabic"، بسعر 1 ريال، في فئة "اختبار مرحلي 1.3 (غير نشط)". لا تنفذ قبل تأكيدي.',
      );
      expect(_tools(preview), contains('prepare_product_creation'));
      expect(preview.actionPreview, isNotNull);
      expect(jsonEncode(preview.actionPreview), contains(createArabic));
      expect(find.text('تأكيد الحفظ'), findsOneWidget);

      await tester.ensureVisible(find.text('تأكيد الحفظ'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      final beforeConfirm = cubit.state.messages.length;
      await tester.tap(find.text('تأكيد الحفظ'));
      await tester.pump();
      await _waitForReply(tester, cubit, beforeConfirm);
      final execution = cubit.state.messages.lastWhere(
        (message) => !message.isUser,
      );
      expect(execution.executionReceipt, isNotNull);
      expect(execution.text, contains('تم إنشاء المنتج والتحقق'));
    }
    final persisted = await _findTestProduct(createEnglish);
    expect(persisted, isNotNull);
    expect(persisted!['name_ar'], createArabic);
    final assistantLookup = await _ask(
      tester,
      cubit,
      'ابحث عن المنتج $createEnglish',
    );
    expect(_tools(assistantLookup), contains('search_catalog'));
    final modelDroveLookup =
        assistantLookup.taskProgress?.planningSources.any(
          (source) =>
              source == 'native_tool_call' || source == 'structured_model',
        ) ??
        false;
    expect(
      jsonEncode(
        assistantLookup.taskProgress?.results
            .map((result) => result.data)
            .toList(),
      ),
      contains(createEnglish),
    );

    final cancelEnglish = 'AI_TEST_CANCEL_ONLY_$suffix';
    final cancelArabic = 'اختبار إلغاء فقط $suffix';
    final cancelPreview = await _ask(
      tester,
      cubit,
      'جهز معاينة فقط لإنشاء منتج اختبار باسم "$cancelEnglish" والاسم العربي "$cancelArabic"، بسعر 1 ريال، في فئة "اختبار مرحلي 1.3 (غير نشط)". لا تنفذ قبل تأكيدي.',
    );
    expect(cancelPreview.actionPreview, isNotNull);
    expect(_tools(cancelPreview), contains('prepare_product_creation'));
    final cancelButton = find.byKey(
      const ValueKey('admin_assistant_cancel_action'),
    );
    expect(cancelButton, findsOneWidget);
    await tester.ensureVisible(cancelButton);
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    final beforeCancel = cubit.state.messages.length;
    await tester.tap(cancelButton);
    await tester.pump();
    await _waitForReply(tester, cubit, beforeCancel);

    expect(await _findTestProduct(cancelEnglish), isNull);

    final conversationId = cubit.state.activeConversationId;
    dynamic saved;
    final persistenceDeadline = DateTime.now().add(const Duration(seconds: 10));
    do {
      saved = await SupabaseService.client.rpc('admin_ai_conversations_list');
      if (jsonEncode(saved).contains(createEnglish)) break;
      await Future<void>.delayed(const Duration(milliseconds: 250));
    } while (DateTime.now().isBefore(persistenceDeadline));
    expect(saved, isA<List>());
    expect(jsonEncode(saved).contains(conversationId), isTrue);
    expect(jsonEncode(saved).contains(createEnglish), isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(const admin_app.AdminApp());
    await _pumpUntil(
      tester,
      () => SupabaseService.isSignedIn,
      const Duration(seconds: 45),
      'Admin session did not recover after app-root restart.',
    );
    await tester.tap(find.byKey(const ValueKey('assistant_launcher_image')));
    await tester.pump(const Duration(milliseconds: 300));
    await _pumpUntil(
      tester,
      () => find
          .byKey(const ValueKey('admin_assistant_message_input'))
          .evaluate()
          .isNotEmpty,
      const Duration(seconds: 20),
      'Assistant workspace did not recover after app-root restart.',
    );
    await _pumpUntil(
      tester,
      () => find.textContaining(createEnglish).evaluate().isNotEmpty,
      const Duration(seconds: 20),
      'Persisted conversation did not reappear after app-root restart.',
    );
    expect(
      modelDroveLookup,
      isTrue,
      reason: 'The assistant search must be planned by the model, not deterministic recovery.',
    );
  });
}

Future<Map<String, dynamic>?> _findTestProduct(String search) async {
  final snapshot = await SupabaseService.client.rpc(
    'admin_catalog_snapshot',
    params: {
      'p_branch_id': null,
      'p_limit': 30,
      'p_offset': 0,
      'p_search': search,
    },
  );
  if (snapshot is! Map || snapshot['products'] is! List) return null;
  for (final value in snapshot['products'] as List) {
    if (value is! Map) continue;
    final row = Map<String, dynamic>.from(value);
    if (row['name_en'] == search ||
        (row['name_en'] is String &&
            (row['name_en'] as String).startsWith(search))) {
      return row;
    }
  }
  return null;
}

Set<String> _tools(AdminAssistantMessage message) => {
  for (final step in message.taskProgress?.executions ?? const []) step.tool,
};

Future<AdminAssistantMessage> _ask(
  WidgetTester tester,
  AdminAssistantCubit cubit,
  String request,
) async {
  await _pumpUntil(
    tester,
    () => !cubit.state.isSending,
    const Duration(seconds: 30),
    'Assistant remained busy before a new request.',
  );
  final input = find.byKey(const ValueKey('admin_assistant_message_input'));
  final before = cubit.state.messages.length;
  await tester.ensureVisible(input);
  await tester.enterText(input, request);
  await tester.pump(const Duration(milliseconds: 100));
  await tester.testTextInput.receiveAction(TextInputAction.send);
  await tester.pump();
  return _waitForReply(tester, cubit, before);
}

Future<AdminAssistantMessage> _waitForReply(
  WidgetTester tester,
  AdminAssistantCubit cubit,
  int before,
) async {
  await _pumpUntil(
    tester,
    () => !cubit.state.isSending && cubit.state.messages.length >= before + 2,
    const Duration(seconds: 120),
    'Assistant did not finish the request within 120 seconds.',
  );
  return cubit.state.messages.lastWhere((message) => !message.isUser);
}

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition,
  Duration timeout,
  String failure,
) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition() && DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 250));
  }
  expect(condition(), isTrue, reason: failure);
}
