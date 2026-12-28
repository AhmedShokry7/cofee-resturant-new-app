import 'package:material_ui/material_ui.dart';

import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';

/// Read-only readiness surface for Authentication & Identity. Supabase
/// provider configuration remains a project-level concern; the page reports
/// the locally selected server policy without claiming external health.
class CustomerIdentityPage extends StatefulWidget {
  const CustomerIdentityPage({
    super.key,
    required this.canManage,
    this.client,
    this.refreshSmsProviderStatus,
  });

  final bool canManage;
  final SupabaseClient? client;
  final Future<void> Function()? refreshSmsProviderStatus;

  @override
  State<CustomerIdentityPage> createState() => _CustomerIdentityPageState();
}

class _CustomerIdentityPageState extends State<CustomerIdentityPage> {
  late Future<Map<String, dynamic>> _policyFuture;
  late Future<Map<String, dynamic>> _smsStatusFuture;
  String? _selectedMode;
  final _reason = TextEditingController();
  final _smsReason = TextEditingController();
  final _smsDailyLimit = TextEditingController();
  bool _saving = false;
  bool _phoneVerificationRequired = false;
  String? _loadedPolicyVersion;
  bool _refreshingProviderStatus = false;
  String? _saveMessage;
  String? _smsMessage;

  @override
  void initState() {
    super.initState();
    _policyFuture = _readPolicy();
    _smsStatusFuture = _readSmsStatus();
  }

  @override
  void dispose() {
    _reason.dispose();
    _smsReason.dispose();
    _smsDailyLimit.dispose();
    super.dispose();
  }

  String _tr(String ar, String en) => AppLocale.instance.isArabic ? ar : en;

