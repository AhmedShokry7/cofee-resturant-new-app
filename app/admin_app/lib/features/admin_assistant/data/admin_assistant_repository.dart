import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/auth/admin_session.dart';
import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/features/admin_assistant/data/admin_assistant_business_data.dart';
import 'package:admin_app/features/admin_assistant/data/admin_assistant_catalog_action_router.dart';
import 'package:admin_app/features/admin_assistant/data/admin_assistant_live_data_repository.dart';
import 'package:admin_app/features/admin_assistant/data/admin_assistant_order_action.dart';
import 'package:admin_app/features/admin_assistant/data/admin_assistant_offline_responder.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AdminAssistantProviderException implements Exception {
  const AdminAssistantProviderException();
}

class AdminAssistantSessionException implements Exception {
  const AdminAssistantSessionException();
}

/// Sends cafe knowledge and writing requests to the server-side assistant;
/// operational facts are answered directly from permission-scoped snapshots.
class AdminAssistantRepository {
  AdminAssistantRepository({this.client, this.session});

  final SupabaseClient? client;
  final AdminSession? session;
  SupabaseClient get _db => client ?? SupabaseService.client;
  late final AdminAssistantOrderAction _orderAction = AdminAssistantOrderAction(
    client: _db,
    session: session,
  );
  late final AdminAssistantCatalogActionRouter _catalogActionRouter =
      AdminAssistantCatalogActionRouter(client: _db, session: session);
  Map<String, dynamic>? _agentPendingConfirmation;
  Map<String, dynamic>? _lastActionPreview;

  Map<String, dynamic>? takeActionPreview() {
    final preview = _lastActionPreview;
    _lastActionPreview = null;
    return preview;
  }

  Future<AdminAssistantBusinessData?> _businessData(String query) =>
      AdminAssistantLiveDataRepository(
        client: _db,
        session: session,
      ).loadFor(query);

  Future<String> offlineReply(
    String query, {
    List<Map<String, String>> history = const [],
  }) async {
    final contextualQuery = AdminAssistantOfflineResponder.contextualizeQuery(
      query,
      history,
    );
    final businessData = await _businessData(contextualQuery);
    return AdminAssistantOfflineResponder(_db).reply(
      query,
      history: history,
      assistantName: session?.fullName,
      businessData: businessData,
    );
  }

