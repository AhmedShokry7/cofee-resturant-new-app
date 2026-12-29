import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/content/domain/admin_content_record.dart';

class AdminContentEditorDialog extends StatefulWidget {
  const AdminContentEditorDialog({
    super.key,
    required this.kind,
    this.initial,
    this.initialSortOrder = 0,
  });

  final AdminContentKind kind;
  final AdminContentRecord? initial;
  final int initialSortOrder;

  @override
  State<AdminContentEditorDialog> createState() =>
      _AdminContentEditorDialogState();
}

class _AdminContentEditorDialogState extends State<AdminContentEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _fields;
  late bool _isEnabled;

  @override
  void initState() {
    super.initState();
    final record = widget.initial;
    final values = switch (record) {
      LegalDocumentContent value => <String, String>{
        'slug': value.slug,
        'title_ar': value.titleAr,
        'title_en': value.titleEn,
        'content_ar': value.contentAr,
        'content_en': value.contentEn,
        'version': value.version,
      },
      FaqContent value => <String, String>{
        'category': value.category,
        'question_ar': value.questionAr,
        'question_en': value.questionEn,
        'answer_ar': value.answerAr,
        'answer_en': value.answerEn,
        'sort_order': '${value.sortOrder}',
      },
      OnboardingSlideContent value => <String, String>{
        'image_url': value.imageUrl,
        'title_ar': value.titleAr,
        'title_en': value.titleEn,
        'body_ar': value.bodyAr,
        'body_en': value.bodyEn,
        'sort_order': '${value.sortOrder}',
      },
      _ => switch (widget.kind) {
        AdminContentKind.legalDocument => <String, String>{
          'slug': 'privacy',
          'title_ar': 'سياسة الخصوصية',
          'title_en': 'Privacy policy',
          'version': '1.0',
          'content_ar': _privacyStarterAr,
          'content_en': _privacyStarterEn,
        },
        AdminContentKind.faq => <String, String>{
          'category': 'general',
          'question_ar': 'كيف أتابع طلبي؟',
          'question_en': 'How can I follow my order?',
          'answer_ar': 'افتح صفحة طلباتي لعرض حالة الطلب وتفاصيله. تظهر الإشعارات داخل التطبيق، ويمكن تفعيل إشعارات الهاتف من الإعدادات.',
          'answer_en': 'Open My Orders to see the order status and details. Updates appear in the app; phone notifications can be enabled in Settings.',
          'sort_order': '${widget.initialSortOrder}',
        },
        AdminContentKind.onboardingSlide => <String, String>{
          'version': '1.0',
          'category': 'general',
          'sort_order': '${widget.initialSortOrder}',
        },
      },
    };
    final keys = switch (widget.kind) {
      AdminContentKind.legalDocument => const [
        'slug',
        'title_ar',
        'title_en',
        'content_ar',
        'content_en',
        'version',
      ],
      AdminContentKind.faq => const [
        'category',
        'question_ar',
        'question_en',
        'answer_ar',
        'answer_en',
        'sort_order',
      ],
      AdminContentKind.onboardingSlide => const [
        'image_url',
        'title_ar',
        'title_en',
        'body_ar',
        'body_en',
        'sort_order',
      ],
    };
    _fields = {
      for (final key in keys)
        key: TextEditingController(text: values[key] ?? ''),
    };
    _isEnabled = switch (record) {
      LegalDocumentContent value => value.isPublished,
      FaqContent value => value.isActive,
      OnboardingSlideContent value => value.isActive,
      _ => false,
    };
  }

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String _value(String key) => _fields[key]!.text.trim();

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? S.contentRequiredField : null;

  String? _validate(String key, String? value) {
    final required = _required(value);
    if (required != null) return required;
    if (key == 'slug' && !RegExp(r'^[a-z_]+$').hasMatch(value!.trim())) {
      return S.contentInvalidSlug;
    }
    if (key == 'sort_order' && int.tryParse(value!.trim()) == null) {
      return S.contentInvalidSortOrder;
    }
    if (key == 'image_url') {
      final uri = Uri.tryParse(value!.trim());
      if (uri == null ||
          (uri.scheme != 'http' && uri.scheme != 'https') ||
          uri.host.isEmpty) {
        return S.contentInvalidImageUrl;
      }
    }
    return null;
  }

  Widget _field(String key, String label, {bool multiline = false}) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: TextFormField(
      key: ValueKey('content-field-$key'),
      controller: _fields[key],
      maxLines: multiline ? 5 : 1,
      minLines: multiline ? 3 : null,
      keyboardType: multiline ? TextInputType.multiline : null,
      textDirection: key.endsWith('_ar') ? TextDirection.rtl : null,
      decoration: InputDecoration(labelText: label),
      validator: (value) => _validate(key, value),
    ),
  );

  String get _title => switch (widget.kind) {
    AdminContentKind.legalDocument =>
      widget.initial == null ? S.contentCreateLegal : S.contentEdit,
    AdminContentKind.faq =>
      widget.initial == null ? S.contentCreateFaq : S.contentEdit,
    AdminContentKind.onboardingSlide =>
      widget.initial == null ? S.contentCreateSlide : S.contentEdit,
  };

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final record = switch (widget.kind) {
      AdminContentKind.legalDocument => LegalDocumentContent(
        id: widget.initial?.id,
        slug: _value('slug'),
        titleAr: _value('title_ar'),
        titleEn: _value('title_en'),
        contentAr: _value('content_ar'),
        contentEn: _value('content_en'),
        version: _value('version'),
        isPublished: _isEnabled,
        publishedAt: (widget.initial as LegalDocumentContent?)?.publishedAt,
        updatedAt: (widget.initial as LegalDocumentContent?)?.updatedAt,
      ),
      AdminContentKind.faq => FaqContent(
        id: widget.initial?.id,
        category: _value('category'),
        questionAr: _value('question_ar'),
        questionEn: _value('question_en'),
        answerAr: _value('answer_ar'),
        answerEn: _value('answer_en'),
        sortOrder: int.parse(_value('sort_order')),
        isActive: _isEnabled,
      ),
      AdminContentKind.onboardingSlide => OnboardingSlideContent(
        id: widget.initial?.id,
        imageUrl: _value('image_url'),
        titleAr: _value('title_ar'),
        titleEn: _value('title_en'),
        bodyAr: _value('body_ar'),
        bodyEn: _value('body_en'),
        sortOrder: int.parse(_value('sort_order')),
        isActive: _isEnabled,
      ),
    };
    Navigator.of(context).pop(record);
  }

  @override
  Widget build(BuildContext context) {
    final enabledLabel = widget.kind == AdminContentKind.legalDocument
        ? S.contentPublished
        : S.contentActive;
    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xxl),
      ),
      title: Text(_title, style: AppFonts.semiBold18(context)),
      content: SizedBox(
        width: AppDimensions.dialogWideWidth,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children:
                  switch (widget.kind) {
                    AdminContentKind.legalDocument => [
                      _field('slug', S.contentSlug),
                      _field('title_ar', S.contentTitleArabic),
                      _field('title_en', S.contentTitleEnglish),
                      _field(
                        'content_ar',
                        S.contentBodyArabic,
                        multiline: true,
                      ),
                      _field(
                        'content_en',
                        S.contentBodyEnglish,
                        multiline: true,
                      ),
                      _field('version', S.contentVersion),
                    ],
                    AdminContentKind.faq => [
                      _field('category', S.contentCategory),
                      _field('question_ar', S.contentQuestionArabic),
                      _field('question_en', S.contentQuestionEnglish),
                      _field(
                        'answer_ar',
                        S.contentAnswerArabic,
                        multiline: true,
                      ),
                      _field(
                        'answer_en',
                        S.contentAnswerEnglish,
                        multiline: true,
                      ),
                      _field('sort_order', S.contentSortOrder),
                    ],
                    AdminContentKind.onboardingSlide => [
                      _field('image_url', S.contentImageUrl),
                      _field('title_ar', S.contentTitleArabic),
                      _field('title_en', S.contentTitleEnglish),
                      _field('body_ar', S.contentBodyArabic, multiline: true),
                      _field('body_en', S.contentBodyEnglish, multiline: true),
                      _field('sort_order', S.contentSortOrder),
                    ],
                  }..add(
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _isEnabled,
                      onChanged: (value) => setState(() => _isEnabled = value),
                      title: Text(enabledLabel),
                      activeThumbColor: AppColor.primaryColor,
                    ),
                  ),
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(S.cancel),
        ),
        FilledButton.icon(
          key: const ValueKey('content-editor-save'),
          onPressed: _save,
          icon: const Icon(AppIcons.tick01),
          label: Text(S.contentSave),
        ),
      ],
    );
  }
}

