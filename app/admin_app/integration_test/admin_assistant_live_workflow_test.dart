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

  testWidgets('authorized owner completes the live assistant workflow', (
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
    expect(
      SupabaseService.isSignedIn,
      isTrue,
      reason: 'The integration runner did not restore the already-authorized admin session.',
    );

    final launcher = find.byKey(const ValueKey('assistant_launcher_image'));
    await _pumpUntil(
      tester,
      () => launcher.evaluate().isNotEmpty,
      const Duration(seconds: 45),
      'The admin dashboard or assistant launcher did not render.',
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

    final productSearch = await _ask(tester, cubit, 'ابحث عن امريكانو');
    expect(_tools(productSearch), contains('search_catalog'));
    expect(productSearch.text.toLowerCase(), contains('americano'));

    final crossDomain = await _ask(
      tester,
      cubit,
      'حلل أداء مبيعات امريكانو ومخزون المنتج في فرعي المصرح بها',
    );
    expect(_tools(crossDomain), contains('get_product_performance'));
    expect(_tools(crossDomain), contains('get_product_stock'));
    expect(
      crossDomain.taskProgress?.executions.every((s) => s.succeeded),
      true,
    );

    final suffix = DateTime.now().microsecondsSinceEpoch.toString();
    final createArabic = 'اختبار الوكيل $suffix غير مخصص للبيع';
    final createEnglish = 'AI_TEST_ONLY_$suffix';
    final preview = await _ask(
      tester,
      cubit,
      'جهز معاينة فقط لإنشاء منتج اختبار باسم "$createEnglish" والاسم العربي "$createArabic"، بسعر 1 ريال، ضمن فئة "اختبار مرحلي 1.3 (غير نشط)". لا تنفذ قبل تأكيدي.',
    );
    expect(preview.actionPreview, isNotNull);
    expect(_tools(preview), contains('prepare_product_creation'));
    expect(preview.text, contains(createEnglish));
    expect(find.text('تأكيد الحفظ'), findsOneWidget);

    await tester.ensureVisible(find.text('تأكيد الحفظ'));
    final beforeConfirm = cubit.state.messages.length;
    await tester.tap(find.text('تأكيد الحفظ'));
    await tester.pump();
    await _waitForReply(tester, cubit, beforeConfirm);
    final execution = cubit.state.messages.lastWhere(
      (message) => !message.isUser,
    );
    expect(execution.executionReceipt, isNotNull);
    expect(execution.text, contains('تم التنفيذ والتحقق'));

    final persisted = await _ask(
      tester,
      cubit,
      'ابحث عن المنتج $createEnglish',
    );
    expect(_tools(persisted), contains('search_catalog'));
    expect(persisted.text, contains(createEnglish));

    final cancelArabic = 'اختبار إلغاء الوكيل $suffix';
    final cancelEnglish = 'AI_TEST_CANCEL_ONLY_$suffix';
    final cancelPreview = await _ask(
      tester,
      cubit,
      'جهز معاينة فقط لإنشاء منتج اختبار باسم "$cancelEnglish" والاسم العربي "$cancelArabic"، بسعر 1 ريال، ضمن فئة "اختبار مرحلي 1.3 (غير نشط)". لا تنفذ قبل تأكيدي.',
    );
    expect(cancelPreview.actionPreview, isNotNull);
    expect(find.text('إلغاء'), findsOneWidget);
    await tester.ensureVisible(find.text('إلغاء'));
    final beforeCancel = cubit.state.messages.length;
    await tester.tap(find.text('إلغاء'));
    await tester.pump();
    await _waitForReply(tester, cubit, beforeCancel);

    final cancelledLookup = await _ask(
      tester,
      cubit,
      'تحقق من عدم وجود المنتج $cancelEnglish في الكتالوج',
    );
    expect(_tools(cancelledLookup), contains('search_catalog'));
    expect(
      jsonEncode(
        cancelledLookup.taskProgress?.results
            .map((result) => result.data)
            .toList(),
      ),
      isNot(contains(cancelEnglish)),
    );

    final conversationId = cubit.state.activeConversationId;
    final saved = await SupabaseService.client.rpc(
      'admin_ai_conversations_list',
    );
    expect(saved, isA<List>());
    expect(
      jsonEncode(saved).contains(conversationId),
      isTrue,
      reason: 'Conversation was not saved on the server.',
    );
    expect(jsonEncode(saved).contains(createEnglish), isTrue);

    // Rebuild the app root and its Cubit tree to prove recovery from server
    // persistence rather than the previous in-memory conversation state.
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
    await tester.pump();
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
  });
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
  // Submitting through the field avoids a transient hit-test race with the
  // send button while the Cubit rebuilds the composer.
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