  Future<String> reply({
    required List<Map<String, String>> history,
    required String query,
  }) async {
    _lastActionPreview = null;
    if (_db.auth.currentSession == null) {
      throw const AdminAssistantSessionException();
    }
    final pendingConfirmation = _agentPendingConfirmation;
    if (pendingConfirmation != null) {
      return _resolveAgentConfirmation(query, pendingConfirmation);
    }
    if (_orderAction.hasPendingAction) {
      return (await _orderAction.handle(query))!;
    }
    final orderActionReply = await _orderAction.handle(query);
    if (orderActionReply != null) return orderActionReply;
    final contextualQuery = AdminAssistantOfflineResponder.contextualizeQuery(
      query,
      history,
    );
    AdminAssistantBusinessData? businessData;
    Future<String> groundedFallback() async {
      final catalogActionReply = await _catalogActionRouter.handle(query);
      if (catalogActionReply != null) return catalogActionReply;
      businessData ??= await _businessData(contextualQuery);
      return AdminAssistantOfflineResponder(_db).reply(
        query,
        history: history,
        assistantName: session?.fullName,
        businessData: businessData,
      );
    }

    final ar = AppLocale.instance.isArabic;
    final systemPrompt = ar
        ? 'أنت مساعد إدارة كافيه ودود وعملي. افهم السياق والضمائر والرسائل القصيرة واللهجة والأخطاء الإملائية، وأجب بعربية طبيعية في جمل كاملة مترابطة من غير تكرار أو قطع. اقرأ النبرة لتختار ردًا هادئًا أو مختصرًا أو متعاطفًا من غير تشخيص مشاعر الشخص. اسم الموظف هو «${session?.fullName ?? ''}»؛ استخدم الاسم الأول باعتدال عند الحاجة. بيانات التشغيل والمنتجات والطلبات والعملاء لا تجب عنها من الذاكرة: التطبيق يقرأها بأدوات مقيدة بصلاحيات الموظف، وإذا لم تظهر نتيجة فقل ذلك بوضوح ولا تخمن. لا تعرض مفاتيح داخلية أو JSON. اسأل سؤالًا واحدًا واضحًا عند نقص معلومة لازمة. إنشاء الطلبات يجري عبر تدفق الكاشير بمعاينة ثم تأكيد صريح؛ لا تدّعِ تنفيذ شيء قبل نجاح الخادم.'
        : 'You are a friendly, practical cafe admin assistant. Understand context, references, short follow-ups, dialect, and typos. Answer in complete connected sentences without repetition or trailing off. Match the user’s tone with calm, concise empathy without diagnosing feelings. The staff member is “${session?.fullName ?? ''}”; use their first name sparingly. Never answer operational, product, order, or customer facts from memory: the app retrieves them through permission-scoped tools; if no result is returned, say so and do not guess. Never expose internal keys or JSON. Ask one clear question when required information is missing. Order creation uses the POS preview and explicit confirmation; never claim an action succeeded before the server confirms it.';
    final moodHint = AdminAssistantOfflineResponder.moodInstruction(
      query,
      arabic: ar,
    );

    final messages = <Map<String, String>>[
      {'role': 'system', 'content': '$systemPrompt\n$moodHint'},
      ...boundedModelHistory(history),
      {'role': 'user', 'content': query},
    ];

    try {
      final response = await _db.functions
          .invoke(
            'admin-ai-agent',
            body: <String, dynamic>{
              'messages': messages,
              'assistantMode': 'admin_agent',
              // Admin chat is ephemeral. Do not add it to shared learned answers,
              // customer memory, web search, or the unanswered customer queue.
              'learn': false,
              'personal': true,
            },
          )
          .timeout(const Duration(seconds: 115));

      final data = response.data;
      if (response.status < 200 || response.status >= 300 || data is! Map) {
        throw const AdminAssistantProviderException();
      }
      final text = data['text'];
      if (text is! String || text.trim().isEmpty) {
        throw const AdminAssistantProviderException();
      }
      final task = data['task'];
      if (task is Map && task['state'] == 'pending_confirmation') {
        final confirmation = task['confirmation'];
        if (confirmation is! Map ||
            confirmation['preview_id'] is! String ||
            confirmation['proposal'] is! Map) {
          throw const AdminAssistantProviderException();
        }
        _agentPendingConfirmation = Map<String, dynamic>.from(confirmation);
        _lastActionPreview = _actionPreviewData(_agentPendingConfirmation!);
        return _formatAgentPreview(_agentPendingConfirmation!);
      }
      return text.trim();
    } on FunctionException catch (error) {
      if (error.status == 502 || error.status == 503) {
        return groundedFallback();
      }
      return groundedFallback();
    } catch (_) {
      return groundedFallback();
    }
  }