  @override
  Widget build(BuildContext context) => AdminPageFrame(
    child: SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminPageHeader(
            title: _tr('المصادقة والهوية', 'Authentication & Identity'),
            subtitle: _tr(
              'حالة سياسة التطبيق. إعداد مزودي Supabase يتم على مستوى المشروع.',
              'Application policy status. Supabase provider setup is project-level.',
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          FutureBuilder<Map<String, dynamic>>(
            future: _policyFuture,
            builder: (context, snapshot) {
              final policy = snapshot.data;
              final mode = _selectedMode ?? policy?['mode']?.toString();
              final version = policy?['version']?.toString();
              final phonePolicy = policy?['customer_phone_verification'] is Map
                  ? Map<String, dynamic>.from(
                      policy!['customer_phone_verification'] as Map,
                    )
                  : const <String, dynamic>{};
              if (version != null && _loadedPolicyVersion != version) {
                _loadedPolicyVersion = version;
                _phoneVerificationRequired =
                    phonePolicy['required_for_customer_workflows'] == true;
              }
              final phoneRequirement =
                  phonePolicy['required_for_customer_workflows'];
              final codPhone =
                  policy?['services'] is Map &&
                  (policy!['services'] as Map)['cash_on_delivery'] is Map &&
                  ((policy['services'] as Map)['cash_on_delivery']
                          as Map)['requires_verified_phone'] ==
                      true;
              final status = snapshot.hasError || policy?['unavailable'] == true
                  ? _tr(
                      'تعذر قراءة السياسة المنشورة',
                      'Published policy unavailable',
                    )
                  : policy == null
                  ? _tr('جارٍ تحميل السياسة…', 'Loading policy…')
                  : '${mode == 'email_first' ? _tr('البريد أولاً', 'Email first') : mode} · '
                        '${_tr('الإصدار', 'version')} $version · '
                        '${phoneRequirement is bool ? (phoneRequirement ? _tr('يتطلب الهاتف الموثق لسير عمل العميل', 'Verified phone required for customer workflows') : _tr('لا يتطلب هاتفاً موثقاً', 'Verified phone not required')) : _tr('سياسة الهاتف غير متاحة', 'Phone policy unavailable')} · '
                        '${codPhone == (phoneRequirement == true) ? _tr('سياسة COD متوافقة', 'COD policy aligned') : _tr('سياسة COD غير متوافقة', 'COD policy mismatch')}';
              return _statusCard(
                context,
                _tr('سياسة التحقق', 'Verification policy'),
                status,
              );
            },
          ),
          if (widget.canManage) ...[
            const SizedBox(height: AppSpacing.md),
            FutureBuilder<Map<String, dynamic>>(
              future: _policyFuture,
              builder: (context, snapshot) {
                final policy = snapshot.data;
                if (policy == null || policy['unavailable'] == true) {
                  return _statusCard(
                    context,
                    _tr('تغيير السياسة', 'Policy changes'),
                    _tr(
                      'تتطلب قراءة السياسة من الخادم.',
                      'The server policy must be available before it can be changed.',
                    ),
                  );
                }
                final mode =
                    _selectedMode ??
                    policy['mode']?.toString() ??
                    'email_first';
                return AdminSectionCard(
                  title: _tr('وضع التحقق', 'Verification mode'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                        RadioGroup<String>(
                          groupValue: mode,
                          onChanged: (value) {
                            if (!_saving) setState(() => _selectedMode = value);
                          },
                          child: Column(
                            children: [
                              RadioListTile<String>(
                                contentPadding: EdgeInsets.zero,
                                title: Text(_tr('البريد أولاً', 'Email first')),
                                value: 'email_first',
                              ),
                              RadioListTile<String>(
                                contentPadding: EdgeInsets.zero,
                                title: Text(_tr('SMS مفعّل', 'SMS enabled')),
                                subtitle: Text(
                                  _tr(
                                    'يتطلب تشغيل مزود SMS فعلياً قبل الاستخدام.',
                                    'Requires an operational SMS provider before use.',
                                  ),
                                ),
                                value: 'sms_enabled',
                              ),
                            ],
                          ),
                        ),
                        SwitchListTile(
                          key: const ValueKey(
                            'customer-phone-verification-toggle',
                          ),
                          contentPadding: EdgeInsets.zero,
                          value: _phoneVerificationRequired,
                          onChanged: _saving
                              ? null
                              : (value) => setState(
                                  () => _phoneVerificationRequired = value,
                                ),
                          title: Text(
                            _tr(
                              'طلب هاتف موثق لسير عمل العملاء',
                              'Require verified phone for customer workflows',
                            ),
                          ),
                          subtitle: Text(
                            _tr(
                              'يتحكم هذا الإعداد في التحقق للهويات المسجلة. يظل رقم تواصل صالح مطلوباً، ولا يفعّل تسجيل الدخول عبر SMS.',
                              'Applies to authenticated customers across checkout and reservations. A valid contact number remains required; this does not activate phone sign-in.',
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          _tr(
                            'تسجيل الدخول برقم الهاتف غير متاح حتى تفعيل مزود SMS.',
                            'Phone sign-in remains unavailable until the SMS provider is activated.',
                          ),
                          style: TextStyle(
                            color: adminMutedColor(Theme.of(context)),
                            fontSize: AppFontSizes.size10_5,
                            height: AppTextHeights.line1_5,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        TextField(
                          controller: _reason,
                          maxLength: 500,
                          decoration: InputDecoration(
                            labelText: _tr(
                              'سبب التغيير (مطلوب للتدقيق)',
                              'Change reason (required for audit)',
                            ),
                          ),
                        ),
                        if (_saveMessage != null) ...[
                          const SizedBox(height: AppSpacing.sm),
                          _notice(context, _saveMessage!),
                        ],
                        const SizedBox(height: AppSpacing.md),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: FilledButton(
                            onPressed: _saving
                                ? null
                                : () => _savePolicy(policy),
                            child: Text(
                              _saving
                                  ? _tr('جارٍ الحفظ…', 'Saving…')
                                  : _tr('حفظ السياسة', 'Save policy'),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          FutureBuilder<Map<String, dynamic>>(
            future: _smsStatusFuture,
            builder: (context, snapshot) {
              final data = snapshot.data;
              final providers = data?['providers'] is List
                  ? (data!['providers'] as List)
                  : const [];
              final deliveryCounts = data?['delivery_counts'] is Map
                  ? data!['delivery_counts'] as Map
                  : const <String, dynamic>{};
              final usageLimits = data?['usage_limits'] is Map
                  ? data!['usage_limits'] as Map
                  : const <String, dynamic>{};
              final controlsReady =
                  data?['sms_controls_version'] == 1 &&
                  data?['suspended'] is bool &&
                  usageLimits['daily_request_limit'] is num;
              final recentAudit = data?['recent_audit'] is List
                  ? data!['recent_audit'] as List
                  : const [];
              final providerObservedAt = data?['provider_observed_at'];
              if (_smsDailyLimit.text.isEmpty &&
                  usageLimits['daily_request_limit'] != null) {
                _smsDailyLimit.text = usageLimits['daily_request_limit']
                    .toString();
              }
              return AdminSectionCard(
                title: _tr('إدارة الرسائل النصية', 'SMS management'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                      if (data != null)
                        Text(
                          _tr(
                            'مرسل: ${deliveryCounts['submitted'] ?? 0} · تم التسليم: ${deliveryCounts['delivered'] ?? 0} · مرفوض: ${deliveryCounts['rejected'] ?? 0} · فشل: ${deliveryCounts['failed'] ?? 0} · غير مؤكد: ${deliveryCounts['uncertain'] ?? 0}',
                            'Submitted: ${deliveryCounts['submitted'] ?? 0} · Delivered: ${deliveryCounts['delivered'] ?? 0} · Rejected: ${deliveryCounts['rejected'] ?? 0} · Failed: ${deliveryCounts['failed'] ?? 0} · Uncertain: ${deliveryCounts['uncertain'] ?? 0}',
                          ),
                        ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(_smsStatusLabel(snapshot, data)),
                      Text(
                        _tr(
                          'Taqnyat مُجهّز للمستقبل وغير مفعّل؛ يلزم اعتماد المرسل وبيانات الاعتماد.',
                          'Taqnyat is prepared for future use and remains disabled pending sender approval and credentials.',
                        ),
                      ),
                      for (final provider in providers)
                        if (provider is Map)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(provider['name']?.toString() ?? 'SMS'),
                            subtitle: Text(_providerReadinessLabel(provider)),
                            trailing: Text(_providerBalanceLabel(provider)),
                          ),
                      if (data != null && usageLimits.isNotEmpty)
                        Text(
                          _tr(
                            'محاولات اليوم: ${usageLimits['daily_attempts'] ?? 0} / ${usageLimits['daily_request_limit'] ?? '—'} · مهلة إعادة الإرسال: ${usageLimits['phone_resend_cooldown_seconds'] ?? 30} ثانية',
                            'Daily attempts: ${usageLimits['daily_attempts'] ?? 0} / ${usageLimits['daily_request_limit'] ?? '—'} · resend cooldown: ${usageLimits['phone_resend_cooldown_seconds'] ?? 30}s',
                          ),
                        ),
                      if (data != null)
                        Text(
                          _tr(
                            'إرسالات مصرح بها قيد التنفيذ: ${data['active_submissions'] ?? 0}',
                            'Authorized submissions in progress: ${data['active_submissions'] ?? 0}',
                          ),
                        ),
                      if (data?['provider_observed_at'] != null)
                        Text(
                          _tr(
                            'آخر رصد لإعداد المزود: $providerObservedAt',
                            'Provider configuration last observed: $providerObservedAt',
                          ),
                        ),
                      if (recentAudit.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          _tr(
                            'سجل إجراءات SMS الأخير',
                            'Recent SMS control audit',
                          ),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        for (final entry in recentAudit)
                          if (entry is Map)
                            ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(_auditActionLabel(entry['action'])),
                              subtitle: Text(
                                '${entry['reason'] ?? ''} · ${entry['created_at'] ?? ''}',
                              ),
                            ),
                      ],
                      if (!widget.canManage)
                        Text(
                          _tr(
                            'يتطلب الاطلاع صلاحية الإعدادات.',
                            'Viewing requires settings permission.',
                          ),
                        ),
                      if (widget.canManage && data != null && !controlsReady)
                        Text(
                          _tr(
                            'لم يتم التحقق من عقد ضوابط SMS؛ أدوات التحكم معطلة.',
                            'SMS control contract is not verified; controls are disabled.',
                          ),
                        ),
                      if (widget.canManage && data != null && controlsReady)
                        Column(
                          children: [
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: TextButton(
                                onPressed: _refreshingProviderStatus
                                    ? null
                                    : _refreshSmsProviderStatus,
                                child: Text(
                                  _refreshingProviderStatus
                                      ? _tr(
                                          'جارٍ تحديث الحالة…',
                                          'Refreshing provider status…',
                                        )
                                      : _tr(
                                          'تحديث حالة المزود',
                                          'Refresh provider status',
                                        ),
                                ),
                              ),
                            ),
                            if (_smsMessage != null) Text(_smsMessage!),
                            TextField(
                              controller: _smsReason,
                              onChanged: (_) => setState(() {}),
                              maxLength: 500,
                              decoration: InputDecoration(
                                labelText: _tr(
                                  'سبب الإجراء (مطلوب للتدقيق)',
                                  'Action reason (required for audit)',
                                ),
                              ),
                            ),
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: OutlinedButton(
                                onPressed:
                                    _saving || _smsReason.text.trim().length < 3
                                    ? null
                                    : () => _toggleSmsSuspension(data),
                                child: Text(
                                  data['suspended'] == true
                                      ? _tr('استئناف الإرسال', 'Resume sending')
                                      : _tr(
                                          'إيقاف الإرسال فوراً',
                                          'Suspend sending',
                                        ),
                                ),
                              ),
                            ),
                            TextField(
                              controller: _smsDailyLimit,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: _tr(
                                  'الحد اليومي لطلبات مزود الرسائل (1–10000)',
                                  'Daily provider-request cap (1–10000)',
                                ),
                              ),
                            ),
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: OutlinedButton(
                                onPressed: _saving
                                    ? null
                                    : () => _saveSmsDailyLimit(),
                                child: Text(
                                  _tr('حفظ حد الاستخدام', 'Save usage limit'),
                                ),
                              ),
                            ),
                            if (_saveMessage != null) ...[
                              const SizedBox(height: AppSpacing.sm),
                              _notice(context, _saveMessage!),
                            ],
                          ],
                        ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: AppSpacing.md),
          _statusCard(
            context,
            _tr('طرق الدخول', 'Sign-in methods'),
            _tr(
              'البريد وكلمة المرور والبريد OTP مدعومة. Google وApple يحتاجان إعداد المشروع. SMS غير متاح حتى تشغيل المزود.',
              'Email/password and email OTP are implemented. Google and Apple require project configuration. SMS is unavailable until its provider is operational.',
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _statusCard(
            context,
            _tr('الهوية المرتبطة', 'Linked identities'),
            _tr(
              'ربط الهويات غير مفعّل قبل التحقق من دعم المشروع ومسار الاسترداد.',
              'Identity linking remains disabled pending project capability and recovery verification.',
            ),
          ),
          if (!widget.canManage)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                _tr('عرض فقط', 'Read only'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
    ),
  );

  Future<Map<String, dynamic>> _readPolicy() async {
    final supabase = widget.client;
    if (supabase == null) return <String, dynamic>{'unavailable': true};
    final response = await supabase.rpc(
      'customer_verification_policy',
      params: const <String, dynamic>{},
    );
    if (response is Map<String, dynamic>) return response;
    throw const FormatException(
      'Invalid customer verification policy response',
    );
  }

  Future<Map<String, dynamic>> _readSmsStatus() async {
    final supabase = widget.client;
    if (supabase == null) throw StateError('SMS status unavailable');
    final response = await supabase.rpc(
      'admin_sms_operational_status',
      params: const <String, dynamic>{},
    );
    if (response is Map<String, dynamic>) return response;
    throw const FormatException('Invalid SMS status response');
  }

  String _smsStatusLabel(
    AsyncSnapshot<Map<String, dynamic>> snapshot,
    Map<String, dynamic>? data,
  ) {
    if (snapshot.connectionState == ConnectionState.waiting) {
      return _tr('جارٍ تحميل حالة التشغيل…', 'Loading operational status…');
    }
    if (snapshot.hasError) {
      final error = snapshot.error;
      if (error is PostgrestException && error.code == '42501') {
        return _tr(
          'ليس لديك صلاحية الاطلاع على حالة الرسائل.',
          'You do not have permission to view SMS operational status.',
        );
      }
      return _tr(
        'حالة التشغيل غير متاحة من الخادم.',
        'Operational status is unavailable from the server.',
      );
    }
    if (data == null) {
      return _tr(
        'حالة التشغيل غير متاحة من الخادم.',
        'Operational status is unavailable from the server.',
      );
    }
    return _tr(
      'المزود المحدد: ${data['selected_provider'] ?? 'غير معروف'} · الوضع: ${_operatingModeLabel(data['operating_mode'])} · التوفر: ${_availabilityLabel(data['provider_availability'])}',
      'Selected provider: ${data['selected_provider'] ?? 'unknown'} · mode: ${_operatingModeLabel(data['operating_mode'])} · availability: ${_availabilityLabel(data['provider_availability'])}',
    );
  }

  String _operatingModeLabel(Object? mode) => switch (mode?.toString()) {
    'suspended' => _tr('موقوف', 'suspended'),
    'configured_available' => _tr(
      'الحساب متاح عبر واجهة المزود',
      'provider account API available',
    ),
    'configured_not_live_verified' => _tr(
      'مُعدّ دون تحقق حي',
      'configured, not live verified',
    ),
    'unconfigured' => _tr('غير مُعدّ', 'unconfigured'),
    _ => _tr('غير معروف', 'unknown'),
  };

  String _auditActionLabel(Object? action) => switch (action?.toString()) {
    'suspend' => _tr('إيقاف الإرسال', 'Suspended sending'),
    'resume' => _tr('استئناف الإرسال', 'Resumed sending'),
    'usage_limits' => _tr('تحديث حد الاستخدام', 'Updated usage limit'),
    'provider_status' => _tr('تحديث حالة المزود', 'Refreshed provider status'),
    _ => _tr('إجراء إعدادات', 'Settings action'),
  };

  String _providerReadinessLabel(Map provider) {
    final configured = provider['configured'];
    final availability = provider['availability']?.toString() ?? 'unknown';
    final readiness = configured == true
        ? _tr('مُعدّ', 'Configured')
        : configured == false
        ? _tr('غير مُعدّ', 'Not configured')
        : _tr('غير معروف', 'Unknown');
    return _tr(
      '$readiness · التوفر: ${_availabilityLabel(availability)}',
      '$readiness · availability: ${_availabilityLabel(availability)}',
    );
  }

  String _providerBalanceLabel(Map provider) {
    final availability = provider['balance_availability']?.toString();
    if (availability == 'available') {
      return provider['balance_status']?.toString() ??
          _tr('الرصيد غير متاح', 'Balance unavailable');
    }
    if (availability == 'unknown') {
      return _tr('الرصيد غير معروف', 'Balance unknown');
    }
    final legacyStatus = provider['balance_status']?.toString();
    if (availability == null &&
        legacyStatus != null &&
        legacyStatus != 'unknown' &&
        legacyStatus != 'unavailable') {
      return legacyStatus;
    }
    return _tr('غير متاح', 'Unavailable');
  }

  String _availabilityLabel(Object? value) => switch (value?.toString()) {
    'available' => _tr('واجهة حساب المزود متاحة', 'account API available'),
    'unavailable' => _tr(
      'واجهة حساب المزود غير متاحة',
      'account API unavailable',
    ),
    _ => _tr('غير مؤكد', 'unknown'),
  };

  Future<void> _refreshSmsProviderStatus() async {
    final client = widget.client;
    if (client == null || !widget.canManage || _refreshingProviderStatus) {
      return;
    }
    setState(() {
      _refreshingProviderStatus = true;
      _smsMessage = null;
    });
    try {
      final refresh = widget.refreshSmsProviderStatus;
      if (refresh != null) {
        await refresh();
      } else {
        final result = await client.functions.invoke(
          'admin-sms-provider-status',
        );
        if (result.status < 200 ||
            result.status >= 300 ||
            result.data is! Map) {
          throw StateError('Provider status refresh unavailable');
        }
      }
      if (!mounted) return;
      setState(() {
        _smsStatusFuture = _readSmsStatus();
        _smsMessage = _tr(
          'تم تحديث حالة حساب المزود. لا يعني ذلك تسليم الرسالة.',
          'Provider account status refreshed; this does not mean an SMS was delivered.',
        );
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _smsMessage = _tr(
            'تعذر تحديث حالة حساب المزود. تحقّق من الصلاحية والاتصال.',
            'Provider status refresh failed; check permission and connectivity.',
          );
        });
      }
    } finally {
      if (mounted) setState(() => _refreshingProviderStatus = false);
    }
  }

  Future<void> _saveSmsDailyLimit() async {
    final client = widget.client;
    final limit = int.tryParse(_smsDailyLimit.text.trim());
    final reason = _smsReason.text.trim();
    if (client == null ||
        !widget.canManage ||
        limit == null ||
        limit < 1 ||
        limit > 10000 ||
        reason.length < 3) {
      setState(
        () => _saveMessage = _tr(
          'أدخل حداً من 1 إلى 10000 وسبباً من 3 أحرف على الأقل.',
          'Enter a limit from 1 to 10000 and a reason of at least 3 characters.',
        ),
      );
      return;
    }
    setState(() {
      _saving = true;
      _saveMessage = null;
    });
    try {
      await client.rpc(
        'admin_set_sms_daily_request_limit',
        params: {'p_limit': limit, 'p_reason': reason},
      );
      if (mounted) {
        setState(() {
          _smsReason.clear();
          _smsStatusFuture = _readSmsStatus();
          _saveMessage = _tr(
            'تم تحديث الحد وتسجيل السبب.',
            'Usage limit updated and audit reason recorded.',
          );
        });
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _saveMessage = _tr(
            error is PostgrestException && error.code == '42501'
                ? 'ليس لديك صلاحية تغيير إعدادات SMS.'
                : 'تعذر تحديث الحد.',
            error is PostgrestException && error.code == '42501'
                ? 'You do not have permission to change SMS controls.'
                : 'Could not update the usage limit.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggleSmsSuspension(Map<String, dynamic> current) async {
    final client = widget.client;
    if (client == null ||
        !widget.canManage ||
        _smsReason.text.trim().length < 3) {
      return;
    }
    setState(() => _saving = true);
    try {
      await client.rpc(
        'admin_set_sms_suspension',
        params: {
          'p_suspended': current['suspended'] != true,
          'p_reason': _smsReason.text.trim(),
        },
      );
      if (mounted) {
        setState(() {
          _smsReason.clear();
          _smsStatusFuture = _readSmsStatus();
        });
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _saveMessage = _tr(
            error is PostgrestException && error.code == '42501'
                ? 'ليس لديك صلاحية تغيير إعدادات SMS.'
                : 'تعذر تحديث حالة SMS.',
            error is PostgrestException && error.code == '42501'
                ? 'You do not have permission to change SMS controls.'
                : 'Could not update SMS state.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _savePolicy(Map<String, dynamic> current) async {
    final client = widget.client;
    final mode = _selectedMode ?? current['mode']?.toString() ?? 'email_first';
    if (client == null || _reason.text.trim().isEmpty) {
      setState(
        () => _saveMessage = _tr(
          'أدخل سبباً واحصل على سياسة من الخادم.',
          'Enter a reason and load the server policy first.',
        ),
      );
      return;
    }
    final nextPolicy = jsonDecode(jsonEncode(current)) as Map<String, dynamic>;
    nextPolicy.remove('mode');
    nextPolicy.remove('version');
    final services = Map<String, dynamic>.from(nextPolicy['services'] as Map);
    for (final service in [
      'online_payment',
      'reservation',
      'cash_on_delivery',
    ]) {
      final config = Map<String, dynamic>.from(services[service] as Map);
      config['requires_verified_phone'] = _phoneVerificationRequired;
      config['requires_valid_contact_phone'] = true;
      services[service] = config;
    }
    nextPolicy['services'] = services;
    nextPolicy['customer_phone_verification'] = <String, dynamic>{
      'required_for_customer_workflows': _phoneVerificationRequired,
    };
    setState(() {
      _saving = true;
      _saveMessage = null;
    });
    try {
      await client.rpc(
        'admin_update_customer_verification_policy',
        params: {
          'p_expected_version': int.parse(current['version'].toString()),
          'p_mode': mode,
          'p_policy': nextPolicy,
          'p_reason': _reason.text.trim(),
        },
      );
      if (!mounted) return;
      _reason.clear();
      setState(() {
        _selectedMode = null;
        _policyFuture = _readPolicy();
        _loadedPolicyVersion = null;
        _saveMessage = _tr(
          'تم حفظ السياسة وتسجيل التغيير.',
          'Policy saved and change audited.',
        );
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _saveMessage = _tr(
            'تعذر الحفظ. تحقق من الصلاحية وإصدار السياسة.',
            'Save failed. Check permission and policy version.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _statusCard(BuildContext context, String title, String detail) {
    final theme = Theme.of(context);
    return AdminSectionCard(
      title: title,
      child: Text(
        detail,
        style: TextStyle(
          color: adminBodyColor(theme),
          fontSize: AppFontSizes.size11_5,
          height: AppTextHeights.line1_6,
        ),
      ),
    );
  }

  /// رسالة حفظ/حالة داخل البطاقة: خلفية هادئة مميزة بدل نص عارٍ يلتصق بالحقول.
  Widget _notice(BuildContext context, String message) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: adminFlagBackground(
          theme,
          AppColor.adminAccent,
          AppColor.adminAccentSurface,
        ),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Text(
        message,
        style: TextStyle(
          color: adminFlagForeground(theme, AppColor.adminAccent),
          fontSize: AppFontSizes.size10_5,
          fontWeight: AppFontWeights.semiBold,
          height: AppTextHeights.line1_5,
        ),
      ),
    );
  }
}
