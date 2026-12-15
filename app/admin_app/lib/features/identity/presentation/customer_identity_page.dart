import 'package:material_ui/material_ui.dart';

import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';

/// Read-only readiness surface for Authentication & Identity. Supabase
/// provider configuration remains a project-level concern; the page reports
/// the locally selected server policy without claiming external health.
class CustomerIdentityPage extends StatefulWidget {
  const CustomerIdentityPage({super.key, required this.canManage, this.client});

  final bool canManage;
  final SupabaseClient? client;

  @override
  State<CustomerIdentityPage> createState() => _CustomerIdentityPageState();
}

class _CustomerIdentityPageState extends State<CustomerIdentityPage> {
  late Future<Map<String, dynamic>> _policyFuture;
  late Future<Map<String, dynamic>> _smsStatusFuture;
  String? _selectedMode;
  final _reason = TextEditingController();
  bool _saving = false;
  String? _saveMessage;

  @override
  void initState() {
    super.initState();
    _policyFuture = _readPolicy();
    _smsStatusFuture = _readSmsStatus();
  }

  @override
  void dispose() {
    _reason.dispose();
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
          const SizedBox(height: 18),
          FutureBuilder<Map<String, dynamic>>(
            future: _policyFuture,
            builder: (context, snapshot) {
              final policy = snapshot.data;
              final mode = _selectedMode ?? policy?['mode']?.toString();
              final version = policy?['version']?.toString();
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
                        '${codPhone ? _tr('يتطلب COD هاتفاً موثقاً', 'COD requires verified phone') : _tr('تحقق COD غير مؤكد', 'COD policy not confirmed')}';
              return _statusCard(
                context,
                _tr('سياسة التحقق', 'Verification policy'),
                status,
              );
            },
          ),
          if (widget.canManage) ...[
            const SizedBox(height: 12),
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
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _tr('وضع التحقق', 'Verification mode'),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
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
                        if (_saveMessage != null) Text(_saveMessage!),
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
                  ),
                );
              },
            ),
          ],
          const SizedBox(height: 12),
          FutureBuilder<Map<String, dynamic>>(
            future: _smsStatusFuture,
            builder: (context, snapshot) {
              final data = snapshot.data;
              final providers = data?['providers'] is List
                  ? (data!['providers'] as List)
                  : const [];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _tr('إدارة الرسائل النصية', 'SMS management'),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        snapshot.hasError || data == null
                            ? _tr(
                                'حالة التشغيل غير متاحة من الخادم.',
                                'Operational status is unavailable from the server.',
                              )
                            : _tr(
                                'المزود المحدد: ${data['selected_provider'] ?? 'غير محدد'} · الإرسال: ${data['suspended'] == true ? 'موقوف' : 'غير موقوف'}',
                                'Selected provider: ${data['selected_provider'] ?? 'unknown'} · sending: ${data['suspended'] == true ? 'suspended' : 'not suspended'}',
                              ),
                      ),
                      for (final provider in providers)
                        if (provider is Map)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(provider['name']?.toString() ?? 'SMS'),
                            subtitle: Text(
                              provider['ready'] == true
                                  ? _tr('الإعداد جاهز', 'Configured')
                                  : _tr('غير مُعدّ', 'Not configured'),
                            ),
                            trailing: Text(
                              provider['balance_status']?.toString() ??
                                  _tr('غير متاح', 'Unavailable'),
                            ),
                          ),
                      if (!widget.canManage)
                        Text(
                          _tr(
                            'يتطلب الاطلاع صلاحية الإعدادات.',
                            'Viewing requires settings permission.',
                          ),
                        ),
                      if (widget.canManage && data != null)
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: OutlinedButton(
                            onPressed: _saving ? null : _toggleSmsSuspension,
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
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          _statusCard(
            context,
            _tr('طرق الدخول', 'Sign-in methods'),
            _tr(
              'البريد وكلمة المرور والبريد OTP مدعومان بالكود. Google يحتاج إعداد المشروع. SMS غير متاح حتى تشغيل المزود.',
              'Email/password and email OTP are implemented. Google requires project configuration. SMS is unavailable until its provider is operational.',
            ),
          ),
          const SizedBox(height: 12),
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
    final response = await supabase.rpc('customer_verification_policy');
    if (response is Map<String, dynamic>) return response;
    throw const FormatException(
      'Invalid customer verification policy response',
    );
  }

  Future<Map<String, dynamic>> _readSmsStatus() async {
    final supabase = widget.client;
    if (supabase == null) throw StateError('SMS status unavailable');
    final response = await supabase.rpc('admin_sms_operational_status');
    if (response is Map<String, dynamic>) return response;
    throw const FormatException('Invalid SMS status response');
  }

  Future<void> _toggleSmsSuspension() async {
    final client = widget.client;
    if (client == null) return;
    setState(() => _saving = true);
    try {
      final current = await _smsStatusFuture;
      await client.rpc(
        'admin_set_sms_suspension',
        params: {
          'p_suspended': current['suspended'] != true,
          'p_reason': 'Admin Authentication & Identity control',
        },
      );
      if (mounted) setState(() => _smsStatusFuture = _readSmsStatus());
    } catch (_) {
      if (mounted) {
        setState(
          () => _saveMessage = _tr(
            'تعذر تحديث حالة SMS.',
            'Could not update SMS state.',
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
    for (final service in ['online_payment', 'reservation']) {
      final config = Map<String, dynamic>.from(services[service] as Map);
      config['requires_verified_phone'] = mode == 'sms_enabled';
      services[service] = config;
    }
    nextPolicy['services'] = services;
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

  Widget _statusCard(BuildContext context, String title, String detail) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(detail, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    ),
  );
}