  Future<String> _resolveAgentConfirmation(
    String query,
    Map<String, dynamic> pending,
  ) async {
    final normalized = AdminAssistantCatalogActionParser.normalize(query);
    if (AdminAssistantCatalogActionParser.isCancel(normalized)) {
      try {
        await _db.rpc(
          'admin_assistant_cancel_action',
          params: {'p_preview_id': pending['preview_id']},
        );
        return AppLocale.instance.isArabic
            ? 'ألغيت المعاينة. لم يتم تغيير أي بيانات.'
            : 'Preview cancelled. No data was changed.';
      } finally {
        _agentPendingConfirmation = null;
      }
    }
    if (!AdminAssistantCatalogActionParser.isConfirm(normalized)) {
      return AppLocale.instance.isArabic
          ? 'المعاينة بانتظار موافقتك. اكتب «أكد تنفيذ التغيير» أو «إلغاء».'
          : 'The preview is waiting for your approval. Type “confirm change” or “cancel”.';
    }

    try {
      final response = await _db.rpc(
        'admin_assistant_execute_catalog_action',
        params: {'p_preview_id': pending['preview_id']},
      );
      final result = response is Map
          ? Map<String, dynamic>.from(response)
          : const <String, dynamic>{};
      if (result['ok'] != true || result['id'] is! String) {
        return AppLocale.instance.isArabic
            ? 'رفض النظام تنفيذ العملية؛ لم أؤكد نجاحها.'
            : 'The system rejected the operation; I cannot report it as successful.';
      }
      final proposal = Map<String, dynamic>.from(pending['proposal'] as Map);
      final snapshot = await _db.rpc(
        'admin_catalog_snapshot',
        params: {
          'p_branch_id': null,
          'p_limit': 30,
          'p_offset': 0,
          'p_search': proposal['name_ar'],
        },
      );
      final snapshotMap = snapshot is Map
          ? Map<String, dynamic>.from(snapshot)
          : const <String, dynamic>{};
      final products = snapshotMap['products'];
      final persisted = products is List
          ? products
                .whereType<Map>()
                .map(Map<String, dynamic>.from)
                .where((product) => product['id'] == result['id'])
                .firstOrNull
          : null;
      final price = persisted?['base_price'];
      final verified =
          persisted != null &&
          price is num &&
          price.toDouble() == (proposal['base_price'] as num).toDouble() &&
          persisted['name_ar'] == proposal['name_ar'] &&
          persisted['is_active'] == true &&
          persisted['category_id'] == proposal['category_id'];
      if (!verified) {
        return AppLocale.instance.isArabic
            ? 'تم تنفيذ الطلب لكن تعذّر التحقق من جميع الحقول بعد الحفظ. معرّف المنتج: ${result['id']}'
            : 'The operation ran, but I could not verify every saved field. Product ID: ${result['id']}';
      }
      return AppLocale.instance.isArabic
          ? 'تم إنشاء المنتج والتحقق من الاسم والسعر والتصنيف والتوفر. معرّف المنتج: ${result['id']}'
          : 'Product created and verified for name, price, category, and availability. Product ID: ${result['id']}';
    } on PostgrestException catch (error) {
      return error.code == '40001'
          ? (AppLocale.instance.isArabic
                ? 'انتهت صلاحية المعاينة أو تغيّرت البيانات؛ اطلب معاينة جديدة.'
                : 'The preview expired or data changed; request a fresh preview.')
          : (AppLocale.instance.isArabic
                ? 'لم ينفذ الخادم العملية؛ راجع الصلاحيات.'
                : 'The server did not execute the operation; check permissions.');
    } catch (_) {
      return AppLocale.instance.isArabic
          ? 'تعذّر التحقق من العملية. راجع سجل المنتج قبل إعادة المحاولة.'
          : 'Verification failed. Check the product record before retrying.';
    } finally {
      _agentPendingConfirmation = null;
    }
  }

  String _formatAgentPreview(Map<String, dynamic> confirmation) {
    final ar = AppLocale.instance.isArabic;
    return ar
        ? 'راجع معاينة المنتج أدناه. لم يتم حفظ أي تغيير بعد.'
        : 'Review the product preview below. Nothing has been saved yet.';
  }

  Map<String, dynamic> _actionPreviewData(Map<String, dynamic> confirmation) {
    final proposal = Map<String, dynamic>.from(confirmation['proposal'] as Map);
    final expiresAt = DateTime.tryParse('${confirmation['expires_at'] ?? ''}');
    return {
      'name': proposal['name_ar'] ?? '',
      'price': proposal['base_price'] ?? '',
      'category':
          confirmation['resolved_category_name'] ??
          proposal['category_id'] ??
          (AppLocale.instance.isArabic ? 'غير محدد' : 'not selected'),
      'availability': AppLocale.instance.isArabic
          ? 'مفعّل على مستوى الكتالوج'
          : 'Enabled in the catalog',
      'expires_at': expiresAt?.toLocal().toString() ?? '',
    };
  }

  static List<Map<String, String>> boundedModelHistory(
    List<Map<String, String>> history,
  ) {
    var remaining = 6500;
    final recentFirst = <Map<String, String>>[];
    final safeHistory = <Map<String, String>>[];
    var privateTurn = false;
    for (final message in history) {
      final content = message['content'] ?? '';
      if (content.isEmpty) continue;
      final role = message['role'] ?? 'user';
      if (role == 'user') {
        privateTurn = AdminAssistantOfflineResponder.isCustomerDataQuery(
          content,
        );
      }
      if (privateTurn) continue;
      safeHistory.add({'role': role, 'content': content});
    }
    for (final message in safeHistory.reversed) {
      if (remaining <= 0) break;
      final content = message['content']!;
      final clipped = content.length <= remaining
          ? content
          : content.substring(content.length - remaining);
      recentFirst.add({'role': message['role']!, 'content': clipped});
      remaining -= clipped.length;
    }
    return recentFirst.reversed.toList(growable: false);
  }
}