const _privacyStarterAr = '''آخر تحديث: 29 ديسمبر 2026

توضح هذه الصفحة أنواع البيانات التي يستخدمها تطبيق غيم وصُهُب عند تقديم خدماته.

البيانات التي تقدمها
قد نعالج بيانات الحساب والتواصل التي تدخلها، ومعلومات الطلبات والحجوزات، والرسائل أو الملاحظات التي ترسلها عبر التطبيق.

الموقع
لاستخدام اقتراح الفروع القريبة، قد يطلب التطبيق إذن الوصول إلى موقع الجهاز. يمكنك رفض الإذن واختيار الفرع يدويًا.

كيف تُستخدم البيانات
تُستخدم البيانات لتشغيل الحساب، وإرسال الطلبات والحجوزات ومتابعتها، والرد على استفساراتك، وإدارة التفضيلات التي تختارها داخل التطبيق.

الإشعارات
لا يرسل التطبيق إشعارات الهاتف إلا بعد سماح نظام الجهاز بها وتفعيل خيار الإشعارات في إعدادات التطبيق. ويمكنك تغيير الخيارين من إعدادات الجهاز والتطبيق.

المشاركة والحماية
قد تُعالج البيانات بواسطة الخدمات التقنية اللازمة لتشغيل التطبيق وتقديم الطلب الذي اخترته. تُطبق ضوابط وصول وحماية على البيانات بحسب الأنظمة والخدمات المستخدمة.

خياراتك
يمكنك تعديل بيانات الحساب والتفضيلات المتاحة من صفحات الحساب والإعدادات. للاستفسار عن بياناتك أو طلب المساعدة، تواصل مع فريق الدعم من داخل التطبيق.

قد تُحدّث هذه السياسة عند تغيير خدمات التطبيق أو متطلبات التشغيل. راجع هذه الصفحة للاطلاع على النسخة الحالية.''';

const _privacyStarterEn = '''Last updated: 29 December 2026

This page describes the types of information used by Ghem & Sohob when providing the Customer app services.

Information you provide
We may process account and contact details you enter, order and reservation information, and messages or notes you send through the app.

Location
The app may request device location to suggest nearby branches. You can decline and choose a branch manually.

How information is used
Information is used to operate your account, submit and follow orders and reservations, respond to your requests, and apply the preferences you choose in the app.

Notifications
Phone notifications are sent only when allowed by your device and enabled in the app settings. You can change either choice in device and app settings.

Sharing and protection
Information may be processed by the technical services needed to operate the app and fulfill the service you request. Access and security controls depend on the systems and services in use.

Your choices
You can update available account details and preferences from the account and settings pages. Contact the support team in the app to ask about your information or request help.

This policy may be updated when app services or operating requirements change. Review this page for the current version.''';
