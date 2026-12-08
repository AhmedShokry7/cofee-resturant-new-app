import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/error/admin_error_log.dart';
import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/features/visual_editor/data/design_image_upload.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/theme/typography.dart';

class EmailDesignPage extends StatefulWidget {
  const EmailDesignPage({super.key, required this.canManage});

  final bool canManage;

  @override
  State<EmailDesignPage> createState() => _EmailDesignPageState();
}

class _EmailDesignPageState extends State<EmailDesignPage> {
  final _formKey = GlobalKey<FormState>();
  final _fields = <String, TextEditingController>{};
  bool _loading = true;
  bool _saving = false;
  bool _uploading = false;
  bool _contentArabic = true;
  bool? _previewArabic;
  String? _error;
  String? _activeField;

  static const _defaults = <String, String>{
    'appNameAr': 'غيم وسحب',
    'appNameEn': 'Ghem & Sohob',
    'logoUrl': '',
    'logoWidth': '160',
    'cardRadius': '18',
    'layoutStyle': 'centered',
    'showLogo': 'true',
    'primaryColor': '#078A75',
    'backgroundColor': '#F3F6F5',
    'surfaceColor': '#FFFFFF',
    'textColor': '#172522',
    'buttonColor': '#078A75',
    'otpCodeColor': '#078A75',
    'footerAr': 'هذه رسالة آلية من {{app_name}}.',
    'footerEn': 'This is an automated message from {{app_name}}.',
    'signupSubjectAr': 'تأكيد بريدك الإلكتروني | {{app_name}}',
    'signupSubjectEn': '{{app_name}} | Confirm your email',
    'signupTitleAr': 'تأكيد بريدك الإلكتروني',
    'signupTitleEn': 'Confirm your email',
    'signupBodyAr':
        'مرحبًا {{customer_name}}، أدخل رمز التحقق التالي لإكمال إنشاء حسابك.',
    'signupBodyEn': 'Hello {{customer_name}}, enter the verification code below to finish creating your account.',
    'otpLabelAr': 'رمز التحقق',
    'otpLabelEn': 'Verification code',
  };

  SupabaseClient get _db => SupabaseService.client;
  bool get _ar => AppLocale.instance.isArabic;
  String _tr(String ar, String en) => _ar ? ar : en;

  TextEditingController _controller(String key) => _fields.putIfAbsent(key, () {
    final controller = TextEditingController(text: _defaults[key] ?? '');
    controller.addListener(() {
      if (mounted) setState(() {});
    });
    return controller;
  });

