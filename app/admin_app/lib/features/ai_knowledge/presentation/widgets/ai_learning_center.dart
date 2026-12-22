import 'dart:convert';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/ai_knowledge/data/ai_knowledge_training_repository.dart';
import 'package:admin_app/features/ai_knowledge/domain/entities/ai_knowledge_version.dart';
import 'package:admin_app/shared/widgets/admin_create_button.dart';
import 'package:admin_app/shared/widgets/admin_empty_state.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';
import 'package:material_ui/material_ui.dart';

/// The Control Center view over the existing reviewed knowledge version flow.
class AiLearningCenter extends StatefulWidget {
  const AiLearningCenter({super.key, required this.canManage, this.repository});

  final bool canManage;
  final AiKnowledgeTrainingRepository? repository;

  @override
  State<AiLearningCenter> createState() => _AiLearningCenterState();
}

class _AiLearningCenterState extends State<AiLearningCenter> {
  late final AiKnowledgeTrainingRepository _repository;
  List<AiKnowledgeVersion> _versions = const [];
  Map<String, dynamic> _stats = const {};
  bool _loading = true;
  bool _busy = false;
  String? _error;

  bool get _arabic => AppLocale.instance.isArabic;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? AiKnowledgeTrainingRepository();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<Object>([
        _repository.loadVersions(limit: 200),
        _repository.loadOperationalLearningStats(),
      ]);
      final allVersions = results[0] as List<AiKnowledgeVersion>;
      if (!mounted) return;
      setState(() {
        _versions = allVersions
            .where(
              (version) =>
                  version.kind == AiKnowledgeTrainingKind.example &&
                  version.payload['learning_schema_version'] == 1,
            )
            .toList(growable: false);
        _stats = results[1] as Map<String, dynamic>;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = _arabic
              ? 'تعذّر تحميل سجلات التعلم. تحقّق من الاتصال وصلاحية settings.write.'
              : 'Learning records could not load. Check the connection and settings.write permission.';
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _createOrEdit([AiKnowledgeVersion? version]) async {
    final payload = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) =>
          _LearningExampleDialog(existing: version?.payload, arabic: _arabic),
    );
    if (payload == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final intent = '${payload['intent']}'.toLowerCase();
      final key =
          version?.knowledgeKey ??
          '${intent.replaceAll(RegExp('[^a-z0-9]+'), '_')}_${DateTime.now().microsecondsSinceEpoch}';
      await _repository.saveDraft(
        knowledgeKey: key,
        kind: AiKnowledgeTrainingKind.example,
        payload: payload,
        versionId: version?.id,
        expectedUpdatedAt: version?.updatedAt,
      );
      await _load();
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = _arabic
              ? 'لم يُحفظ المثال. راجع الحقول وحالة النسخة الحالية.'
              : 'The example was not saved. Check its fields and current version.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _transition(AiKnowledgeVersion version, String action) async {
    setState(() => _busy = true);
    try {
      switch (action) {
        case 'submit':
          await _repository.submitForReview(version);
          break;
        case 'approve':
          await _repository.approve(version);
          break;
        case 'publish':
          await _repository.publish(version);
          break;
        case 'archive':
          await _repository.archive(version);
          break;
        case 'rollback':
          await _repository.rollbackToDraft(version);
          break;
      }
      await _load();
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = _arabic
              ? 'رفض الخادم هذا الانتقال. راجع سجل النسخة وصلاحيات المراجع.'
              : 'The server rejected this transition. Check the version history and reviewer permissions.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _arabic ? 'مركز التعلم' : 'Learning Center';
    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
      children: [
        AdminSectionCard(
          title: title,
          subtitle: _arabic
              ? 'أمثلة تشغيلية بإصدارات ومراجعة مستقلة. المسودات والمرشحات لا تدخل سياق المساعد.'
              : 'Versioned operational examples with independent review. Drafts and candidates stay out of assistant context.',
          trailing: widget.canManage
              ? AdminCreateButton(
                  label: _arabic ? 'إضافة مثال' : 'Add example',
                  onPressed: _busy ? null : () => _createOrEdit(),
                )
              : null,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_error != null) ...[
                      Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    _metrics(),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      _arabic
                          ? 'الحالات المنشورة وحدها قابلة للاسترجاع. الاعتماد والنشر يتطلبان فصل الكاتب عن المراجع.'
                          : 'Only published records can be retrieved. Approval and publication preserve author/reviewer separation.',
                      style: TextStyle(
                        color: AppColor.adminMuted,
                        fontSize: AppFontSizes.size12,
                      ),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (!_loading && _versions.isEmpty)
          AdminEmptyState(
            icon: AppIcons.note01,
            message: _arabic
                ? 'لا توجد أمثلة تشغيلية بعد'
                : 'No operational examples yet',
            hint: _arabic ? 'أنشئ مسودة موثقة ثم أرسلها لمراجع مختلف.' : 'Create a documented draft and send it to a separate reviewer.',
          )
        else if (!_loading)
          for (final version in _versions) ...[
            _versionCard(version),
            const SizedBox(height: AppSpacing.sm),
          ],
      ],
    );
  }

  Widget _metrics() {
    final labels = <String, String>{
      'draft': _arabic ? 'مسودات' : 'Drafts',
      'pending_review': _arabic ? 'قيد المراجعة' : 'In review',
      'approved': _arabic ? 'معتمدة' : 'Approved',
      'published': _arabic ? 'منشورة' : 'Published',
      'archived': _arabic ? 'مؤرشفة' : 'Archived',
      'intents': _arabic ? 'نوايا مغطاة' : 'Intents',
      'dialects': _arabic ? 'لهجات' : 'Dialects',
    };
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final entry in labels.entries)
          Container(
            width: 112,
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColor.adminAccentSurface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: AppColor.adminAccent.withValues(alpha: 0.22),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_stats[entry.key] ?? 0}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  entry.value,
                  style: TextStyle(
                    color: AppColor.adminMuted,
                    fontSize: AppFontSizes.size11,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _versionCard(AiKnowledgeVersion version) {
    final payload = version.payload;
    final question = _arabic
        ? '${payload['question_ar'] ?? payload['question_en'] ?? version.knowledgeKey}'
        : '${payload['question_en'] ?? payload['question_ar'] ?? version.knowledgeKey}';
    final status = version.status.value;
    final action = switch (version.status) {
      AiKnowledgeVersionStatus.draft => 'submit',
      AiKnowledgeVersionStatus.pendingReview => 'approve',
      AiKnowledgeVersionStatus.approved => 'publish',
      AiKnowledgeVersionStatus.published => 'archive',
      AiKnowledgeVersionStatus.archived => 'rollback',
    };
    final actionLabel = switch (action) {
      'submit' => _arabic ? 'إرسال للمراجعة' : 'Submit for review',
      'approve' => _arabic ? 'اعتماد' : 'Approve',
      'publish' => _arabic ? 'نشر' : 'Publish',
      'archive' => _arabic ? 'أرشفة' : 'Archive',
      _ => _arabic ? 'إنشاء مسودة من النسخة' : 'Restore as draft',
    };
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: AppColor.adminCardBorder),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(question, style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${payload['intent'] ?? ''} · ${payload['dialect'] ?? ''} · v${version.version} · $status',
                    style: TextStyle(
                      color: AppColor.adminMuted,
                      fontSize: AppFontSizes.size11,
                    ),
                  ),
                ],
              ),
            ),
            if (widget.canManage &&
                version.status == AiKnowledgeVersionStatus.draft)
              IconButton(
                tooltip: _arabic ? 'تعديل المسودة' : 'Edit draft',
                onPressed: _busy ? null : () => _createOrEdit(version),
                icon: const Icon(AppIcons.edit01),
              ),
            if (widget.canManage)
              TextButton(
                onPressed: _busy ? null : () => _transition(version, action),
                child: Text(actionLabel),
              ),
          ],
        ),
      ),
    );
  }
}

