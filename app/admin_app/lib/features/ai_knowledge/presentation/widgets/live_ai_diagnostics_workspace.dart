import 'package:admin_app/core/constants/app_dimensions.dart';

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:admin_app/core/auth/admin_session.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/admin_assistant/data/admin_assistant_repository.dart';
import 'package:admin_app/features/auth/data/models/admin_session_model.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Runs a permission-checked, read-only probe through the production agent.
/// It uses the authenticated app session and never accepts provider secrets.
class LiveAiDiagnosticsWorkspace extends StatefulWidget {
  const LiveAiDiagnosticsWorkspace({
    super.key,
    required this.canManage,
    required this.session,
  });

  final bool canManage;
  final AdminSession? session;

  @override
  State<LiveAiDiagnosticsWorkspace> createState() =>
      _LiveAiDiagnosticsWorkspaceState();
}

class _LiveAiDiagnosticsWorkspaceState
    extends State<LiveAiDiagnosticsWorkspace> {
  static const _scenarios = <String, String>{
    'ar': 'ابحث عن المنتج الخيالي Synthetic Saffron Latte، ثم حلّل مبيعاته ومخزونه الوهميين لشهر 2026-11. لا تغيّر أي بيانات.',
    'en': 'Find fictional Synthetic Saffron Latte, then analyze its synthetic November 2026 sales and inventory. Make no changes.',
    'cross_domain': 'قارن المبيعات والمخزون الخياليين لمنتج Synthetic Saffron Latte بين الفروع. لا تغيّر أي بيانات.',
  };

  final _query = TextEditingController(text: _scenarios['ar']);
  final _evaluationToken = TextEditingController();
  final _messages = <Map<String, String>>[];
  String _conversationId = _newUuid();
  String _scenario = 'ar';
  bool _running = false;
  bool _databaseEvaluation = false;
  bool _restoring = false;
  bool _authorized = false;
  bool _supabaseReachable = false;
  bool _authAvailable = false;
  String? _preflightFailure;
  String? _reply;
  String? _error;
  String? _persistence;
  Map<String, dynamic> _task = const {};
  Map<String, dynamic> _telemetry = const {};

  @override
  void dispose() {
    _query.dispose();
    _evaluationToken.clear();
    _evaluationToken.dispose();
    super.dispose();
  }

  Future<void> _runDiagnostic({bool databaseEvaluation = false}) async {
    if (_running) return;
    setState(() {
      _running = true;
      _error = null;
      _preflightFailure = null;
      _persistence = null;
      _reply = null;
      _task = const {};
      _telemetry = const {};
      _authAvailable = false;
      _supabaseReachable = false;
      _authorized = false;
    });

    try {
      final staffSession = await _verifyAccess();
      final query = _query.text.trim();
      if (query.isEmpty) throw const _DiagnosticFailure('empty_query');
      final evaluationToken = _evaluationToken.text.trim();
      if (databaseEvaluation && evaluationToken.isEmpty) {
        throw const _DiagnosticFailure('synthetic_evaluation_session_required');
      }

      final repository = AdminAssistantRepository(
        client: SupabaseService.client,
        session: staffSession,
      );
      final response = await repository
          .reply(
            history: List.unmodifiable(
              _messages
                  .map(
                    (message) => {
                      'role': message['role']!,
                      'content': message['content']!,
                    },
                  )
                  .toList(),
            ),
            query: query,
            diagnosticMode: true,
            syntheticDiagnostic: !databaseEvaluation,
            syntheticEvaluation: databaseEvaluation,
            syntheticEvaluationToken: databaseEvaluation
                ? evaluationToken
                : null,
            syntheticScenario: _scenario,
          )
          .timeout(const Duration(seconds: 45));
      final task = repository.takeTaskProgress() ?? const <String, dynamic>{};
      final diagnostics = task['diagnostics'] is Map
          ? Map<String, dynamic>.from(task['diagnostics'] as Map)
          : const <String, dynamic>{};
      final sources = task['planningSources'] is List
          ? (task['planningSources'] as List).whereType<String>().toList()
          : const <String>[];
      final providerFailures =
          (diagnostics['providerFailures'] as List?)
              ?.whereType<String>()
              .toList(growable: false) ??
          const <String>[];
      if (providerFailures.contains('provider_output_truncated')) {
        throw _DiagnosticFailure(
          'provider_output_truncated',
          reply: response,
          task: task,
          diagnostics: diagnostics,
        );
      }
      if (sources.contains('deterministic_recovery') ||
          (!sources.contains('native_tool_call') &&
              !sources.contains('structured_model'))) {
        final providerFailures = (diagnostics['providerFailures'] as List?)
            ?.whereType<String>()
            .firstOrNull;
        throw _DiagnosticFailure(
          _safeReason(task['recoveryReason']) ??
              _safeReason(providerFailures) ??
              'model_planning_not_verified',
          reply: response,
          task: task,
          diagnostics: diagnostics,
        );
      }

      _messages
        ..add({'role': 'user', 'content': query})
        ..add({'role': 'assistant', 'content': response});
      final saved = await repository.saveConversation(
        id: _conversationId,
        title: 'Live AI diagnostics',
        messages: List.unmodifiable(
          _messages
              .map(
                (message) => {
                  'role': message['role']!,
                  'text': message['content']!,
                },
              )
              .toList(),
        ),
      );
      var persistence = 'save_failed';
      if (saved) {
        final conversations = await repository.loadConversations();
        persistence = conversations.any((row) => row['id'] == _conversationId)
            ? 'saved_and_read_back'
            : 'save_not_visible_in_readback';
      }

      if (!mounted) return;
      setState(() {
        _reply = response;
        _task = task;
        _telemetry = diagnostics;
        _persistence = persistence;
        _error = persistence == 'saved_and_read_back'
            ? null
            : 'Conversation persistence could not be verified ($persistence).';
        _task = task;
      });
    } on _DiagnosticFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _reply = failure.reply;
        _task = failure.task ?? const <String, dynamic>{};
        _telemetry = failure.diagnostics;
        _error = failure.code;
      });
    } on FunctionException catch (failure) {
      if (!mounted) return;
      final code = _classifyFunctionFailure(failure);
      setState(() {
        _error = code;
        if (_telemetry['providerPolicies'] is List) {
          _reply = AppLocale.instance.isArabic
              ? 'لم يُرسل أي طلب استدلال: لا يوجد مسار مجاني مستوفٍ لشروط الخصوصية حاليًا.'
              : 'No inference was sent: no zero-cost route currently satisfies its privacy requirements.';
          _task = const <String, dynamic>{};
        }
      });
    } on AuthException {
      if (!mounted) return;
      setState(() {
        _authAvailable = false;
        _preflightFailure = 'authentication_failed';
        _error = 'authentication_failed';
      });
    } catch (failure) {
      if (!mounted) return;
      setState(() => _error = _classifyFailure(failure));
    } finally {
      if (mounted) _evaluationToken.clear();
      if (mounted) setState(() => _running = false);
    }
  }

  Future<void> _restoreLastConversation() async {
    if (_restoring || widget.session == null || !widget.canManage) return;
    setState(() {
      _restoring = true;
      _error = null;
    });
    try {
      final repository = AdminAssistantRepository(
        client: SupabaseService.client,
        session: widget.session,
      );
      final rows = await repository.loadConversations();
      final row = rows
          .where((item) => item['title'] == 'Live AI diagnostics')
          .firstOrNull;
      final rawMessages = row?['messages'];
      if (row == null || row['id'] is! String || rawMessages is! List) {
        throw const _DiagnosticFailure('no_saved_diagnostic_conversation');
      }
      final restored = rawMessages
          .whereType<Map>()
          .where(
            (message) =>
                (message['role'] == 'user' || message['role'] == 'assistant') &&
                message['text'] is String,
          )
          .map(
            (message) => <String, String>{
              'role': message['role'] as String,
              'content': message['text'] as String,
            },
          )
          .toList(growable: false);
      if (!mounted) return;
      setState(() {
        _conversationId = row['id'] as String;
        _messages
          ..clear()
          ..addAll(restored);
        _reply = restored
            .where((message) => message['role'] == 'assistant')
            .lastOrNull?['content'];
        _persistence = 'restored_from_database';
        _task = const {};
        _telemetry = const {};
      });
    } on _DiagnosticFailure catch (failure) {
      if (mounted) setState(() => _error = failure.code);
    } catch (error) {
      if (mounted) setState(() => _error = _classifyFailure(error));
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
  }

  Future<AdminSession> _verifyAccess() async {
    final expectedSession = widget.session;
    final client = SupabaseService.client;
    if (client.auth.currentSession == null || client.auth.currentUser == null) {
      _preflightFailure = 'authentication_required';
      throw const _DiagnosticFailure('authentication_required');
    }
    _authAvailable = true;
    if (!widget.canManage ||
        expectedSession == null ||
        !expectedSession.hasPermission('settings.write')) {
      _preflightFailure = 'diagnostic_permission_denied';
      throw const _DiagnosticFailure('diagnostic_permission_denied');
    }

    final raw = await client
        .rpc('admin_get_my_staff_record')
        .timeout(const Duration(seconds: 12));
    _supabaseReachable = true;
    final current = AdminSessionModel.fromRpc(raw).toEntity();
    final hasBranchScope =
        current.canManageAllBranches ||
        current.permissionScopes.any(
          (scope) => scope.branchId != null && scope.branchId!.isNotEmpty,
        );
    if (current.status != 'active' ||
        current.staffId != expectedSession.staffId ||
        !current.hasPermission('settings.write') ||
        !hasBranchScope) {
      _preflightFailure = 'staff_permission_or_branch_scope_failed';
      throw const _DiagnosticFailure('staff_permission_or_branch_scope_failed');
    }
    _authorized = true;
    return current;
  }

  String _classifyFunctionFailure(FunctionException error) {
    final details = error.details;
    final code = details is Map
        ? details['errorCode'] ?? details['error']
        : null;
    if (details is Map && details['correlationId'] is String) {
      _telemetry = {'correlationId': details['correlationId']};
    }
    if (details is Map && details['diagnostics'] is Map) {
      _telemetry = Map<String, dynamic>.from(details['diagnostics'] as Map);
    }
    const allowed = {
      'diagnostic_permission_denied',
      'synthetic_evaluation_not_configured',
      'synthetic_evaluation_authentication_required',
      'synthetic_evaluation_authentication_failed',
      'evaluation_token_requires_synthetic_evaluation_mode',
      'assistant_quota_rate_limited',
      'assistant_quota_unavailable',
      'free_inference_only_not_enforced',
      'free_diagnostic_model_unavailable',
      'provider_rate_limited',
      'provider_timeout',
      'provider_network_error',
      'invalid_provider_response',
      'invalid_provider_tool_call',
      'invalid_structured_plan',
      'model_omitted_tool_call',
      'provider_unavailable',
      'free_provider_unavailable',
      'agent_internal_error',
      'agent_iteration_limit',
      'tool_call_limit',
      'invalid_capability_selection',
      'diagnostic_requires_admin_agent',
      'invalid_agent_continuation_context',
      'invalid_request_body',
      'invalid_messages',
      'invalid_message_shape_or_size',
      'request_too_large',
    };
    if (code is String && allowed.contains(code)) return code;
    if (code == 'Invalid request body') return 'invalid_request_body';
    if (code == 'Invalid message shape or size') {
      return 'invalid_message_shape_or_size';
    }
    if (code == 'Request too large') return 'request_too_large';
    if (code == 'Invalid agent continuation context') {
      return 'invalid_agent_continuation_context';
    }
    if (code is String &&
        code.startsWith('messages must be a non-empty array of at most ')) {
      return 'invalid_messages';
    }
    return switch (error.status) {
      401 => 'authentication_failed',
      403 => 'authorization_failed',
      429 => 'provider_or_quota_rate_limited',
      502 => 'agent_or_provider_failure',
      503 => 'provider_or_backend_unavailable',
      _ => 'function_request_failed_${error.status}',
    };
  }

  String _classifyFailure(Object error) {
    if (error is TimeoutException) return 'diagnostic_timeout';
    if (error is SocketException) return 'network_unavailable';
    if (error is PostgrestException && error.code == '42501') {
      return 'authorization_failed';
    }
    if (error is AdminAssistantSessionException) return 'authentication_failed';
    if (error is AdminAssistantProviderException) {
      return 'agent_response_invalid';
    }
    return 'diagnostic_failed';
  }

  String? _safeReason(Object? value) {
    const values = {
      'provider_rate_limited',
      'provider_timeout',
      'provider_network_error',
      'invalid_provider_response',
      'invalid_provider_tool_call',
      'invalid_structured_plan',
      'structured_plan_empty',
      'model_omitted_tool_call',
      'deterministic_recovery_unclassified',
      'provider_unavailable',
      'agent_internal_error',
    };
    return value is String && values.contains(value) ? value : null;
  }

  @override
  Widget build(BuildContext context) {
    final arabic = AppLocale.instance.isArabic;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _card(
          title: arabic ? 'تشخيص حي للمساعد الذكي' : 'Live AI diagnostics',
          subtitle: arabic
              ? 'فحص قراءة فقط عبر جلسة المالك الحالية ومسار المساعد الفعلي.'
              : 'Read-only verification using the current admin session and production assistant pipeline.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _statusChip(arabic ? 'الجلسة' : 'Session', _authAvailable),
                  _statusChip(
                    arabic ? 'صلاحية الفرع' : 'Branch access',
                    _authorized,
                  ),
                  _statusChip(
                    arabic ? 'اتصال Supabase' : 'Supabase',
                    _supabaseReachable,
                  ),
                  _statusChip(
                    arabic ? 'بيانات اصطناعية فقط' : 'Synthetic data only',
                    true,
                  ),
                  if (_telemetry['freeOnlyEnforced'] == true)
                    _statusChip(
                      arabic ? 'مجاني فقط مفروض' : 'Free-only enforced',
                      true,
                    ),
                ],
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                key: const ValueKey('live_ai_diagnostic_scenario'),
                initialValue: _scenario,
                decoration: InputDecoration(
                  labelText: arabic ? 'سيناريو القراءة' : 'Read-only scenario',
                  border: const OutlineInputBorder(),
                ),
                items: [
                  DropdownMenuItem(
                    value: 'ar',
                    child: Text(
                      arabic ? 'بحث عربي في المنتجات' : 'Arabic catalog search',
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'en',
                    child: Text(
                      arabic
                          ? 'بحث إنجليزي في المنتجات'
                          : 'English catalog search',
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'cross_domain',
                    child: Text(
                      arabic ? 'مبيعات ومخزون' : 'Sales and inventory',
                    ),
                  ),
                ],
                onChanged: _running
                    ? null
                    : (value) {
                        if (value == null) return;
                        setState(() {
                          _scenario = value;
                          _query.text = _scenarios[value]!;
                        });
                      },
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('live_ai_diagnostic_query'),
                controller: _query,
                enabled: !_running,
                readOnly: true,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: arabic
                      ? 'طلب طبيعي للقراءة فقط'
                      : 'Natural-language read-only request',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Material(
                type: MaterialType.transparency,
                child: SwitchListTile.adaptive(
                  key: const ValueKey('live_ai_database_evaluation_mode'),
                  contentPadding: EdgeInsets.zero,
                  value: _databaseEvaluation,
                  onChanged: _running || !widget.canManage
                      ? null
                      : (value) => setState(() {
                          _databaseEvaluation = value;
                          _evaluationToken.clear();
                        }),
                  title: Text(
                    arabic
                        ? 'استخدم جلسة تقييم قاعدة البيانات الاصطناعية'
                        : 'Use isolated database evaluation session',
                  ),
                  subtitle: Text(
                    arabic ? 'ينفذ RPC مقيدًا للقراءة فقط. لا تُحفظ الجلسة.' : 'Runs read-only scoped RPCs. The session token is never saved.',
                  ),
                ),
              ),
              if (_databaseEvaluation) ...[
                const SizedBox(height: 8),
                TextField(
                  key: const ValueKey('live_ai_evaluation_session_token'),
                  controller: _evaluationToken,
                  enabled: !_running,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: arabic
                        ? 'رمز جلسة المستخدم الاصطناعي المؤقت'
                        : 'Temporary synthetic user session token',
                    helperText: arabic
                        ? 'يُستخدم لهذه المحاولة فقط ثم يُمسح.'
                        : 'Used for this request only, then cleared.',
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilledButton.icon(
                  key: const ValueKey('run_live_ai_diagnostic'),
                  onPressed:
                      _running ||
                          !widget.canManage ||
                          widget.session?.hasPermission('settings.write') !=
                              true
                      ? null
                      : () => _runDiagnostic(
                          databaseEvaluation: _databaseEvaluation,
                        ),
                  icon: _running
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(AppIcons.play, size: 17),
                  label: Text(
                    _running
                        ? (arabic ? 'جارٍ الفحص…' : 'Running…')
                        : _databaseEvaluation
                        ? (arabic
                              ? 'تشغيل تقييم قاعدة البيانات'
                              : 'Run database evaluation')
                        : (arabic
                              ? 'تشغيل فحص مجاني للقراءة فقط'
                              : 'Run free read-only diagnostic'),
                  ),
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  key: const ValueKey('restore_live_ai_diagnostic'),
                  onPressed: _restoring || _running || !widget.canManage
                      ? null
                      : _restoreLastConversation,
                  icon: _restoring
                      ? const SizedBox.square(
                          dimension: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(AppIcons.refresh, size: 16),
                  label: Text(
                    arabic
                        ? 'استعادة آخر محادثة تشخيص محفوظة'
                        : 'Restore last saved diagnostic conversation',
                  ),
                ),
              ),
              if (_preflightFailure != null) ...[
                const SizedBox(height: 12),
                _failureBanner(_preflightFailure!),
              ],
            ],
          ),
        ),
        if (_running) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(),
          const SizedBox(height: 8),
          Text(
            arabic
                ? 'يتم التحقق من الجلسة ثم تنفيذ طلب النموذج عبر الأدوات المصرح بها.'
                : 'Verifying the current session, then executing the request through authorized tools.',
            style: TextStyle(color: _muted(theme)),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 12),
          _failureBanner(_error!),
        ],
        if (_reply != null) ...[
          const SizedBox(height: 12),
          _resultCard(arabic, theme),
        ],
      ],
    );
  }

  Widget _resultCard(bool arabic, ThemeData theme) {
    final model =
        _telemetry['resolvedModelId'] ??
        _telemetry['requestedModelId'] ??
        'unknown';
    final source = (_task['planningSources'] as List?)?.join(', ') ?? 'none';
    final executions =
        (_task['executions'] as List?)
            ?.whereType<Map>()
            .map((row) => row['tool'])
            .whereType<String>()
            .join(', ') ??
        '';
    final metrics = <String>[
      if (_telemetry['configuredRoutes'] is List)
        'Configured routes: ${(_telemetry['configuredRoutes'] as List).whereType<Map>().map((row) => '${row['provider']}/${row['model']}').join(', ')}',
      if (_telemetry['effectiveRuntimeRoute'] is Map)
        'Effective route: ${(_telemetry['effectiveRuntimeRoute'] as Map)['provider']}/${(_telemetry['effectiveRuntimeRoute'] as Map)['model']}',
      if (_telemetry['privacyProtectionStatus'] is String)
        'Privacy protection: ${_telemetry['privacyProtectionStatus']}',
      if (_telemetry['dataMode'] is String)
        'Provider data scope: ${_telemetry['dataMode']}',
      if (_telemetry['providerPolicies'] is List)
        'Provider policy status: ${(_telemetry['providerPolicies'] as List).whereType<Map>().map((row) => '${row['provider']}: ${row['status']}${row['acknowledgmentRecorded'] == false || row['businessDataAcknowledgmentRecorded'] == false || (row['acknowledgmentsRecorded'] is List && (row['acknowledgmentsRecorded'] as List).contains(false)) ? ' (acknowledgment required)' : ''}').join(', ')}',
      '${_telemetry['provider'] ?? 'provider unknown'} · $model',
      if (_telemetry['providerRoutesTried'] is List &&
          (_telemetry['providerRoutesTried'] as List).isNotEmpty)
        'Routes tried: ${(_telemetry['providerRoutesTried'] as List).whereType<String>().join(', ')}',
      if (_telemetry['providerAvailability'] is List)
        'Route status: ${(_telemetry['providerAvailability'] as List).whereType<Map>().map((row) => '${row['provider']}/${row['model']}: ${row['available'] == true ? 'available' : 'cooldown ${row['cooldownSeconds'] ?? '?'}s'}').join(', ')}',
      '${_telemetry['inferenceCount'] ?? 0} requests · ${_telemetry['latencyMs'] ?? 0} ms',
      if (_telemetry['totalTokens'] is num)
        '${_telemetry['totalTokens']} tokens',
      if (_telemetry['reportedCostUsd'] is num)
        'Reported cost: \$${_telemetry['reportedCostUsd']}',
      if (_telemetry['reportedCostUsd'] == null)
        (arabic
            ? 'التكلفة غير مبلّغ عنها من المزود'
            : 'Provider did not report cost'),
      'HTTP: ${(_telemetry['statuses'] as List?)?.join(', ') ?? 'not available'}',
      'Native tool calls: ${_telemetry['nativeToolCallCount'] ?? 0}',
      'Structured plan valid: ${_telemetry['structuredPlanValid'] ?? 'not attempted'}',
      'Response valid: ${_telemetry['responseValid'] ?? 'not available'}',
      if (_telemetry['providerResponseShapes'] is List &&
          (_telemetry['providerResponseShapes'] as List).isNotEmpty)
        'Provider response shape: ${(_telemetry['providerResponseShapes'] as List).whereType<String>().take(3).join(' | ')}',
      if (_telemetry['correlationId'] is String)
        'Correlation: ${_telemetry['correlationId']}',
      'Planning: $source',
      if (executions.isNotEmpty) 'Tools: $executions',
      if (_persistence != null) 'Conversation: $_persistence',
    ];
    final providerFailures = (_telemetry['providerFailures'] as List?)
        ?.whereType<String>()
        .join(', ');
    return _card(
      title: arabic ? 'نتيجة الفحص' : 'Diagnostic result',
      subtitle: arabic
          ? 'الاستجابة وقياسات التنفيذ الفعلية من هذا الطلب.'
          : 'Actual response and execution measurements from this request.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_reply!, style: TextStyle(color: _body(theme), height: 1.5)),
          const SizedBox(height: 12),
          for (final metric in metrics)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: SelectableText(
                metric,
                style: TextStyle(
                  color: _muted(theme),
                  fontSize: AppFontSizes.size12,
                ),
              ),
            ),
          if (_telemetry['recoveryReason'] is String ||
              (providerFailures?.isNotEmpty ?? false)) ...[
            const SizedBox(height: 8),
            _failureBanner(
              _telemetry['recoveryReason'] as String? ?? providerFailures!,
            ),
          ],
        ],
      ),
    );
  }

  Widget _card({
    required String title,
    required String subtitle,
    required Widget child,
  }) => AdminSectionCard(title: title, subtitle: subtitle, child: child);

  Widget _statusChip(String label, bool ok) => Chip(
    avatar: Icon(
      ok ? AppIcons.checkmarkCircle01 : AppIcons.alert02,
      size: 16,
      color: ok ? AppColor.adminAccent : AppColor.adminWarning,
    ),
    label: Text('$label · ${ok ? 'OK' : '—'}'),
  );

  Widget _failureBanner(String code) => Container(
    key: const ValueKey('live_ai_diagnostic_failure'),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColor.adminWarningSurface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      border: Border.all(color: AppColor.adminWarning.withValues(alpha: .5)),
    ),
    child: SelectableText(code, style: TextStyle(color: AppColor.adminWarning)),
  );

  Color _body(ThemeData theme) => theme.colorScheme.onSurface;
  Color _muted(ThemeData theme) => theme.colorScheme.onSurfaceVariant;
}

class _DiagnosticFailure implements Exception {
  const _DiagnosticFailure(
    this.code, {
    this.reply,
    this.task,
    this.diagnostics = const {},
  });

  final String code;
  final String? reply;
  final Map<String, dynamic>? task;
  final Map<String, dynamic> diagnostics;
}

String _newUuid() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes
      .map((value) => value.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}