  @override
  void initState() {
    super.initState();
    _previewArabic = _ar;
    if (widget.canManage) _load();
  }

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    if (!widget.canManage) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _db.rpc('admin_email_design_get');
      final config = result is Map
          ? Map<String, dynamic>.from(result)
          : <String, dynamic>{};
      for (final entry in _defaults.entries) {
        _controller(entry.key).text = '${config[entry.key] ?? entry.value}';
      }
    } catch (error) {
      logAdminError(operation: 'admin.email_design.load', error: error);
      _error = _tr(
        'تعذر تحميل الإعدادات. حاول مجددًا.',
        'Could not load settings. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (!widget.canManage) return;
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final config = <String, String>{
        for (final key in _defaults.keys) key: _controller(key).text.trim(),
      };
      await _db.rpc('admin_email_design_save', params: {'p_config': config});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _tr('تم حفظ تصميم رسالة التحقق.', 'OTP email design saved.'),
            ),
          ),
        );
      }
    } catch (error) {
      logAdminError(operation: 'admin.email_design.save', error: error);
      if (mounted) {
        setState(() {
          _error = _tr(
            'تعذر الحفظ. حاول مجددًا.',
            'Could not save settings. Please try again.',
          );
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _uploadLogo() async {
    if (!widget.canManage) return;
    setState(() => _uploading = true);
    try {
      final url = await DesignImageUpload.pickAndUpload();
      if (url != null && mounted) {
        _controller('logoUrl').text = url;
        await _save();
      }
    } catch (error) {
      logAdminError(operation: 'admin.email_design.upload_logo', error: error);
      if (mounted) {
        setState(() {
          _error = _tr(
            'تعذر رفع الصورة. حاول مجددًا.',
            'Image upload failed. Please try again.',
          );
        });
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  bool _isArabicField(String key) => key.endsWith('Ar') || key == 'appNameAr';

  Widget _field(
    String key,
    String label, {
    int lines = 1,
    String? hint,
    bool required = false,
    TextInputType? keyboardType,
  }) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return TextFormField(
      controller: _controller(key),
      maxLines: lines,
      keyboardType: keyboardType,
      textDirection: _isArabicField(key)
          ? TextDirection.rtl
          : TextDirection.ltr,
      onTap: () => _activeField = key,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        alignLabelWithHint: lines > 1,
        filled: true,
        fillColor: dark ? AppColor.darkSurface : theme.colorScheme.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          borderSide: BorderSide(
            color: dark ? AppColor.darkBorder : AppColor.borderColor,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          borderSide: BorderSide(
            color: dark ? AppColor.darkBorder : AppColor.borderColor,
          ),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
      ),
      validator: (value) {
        final text = (value ?? '').trim();
        if (required && text.isEmpty) {
          return _tr('هذا الحقل مطلوب', 'This field is required');
        }
        if (key.endsWith('Color') &&
            !RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(text)) {
          return _tr('اكتب لونًا بصيغة #078A75', 'Enter a color like #078A75');
        }
        if (key == 'logoWidth' &&
            (int.tryParse(text) == null ||
                int.parse(text) < 48 ||
                int.parse(text) > 320)) {
          return _tr('العرض من 48 إلى 320 بكسل', 'Width must be 48–320 px');
        }
        if (key == 'cardRadius' &&
            (int.tryParse(text) == null ||
                int.parse(text) < 0 ||
                int.parse(text) > 32)) {
          return _tr('نصف القطر من 0 إلى 32', 'Radius must be 0–32');
        }
        return null;
      },
    );
  }

  Widget _section({
    required String title,
    required String subtitle,
    required IconData icon,
    required Widget child,
  }) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.xxl),
        border: Border.all(
          color: dark ? AppColor.darkBorder : AppColor.adminCardBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: AppSizes.px38,
                height: AppSizes.px38,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: Icon(
                  icon,
                  color: theme.colorScheme.primary,
                  size: AppSizes.px20,
                ),
              ),
              const SizedBox(width: AppSizes.px12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: AppFontWeights.bold,
                      ),
                    ),
                    const SizedBox(height: AppSizes.px3),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.px18),
          child,
        ],
      ),
    );
  }

  Widget _responsiveFields(List<Widget> children) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 620 ? 2 : 1;
      final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
      return Wrap(
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.md,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );

  Widget _header() {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColor.primaryColor, AppColor.sidebarActiveBackground],
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
        ),
        borderRadius: BorderRadius.circular(AppRadius.xxl),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final title = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: AppSizes.px48,
                height: AppSizes.px48,
                decoration: BoxDecoration(
                  color: AppColor.whiteColor.withValues(alpha: .15),
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                ),
                child: const Icon(
                  Icons.mark_email_read_outlined,
                  color: AppColor.whiteColor,
                ),
              ),
              const SizedBox(width: AppSizes.px14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: AppColor.whiteColor.withValues(alpha: .14),
                        borderRadius: BorderRadius.circular(
                          AppRadius.extraLarge,
                        ),
                      ),
                      child: Text(
                        _tr('إعدادات رسائل OTP', 'OTP EMAIL SETTINGS'),
                        style: const TextStyle(
                          color: AppColor.whiteColor,
                          fontSize: AppFontSizes.size10,
                          fontWeight: AppFontWeights.bold,
                          letterSpacing: .7,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSizes.px9),
                    Text(
                      _tr(
                        'تصميم رسائل رمز التحقق',
                        'Verification code email design',
                      ),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: AppColor.whiteColor,
                        fontWeight: AppFontWeights.extraBold,
                      ),
                    ),
                    const SizedBox(height: AppSizes.px5),
                    Text(
                      _tr(
                        'خصّص شكل ومحتوى رسالة رمز التحقق التي تصل للعميل عند إنشاء حسابه.',
                        'Customize the look and copy of the one-time verification code email sent when a customer signs up.',
                      ),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColor.whiteColor.withValues(alpha: .84),
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
          final actions = Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              IconButton.filledTonal(
                onPressed: _loading ? null : _load,
                tooltip: _tr('إعادة تحميل الإعدادات', 'Reload settings'),
                style: IconButton.styleFrom(
                  backgroundColor: AppColor.whiteColor.withValues(alpha: .14),
                  foregroundColor: AppColor.whiteColor,
                ),
                icon: const Icon(Icons.refresh),
              ),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColor.whiteColor,
                  foregroundColor: AppColor.sidebarActiveBackground,
                ),
                icon: _saving
                    ? const SizedBox(
                        width: AppSizes.px16,
                        height: AppSizes.px16,
                        child: CircularProgressIndicator(
                          strokeWidth: AppSizes.px2,
                        ),
                      )
                    : const Icon(Icons.save_outlined, size: AppSizes.px18),
                label: Text(
                  _saving
                      ? _tr('جارٍ الحفظ…', 'Saving…')
                      : _tr('حفظ التصميم', 'Save design'),
                ),
              ),
            ],
          );
          if (constraints.maxWidth < 680) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                title,
                const SizedBox(height: AppSizes.px18),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: actions,
                ),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: title),
              const SizedBox(width: AppSizes.px16),
              actions,
            ],
          );
        },
      ),
    );
  }

  Widget _identitySection() => _section(
    title: _tr('هوية الرسالة', 'Email identity'),
    subtitle: _tr(
      'اسم التطبيق والشعار الظاهران في رسالة التحقق.',
      'App name and logo displayed in the verification email.',
    ),
    icon: Icons.storefront_outlined,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _responsiveFields([
          _field(
            'appNameAr',
            _tr('اسم التطبيق بالعربية', 'App name in Arabic'),
            required: true,
          ),
          _field(
            'appNameEn',
            _tr('اسم التطبيق بالإنجليزية', 'App name in English'),
            required: true,
          ),
        ]),
        const SizedBox(height: AppSizes.px12),
        _logoSource(),
        const SizedBox(height: AppSizes.px12),
        _responsiveFields([
          _field(
            'logoUrl',
            _tr('رابط الشعار (اختياري)', 'Logo URL (optional)'),
            hint: 'https://…',
          ),
          _field(
            'logoWidth',
            _tr('عرض الشعار بالبكسل', 'Logo width in pixels'),
            keyboardType: TextInputType.number,
          ),
        ]),
        const SizedBox(height: AppSizes.px4),
        Material(
          color: Colors.transparent,
          child: SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text(_tr('إظهار الشعار في الرسالة', 'Show logo in email')),
            subtitle: Text(
              _tr(
                'عند الإيقاف سيظهر اسم التطبيق فقط.',
                'When off, only the app name is shown.',
              ),
            ),
            value: _controller('showLogo').text == 'true',
            onChanged: (value) => _controller('showLogo').text = '$value',
          ),
        ),
      ],
    ),
  );

  Widget _logoSource() {
    final url = _controller('logoUrl').text.trim();
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: AppSizes.px58,
          height: AppSizes.px58,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          child: url.startsWith('https://')
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  child: Image.network(
                    url,
                    width: 54,
                    height: 54,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) =>
                        const Icon(Icons.broken_image_outlined),
                  ),
                )
              : const Icon(Icons.image_outlined, size: AppSizes.px25),
        ),
        const SizedBox(width: AppSizes.px12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _tr('معاينة الشعار', 'Logo preview'),
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: AppSizes.px3),
              Text(
                url.isEmpty
                    ? _tr(
                        'ارفع صورة أو أضف رابطًا يدويًا.',
                        'Upload an image or enter a URL manually.',
                      )
                    : _tr(
                        'سيُستخدم هذا الشعار في رسالة OTP.',
                        'This logo will appear in the OTP email.',
                      ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSizes.px8),
        OutlinedButton.icon(
          onPressed: _uploading ? null : _uploadLogo,
          icon: _uploading
              ? const SizedBox(
                  width: AppSizes.px15,
                  height: AppSizes.px15,
                  child: CircularProgressIndicator(strokeWidth: AppSizes.px2),
                )
              : const Icon(Icons.upload_outlined, size: AppSizes.px18),
          label: Text(_tr('رفع شعار', 'Upload logo')),
        ),
      ],
    );
  }

  Widget _styleSection() => _section(
    title: _tr('الألوان والتنسيق', 'Colors and layout'),
    subtitle: _tr(
      'اضبط ألوان خلفية البريد والبطاقة والنص ورمز التحقق.',
      'Set the email background, card, text, and OTP colors.',
    ),
    icon: Icons.palette_outlined,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 740
                ? 3
                : constraints.maxWidth >= 460
                ? 2
                : 1;
            final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
            const items = <(String, String, String)>[
              ('primaryColor', 'اللون الأساسي', 'Primary color'),
              ('backgroundColor', 'خلفية البريد', 'Email background'),
              ('surfaceColor', 'خلفية البطاقة', 'Card background'),
              ('textColor', 'لون النص', 'Text color'),
              ('buttonColor', 'لون الزر', 'Button color'),
              ('otpCodeColor', 'لون رمز OTP', 'OTP code color'),
            ];
            return Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.md,
              children: [
                for (final item in items)
                  SizedBox(
                    width: width,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: AppSizes.px15,
                              height: AppSizes.px15,
                              decoration: BoxDecoration(
                                color: _previewColor(item.$1),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: themeBorderColor(context),
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSizes.px7),
                            Expanded(
                              child: Text(
                                _tr(item.$2, item.$3),
                                style: Theme.of(context).textTheme.labelMedium,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSizes.px7),
                        _field(item.$1, '#078A75'),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: AppSizes.px14),
        _responsiveFields([
          _field(
            'cardRadius',
            _tr('استدارة البطاقة بالبكسل', 'Card corner radius in pixels'),
            keyboardType: TextInputType.number,
          ),
          DropdownButtonFormField<String>(
            initialValue: _controller('layoutStyle').text,
            decoration: InputDecoration(
              labelText: _tr('تخطيط الرسالة', 'Email layout'),
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.lg),
              ),
            ),
            items: [
              DropdownMenuItem(
                value: 'centered',
                child: Text(_tr('مركزي', 'Centered')),
              ),
              DropdownMenuItem(
                value: 'simple',
                child: Text(_tr('بسيط', 'Simple')),
              ),
            ],
            onChanged: (value) {
              if (value != null) _controller('layoutStyle').text = value;
            },
          ),
        ]),
      ],
    ),
  );

  Color themeBorderColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? AppColor.darkBorder
      : AppColor.borderColor;

  Widget _otpSection() => _section(
    title: _tr('محتوى رسالة رمز التحقق', 'Verification code email content'),
    subtitle: _tr(
      'عدّل عنوان البريد ونص الرسالة واسم الرمز لكل لغة.',
      'Edit the email subject, message, and code label for each language.',
    ),
    icon: Icons.password_outlined,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            ChoiceChip(
              label: Text(_tr('العربية', 'Arabic')),
              selected: _contentArabic,
              onSelected: (_) => setState(() => _contentArabic = true),
            ),
            ChoiceChip(
              label: Text(_tr('الإنجليزية', 'English')),
              selected: !_contentArabic,
              onSelected: (_) => setState(() => _contentArabic = false),
            ),
          ],
        ),
        const SizedBox(height: AppSizes.px14),
        _variables(),
        const SizedBox(height: AppSizes.px14),
        _field(
          _contentArabic ? 'signupSubjectAr' : 'signupSubjectEn',
          _tr('عنوان البريد (Subject)', 'Email subject'),
          required: true,
        ),
        const SizedBox(height: AppSizes.px12),
        _field(
          _contentArabic ? 'signupTitleAr' : 'signupTitleEn',
          _tr('عنوان الرسالة', 'Email heading'),
          required: true,
        ),
        const SizedBox(height: AppSizes.px12),
        _field(
          _contentArabic ? 'signupBodyAr' : 'signupBodyEn',
          _tr('نص الرسالة', 'Email message'),
          lines: 4,
          required: true,
        ),
        const SizedBox(height: AppSizes.px12),
        _field(
          _contentArabic ? 'otpLabelAr' : 'otpLabelEn',
          _tr('وصف رمز التحقق', 'Verification code label'),
          required: true,
        ),
        const SizedBox(height: AppSizes.px12),
        _field(
          _contentArabic ? 'footerAr' : 'footerEn',
          _tr('التذييل', 'Footer'),
          lines: 2,
        ),
      ],
    ),
  );

  void _insertVariable(String value) {
    final key =
        _activeField ?? (_contentArabic ? 'signupBodyAr' : 'signupBodyEn');
    final controller = _controller(key);
    final selection = controller.selection;
    final start = selection.isValid && selection.start >= 0
        ? selection.start
        : controller.text.length;
    final end = selection.isValid && selection.end >= start
        ? selection.end
        : start;
    controller.value = controller.value
        .replaced(TextRange(start: start, end: end), value)
        .copyWith(
          selection: TextSelection.collapsed(offset: start + value.length),
        );
  }

  Widget _variables() {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: .35),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _tr('متغيرات قابلة للإدراج', 'Available placeholders'),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: AppFontWeights.bold,
            ),
          ),
          const SizedBox(height: AppSizes.px3),
          Text(
            _tr(
              'اضغط على متغير لإضافته في موضع المؤشر داخل الحقل المحدد.',
              'Tap a placeholder to insert it at the cursor in the selected field.',
            ),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSizes.px9),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              for (final value in [
                '{{customer_name}}',
                '{{app_name}}',
                '{{email}}',
                '{{otp}}',
              ])
                ActionChip(
                  label: Text(value),
                  onPressed: () => _insertVariable(value),
                ),
            ],
          ),
          const SizedBox(height: AppSizes.px4),
          Text(
            _tr(
              'تُستبدل تلقائيًا ببيانات العميل ورمز التحقق وقت الإرسال.',
              'Replaced with customer details and the verification code when sent.',
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _previewPanel() {
    final theme = Theme.of(context);
    final previewArabic = _previewArabic ?? _ar;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.xxl),
        border: Border.all(
          color: theme.brightness == Brightness.dark
              ? AppColor.darkBorder
              : AppColor.adminCardBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: AppSizes.px36,
                height: AppSizes.px36,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: Icon(
                  Icons.visibility_outlined,
                  color: theme.colorScheme.primary,
                  size: AppSizes.px19,
                ),
              ),
              const SizedBox(width: AppSizes.px10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _tr('معاينة الرسالة', 'Email preview'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: AppFontWeights.bold,
                      ),
                    ),
                    Text(
                      _tr('تتحدث مع كل تعديل', 'Updates as you edit'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.px14),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              ChoiceChip(
                label: Text(_tr('عربي', 'Arabic')),
                selected: previewArabic,
                onSelected: (_) => setState(() => _previewArabic = true),
              ),
              ChoiceChip(
                label: Text(_tr('English', 'English')),
                selected: !previewArabic,
                onSelected: (_) => setState(() => _previewArabic = false),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.px14),
          _previewEmail(previewArabic),
        ],
      ),
    );
  }

  Widget _previewEmail(bool arabic) {
    final theme = Theme.of(context);
    final logo = _controller('logoUrl').text.trim();
    final appName = _controller(arabic ? 'appNameAr' : 'appNameEn').text.trim();
    final subject = _controller(arabic ? 'signupSubjectAr' : 'signupSubjectEn')
        .text
        .replaceAll('{{app_name}}', appName)
        .replaceAll('{{customer_name}}', arabic ? 'أحمد' : 'Alex')
        .replaceAll('{{email}}', 'customer@example.com')
        .replaceAll('{{otp}}', '123456');
    final body = _controller(arabic ? 'signupBodyAr' : 'signupBodyEn').text
        .replaceAll('{{customer_name}}', arabic ? 'أحمد' : 'Alex')
        .replaceAll('{{app_name}}', appName)
        .replaceAll('{{email}}', 'customer@example.com')
        .replaceAll('{{otp}}', '123456');
    final footer = _controller(arabic ? 'footerAr' : 'footerEn').text
        .replaceAll('{{app_name}}', appName);
    final radius = (double.tryParse(_controller('cardRadius').text) ?? 18)
        .clamp(0, 32)
        .toDouble();
    final showLogo = _controller('showLogo').text == 'true';

    return Directionality(
      textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: _previewColor('backgroundColor'),
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: Border.all(
            color: theme.brightness == Brightness.dark
                ? AppColor.darkBorder
                : AppColor.borderColor,
          ),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.md,
              ),
              color: theme.brightness == Brightness.dark
                  ? AppColor.darkSurfaceContainer
                  : AppColor.adminTableHeader,
              child: Row(
                children: [
                  for (final color in [
                    AppColor.errorColor,
                    AppColor.adminWarning,
                    AppColor.trendPositive,
                  ]) ...[
                    Container(
                      width: AppSizes.px8,
                      height: AppSizes.px8,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: AppSizes.px5),
                  ],
                  const Spacer(),
                  Text(
                    _tr('معاينة البريد الوارد', 'INBOX PREVIEW'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      letterSpacing: .6,
                      fontWeight: AppFontWeights.bold,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: _previewColor('surfaceColor'),
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _tr('الموضوع', 'SUBJECT'),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: AppSizes.px4),
                        Text(
                          subject,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: AppFontWeights.bold,
                            color: _previewColor('textColor'),
                          ),
                        ),
                        const SizedBox(height: AppSizes.px7),
                        Text(
                          _tr('من: ', 'From: ') + appName,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSizes.px10),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: _previewColor('surfaceColor'),
                      borderRadius: BorderRadius.circular(radius),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (showLogo && logo.startsWith('https://')) ...[
                          Center(
                            child: Image.network(
                              logo,
                              width:
                                  (double.tryParse(
                                            _controller('logoWidth').text,
                                          ) ??
                                          160)
                                      .clamp(48, 320)
                                      .toDouble(),
                              height: 54,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) =>
                                  const SizedBox.shrink(),
                            ),
                          ),
                          const SizedBox(height: AppSizes.px10),
                        ],
                        Center(
                          child: Text(
                            appName,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _previewColor('primaryColor'),
                              fontWeight: AppFontWeights.bold,
                              fontSize: AppFontSizes.size15,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSizes.px18),
                        Text(
                          _controller(
                            arabic ? 'signupTitleAr' : 'signupTitleEn',
                          ).text,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _previewColor('textColor'),
                            fontSize: AppFontSizes.size20,
                            fontWeight: AppFontWeights.bold,
                          ),
                        ),
                        const SizedBox(height: AppSizes.px8),
                        Text(
                          body,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _previewColor('textColor'),
                            height: 1.6,
                          ),
                        ),
                        const SizedBox(height: AppSizes.px18),
                        Text(
                          _controller(arabic ? 'otpLabelAr' : 'otpLabelEn')
                              .text,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _previewColor('textColor')
                                .withValues(alpha: .72),
                            fontSize: AppFontSizes.size12,
                          ),
                        ),
                        const SizedBox(height: AppSizes.px8),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.lg,
                              horizontal: AppSpacing.sm,
                            ),
                            decoration: BoxDecoration(
                              color: _previewColor('otpCodeColor')
                                  .withValues(alpha: .08),
                              borderRadius: BorderRadius.circular(AppRadius.lg),
                              border: Border.all(
                                color: _previewColor('otpCodeColor')
                                    .withValues(alpha: .20),
                              ),
                            ),
                            child: Text(
                              '123456',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: _previewColor('otpCodeColor'),
                                fontSize: AppFontSizes.size27,
                                letterSpacing: 9,
                                fontWeight: AppFontWeights.extraBold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSizes.px14),
                        FilledButton(
                          onPressed: null,
                          style: FilledButton.styleFrom(
                            backgroundColor: _previewColor('buttonColor'),
                          ),
                          child: Text(_tr('تأكيد البريد', 'Verify email')),
                        ),
                        const SizedBox(height: AppSizes.px14),
                        Text(
                          footer,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _previewColor('textColor')
                                .withValues(alpha: .60),
                            fontSize: AppFontSizes.size11,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _previewColor(String key) {
    final value =
        int.tryParse(_controller(key).text.replaceFirst('#', ''), radix: 16) ??
        0xFFFFFF;
    return Color(0xFF000000 | value);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.canManage) {
      return AdminFailureView(
        message: _tr(
          'لا تملك صلاحية إدارة تصميم البريد الإلكتروني.',
          'You do not have permission to manage email design.',
        ),
      );
    }
    return AnimatedBuilder(
      animation: AppLocale.instance,
      builder: (context, _) {
        if (_loading) return const Center(child: CircularProgressIndicator());
        return Directionality(
          textDirection: AppLocale.instance.textDirection,
          child: AdminPageFrame(
            child: SingleChildScrollView(
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _header(),
                    if (_error != null) ...[
                      const SizedBox(height: AppSizes.px14),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.errorContainer,
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.error_outline,
                              color: Theme.of(context).colorScheme.error,
                            ),
                            const SizedBox(width: AppSizes.px9),
                            Expanded(
                              child: Text(
                                _error!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSizes.px18),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final editor = Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _identitySection(),
                            const SizedBox(height: AppSizes.px14),
                            _styleSection(),
                            const SizedBox(height: AppSizes.px14),
                            _otpSection(),
                          ],
                        );
                        if (constraints.maxWidth < 1020) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              editor,
                              const SizedBox(height: AppSizes.px14),
                              _previewPanel(),
                            ],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 6, child: editor),
                            const SizedBox(width: AppSizes.px16),
                            Expanded(flex: 5, child: _previewPanel()),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: AppSizes.px18),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: _saving
                            ? const SizedBox(
                                width: AppSizes.px16,
                                height: AppSizes.px16,
                                child: CircularProgressIndicator(
                                  strokeWidth: AppSizes.px2,
                                ),
                              )
                            : const Icon(Icons.save_outlined),
                        label: Text(
                          _saving
                              ? _tr('جارٍ الحفظ…', 'Saving…')
                              : _tr(
                                  'حفظ تصميم رسالة OTP',
                                  'Save OTP email design',
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