class _LearningExampleDialog extends StatefulWidget {
  const _LearningExampleDialog({this.existing, required this.arabic});

  final Map<String, dynamic>? existing;
  final bool arabic;

  @override
  State<_LearningExampleDialog> createState() => _LearningExampleDialogState();
}

class _LearningExampleDialogState extends State<_LearningExampleDialog> {
  late final TextEditingController _intent;
  late final TextEditingController _questionAr;
  late final TextEditingController _questionEn;
  late final TextEditingController _tool;
  late final TextEditingController _arguments;
  late final TextEditingController _permissions;
  late final TextEditingController _preconditions;
  late final TextEditingController _misunderstandings;
  String _dialect = 'mixed';
  String _label = 'positive';
  String? _error;

  @override
  void initState() {
    super.initState();
    final source = widget.existing ?? const <String, dynamic>{};
    final steps = source['expected_steps'] is List
        ? (source['expected_steps'] as List).whereType<Map>().firstOrNull
        : null;
    _intent = TextEditingController(text: '${source['intent'] ?? ''}');
    _questionAr = TextEditingController(text: '${source['question_ar'] ?? ''}');
    _questionEn = TextEditingController(text: '${source['question_en'] ?? ''}');
    _tool = TextEditingController(text: '${steps?['tool'] ?? ''}');
    _arguments = TextEditingController(
      text: steps?['arguments'] is Map
          ? const JsonEncoder.withIndent('  ').convert(steps!['arguments'])
          : '{}',
    );
    _permissions = TextEditingController(
      text: _join(source['required_permissions']),
    );
    _preconditions = TextEditingController(
      text: _join(source['preconditions']),
    );
    _misunderstandings = TextEditingController(
      text: _join(source['common_misunderstandings']),
    );
    _dialect = '${source['dialect'] ?? 'mixed'}';
    _label = '${source['label'] ?? 'positive'}';
  }

  @override
  void dispose() {
    _intent.dispose();
    _questionAr.dispose();
    _questionEn.dispose();
    _tool.dispose();
    _arguments.dispose();
    _permissions.dispose();
    _preconditions.dispose();
    _misunderstandings.dispose();
    super.dispose();
  }

  String _join(Object? value) => value is List ? value.join(', ') : '';

  List<String> _split(String value) => value
      .split(',')
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .toList(growable: false);

  void _save() {
    final intent = _intent.text.trim();
    final questionAr = _questionAr.text.trim();
    final questionEn = _questionEn.text.trim();
    if (intent.isEmpty || questionAr.isEmpty || questionEn.isEmpty) {
      setState(
        () => _error = widget.arabic
            ? 'أدخل النية وسؤالًا بالعربية والإنجليزية.'
            : 'Enter an intent and both Arabic and English questions.',
      );
      return;
    }
    final steps = <Map<String, dynamic>>[];
    if (_label == 'positive') {
      try {
        final decoded = jsonDecode(_arguments.text);
        if (_tool.text.trim().isEmpty || decoded is! Map) {
          throw const FormatException();
        }
        steps.add({
          'tool': _tool.text.trim(),
          'arguments': Map<String, dynamic>.from(decoded),
        });
      } catch (_) {
        setState(
          () => _error = widget.arabic
              ? 'أدخل اسم أداة ووسائط JSON صحيحة للمثال الإيجابي.'
              : 'A positive example needs a tool name and valid JSON arguments.',
        );
        return;
      }
    }
    Navigator.pop(context, <String, dynamic>{
      'learning_schema_version': 1,
      'intent': intent,
      'dialect': _dialect,
      'label': _label,
      'question_ar': questionAr,
      'question_en': questionEn,
      'expected_steps': steps,
      'required_permissions': _split(_permissions.text),
      'preconditions': _split(_preconditions.text),
      'common_misunderstandings': _split(_misunderstandings.text),
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.arabic ? 'مثال تعلم تشغيلي' : 'Operational learning example',
    ),
    content: SizedBox(
      width: 560,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _field(_intent, widget.arabic ? 'النية' : 'Intent key'),
            DropdownButtonFormField<String>(
              initialValue: _dialect,
              decoration: InputDecoration(
                labelText: widget.arabic
                    ? 'اللهجة / اللغة'
                    : 'Dialect / language',
              ),
              items:
                  const [
                        'en',
                        'ar_msa',
                        'ar_egyptian',
                        'ar_saudi',
                        'ar_gulf',
                        'mixed',
                      ]
                      .map(
                        (value) =>
                            DropdownMenuItem(value: value, child: Text(value)),
                      )
                      .toList(growable: false),
              onChanged: (value) => setState(() => _dialect = value ?? 'mixed'),
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              initialValue: _label,
              decoration: InputDecoration(
                labelText: widget.arabic ? 'التصنيف' : 'Label',
              ),
              items: [
                DropdownMenuItem(
                  value: 'positive',
                  child: Text(widget.arabic ? 'إيجابي' : 'Positive'),
                ),
                DropdownMenuItem(
                  value: 'negative',
                  child: Text(widget.arabic ? 'سلبي' : 'Negative'),
                ),
                DropdownMenuItem(
                  value: 'clarify',
                  child: Text(
                    widget.arabic ? 'يحتاج توضيحًا' : 'Needs clarification',
                  ),
                ),
              ],
              onChanged: (value) =>
                  setState(() => _label = value ?? 'positive'),
            ),
            const SizedBox(height: AppSpacing.sm),
            _field(
              _questionAr,
              widget.arabic ? 'سؤال عربي' : 'Arabic question',
            ),
            _field(
              _questionEn,
              widget.arabic ? 'سؤال إنجليزي' : 'English question',
            ),
            if (_label == 'positive') ...[
              _field(
                _tool,
                widget.arabic ? 'اسم الأداة المتوقع' : 'Expected tool',
              ),
              _field(
                _arguments,
                widget.arabic
                    ? 'وسائط الأداة بصيغة JSON'
                    : 'Tool arguments as JSON',
                lines: 3,
              ),
            ],
            _field(
              _permissions,
              widget.arabic
                  ? 'الصلاحيات المطلوبة، مفصولة بفواصل'
                  : 'Required permissions, comma separated',
            ),
            _field(
              _preconditions,
              widget.arabic
                  ? 'الشروط المسبقة، مفصولة بفواصل'
                  : 'Preconditions, comma separated',
            ),
            _field(
              _misunderstandings,
              widget.arabic
                  ? 'الالتباسات الشائعة، مفصولة بفواصل'
                  : 'Common misunderstandings, comma separated',
            ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(widget.arabic ? 'إلغاء' : 'Cancel'),
      ),
      FilledButton(
        onPressed: _save,
        child: Text(widget.arabic ? 'حفظ مسودة' : 'Save draft'),
      ),
    ],
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.sm),
    child: TextField(
      controller: controller,
      minLines: lines,
      maxLines: lines == 1 ? 2 : lines,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    ),
  );
}
