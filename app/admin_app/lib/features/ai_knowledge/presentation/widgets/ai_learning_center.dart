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

class _LearningSchedulerLimitsDialog extends StatefulWidget {
  const _LearningSchedulerLimitsDialog({
    required this.arabic,
    required this.initialDatabaseMiB,
    required this.initialBatches,
  });

  final bool arabic;
  final int initialDatabaseMiB;
  final int initialBatches;

  @override
  State<_LearningSchedulerLimitsDialog> createState() =>
      _LearningSchedulerLimitsDialogState();
}

class _LearningSchedulerLimitsDialogState
    extends State<_LearningSchedulerLimitsDialog> {
  late final TextEditingController _databaseMiBController;
  late final TextEditingController _batchesController;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _databaseMiBController = TextEditingController(
      text: '${widget.initialDatabaseMiB}',
    );
    _batchesController = TextEditingController(
      text: '${widget.initialBatches}',
    );
  }

  @override
  void dispose() {
    _databaseMiBController.dispose();
    _batchesController.dispose();
    super.dispose();
  }

  void _save() {
    final databaseMiB = int.tryParse(_databaseMiBController.text.trim());
    final batches = int.tryParse(_batchesController.text.trim());
    if (databaseMiB == null ||
        databaseMiB < 100 ||
        databaseMiB > 1024 ||
        batches == null ||
        batches < 1 ||
        batches > 4) {
      setState(() {
        _validationError = widget.arabic
            ? 'أدخل حدودًا صحيحة ضمن النطاقات المعروضة.'
            : 'Enter values within the displayed ranges.';
      });
      return;
    }
    Navigator.pop(context, [databaseMiB, batches]);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.arabic ? 'حدود موارد التعلم' : 'Learning resource limits',
    ),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.arabic
              ? 'هذا حد لإيقاف التوليد عند الاقتراب من السعة، وليس مساحة تخزين مخصصة. راعِ حدود خطة قاعدة البيانات.'
              : 'This is a generation stop limit, not allocated storage. Keep it within your database plan limits.',
          style: TextStyle(
            color: AppColor.adminMuted,
            fontSize: AppFontSizes.size11,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: _databaseMiBController,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: widget.arabic
                ? 'حد حجم قاعدة البيانات (ميبي بايت)'
                : 'Database size limit (MiB)',
            helperText: widget.arabic ? 'من 100 إلى 1024' : '100 to 1024',
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: _batchesController,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: widget.arabic ? 'دفعات لكل تشغيل' : 'Batches per run',
            helperText: widget.arabic ? 'من 1 إلى 4' : '1 to 4',
          ),
        ),
        if (_validationError != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              _validationError!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(widget.arabic ? 'إلغاء' : 'Cancel'),
      ),
      FilledButton(
        onPressed: _save,
        child: Text(widget.arabic ? 'حفظ الحدود' : 'Save limits'),
      ),
    ],
  );
}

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
  Map<String, dynamic> _corpusStats = const {};
  Map<String, dynamic> _schedulerStatus = const {};
  List<Map<String, dynamic>> _corpusRows = const [];
  List<Map<String, dynamic>> _generationJobs = const [];
  final TextEditingController _corpusQuery = TextEditingController();
  String _corpusStatus = 'candidate';
  String? _corpusCursor;
  bool _corpusAvailable = false;
  bool _corpusLoading = false;
  bool _corpusHasMore = false;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _corpusError;

  bool get _arabic => AppLocale.instance.isArabic;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? AiKnowledgeTrainingRepository();
    _load();
  }

  @override
  void dispose() {
    _corpusQuery.dispose();
    super.dispose();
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
      await _loadCorpus();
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

  Future<void> _loadCorpus({bool append = false}) async {
    if (_corpusLoading) return;
    if (!widget.canManage) {
      if (mounted) setState(() => _corpusAvailable = false);
      return;
    }
    setState(() {
      _corpusLoading = true;
      _corpusError = null;
    });
    try {
      final afterId = append ? _corpusCursor : null;
      final results = await Future.wait<Object>([
        _repository.loadCorpusStats(),
        _repository.loadCorpusUtterances(
          afterId: afterId,
          status: _corpusStatus,
          query: _corpusQuery.text,
          limit: 50,
        ),
        _repository.loadGenerationJobs(limit: 50),
        _repository.loadSchedulerStatus(),
      ]);
      final rows = results[1] as List<Map<String, dynamic>>;
      if (!mounted) return;
      setState(() {
        _corpusAvailable = true;
        _corpusStats = results[0] as Map<String, dynamic>;
        _corpusRows = append ? [..._corpusRows, ...rows] : rows;
        _generationJobs = results[2] as List<Map<String, dynamic>>;
        _schedulerStatus = results[3] as Map<String, dynamic>;
        _corpusCursor = rows.isEmpty ? _corpusCursor : '${rows.last['id']}';
        _corpusHasMore = rows.length == 50;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _corpusAvailable = false;
          _corpusError = _arabic
              ? 'واجهات سجل التعلم غير متاحة في قاعدة البيانات الحالية. لم تُنشأ أي بيانات.'
              : 'Normalized corpus RPCs are unavailable in the current database. No records were created.';
        });
      }
    } finally {
      if (mounted) setState(() => _corpusLoading = false);
    }
  }

  Future<String?> _askForReason(String action) {
    var reasonText = '';
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          action == 'reject'
              ? (_arabic ? 'سبب الرفض' : 'Rejection reason')
              : (_arabic ? 'سبب الأرشفة' : 'Archive reason'),
        ),
        content: TextField(
          minLines: 2,
          maxLines: 4,
          onChanged: (value) => reasonText = value,
          decoration: InputDecoration(
            labelText: _arabic ? 'السبب مطلوب' : 'Reason is required',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(_arabic ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final reason = reasonText.trim();
              if (reason.isNotEmpty) Navigator.pop(context, reason);
            },
            child: Text(
              action == 'reject'
                  ? (_arabic ? 'رفض' : 'Reject')
                  : (_arabic ? 'أرشفة' : 'Archive'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _reviewCorpus(Map<String, dynamic> row, String action) async {
    final reason = action == 'reject' || action == 'archive'
        ? await _askForReason(action)
        : null;
    if (!mounted) return;
    if ((action == 'reject' || action == 'archive') && reason == null) return;
    setState(() => _busy = true);
    try {
      await _repository.reviewCorpusExamples(
        utteranceIds: ['${row['id']}'],
        action: action,
        reason: reason,
      );
      await _loadCorpus();
    } catch (_) {
      if (mounted) {
        setState(() {
          _corpusError = _arabic
              ? 'رفض الخادم انتقال السجل. تحقّق من صلاحية المراجع وتسلسل مراجعة السيناريو.'
              : 'The server rejected this transition. Check reviewer permission and scenario review state.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _controlJob(Map<String, dynamic> job, String action) async {
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      await _repository.controlGenerationJob(
        jobId: '${job['id']}',
        action: action,
      );
      await _loadCorpus();
    } catch (_) {
      if (mounted) {
        setState(() {
          _corpusError = _arabic
              ? 'تعذّر تحديث حالة مهمة التوليد.'
              : 'The generation job state could not be updated.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createAndRunGenerationJob() async {
    if (!mounted || _schedulerCapacityPaused) return;
    setState(() {
      _busy = true;
      _corpusError = null;
    });
    try {
      final jobId = await _repository.createCapabilityGenerationJob();
      await _repository.runCapabilityGenerationJob(jobId);
      await _loadCorpus();
    } catch (_) {
      if (mounted) {
        setState(() {
          _corpusError = _arabic
              ? 'تعذّر تشغيل عامل المرشحات. تحقّق من صلاحية settings.write وحالة وظيفة الخادم.'
              : 'Candidate worker could not run. Check settings.write and the server job state.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setSchedulerEnabled(bool enabled) async {
    if (!widget.canManage || !mounted) return;
    setState(() {
      _busy = true;
      _corpusError = null;
    });
    try {
      await _repository.setLearningSchedulerEnabled(enabled);
      await _loadCorpus();
    } catch (_) {
      if (mounted) {
        setState(() {
          _corpusError = _arabic
              ? 'تعذّر تحديث المجدول. تحقّق من إعدادات Supabase العامة وصلاحية settings.write.'
              : 'Scheduler settings could not be updated. Check public Supabase configuration and settings.write.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editSchedulerLimits() async {
    if (!widget.canManage || _busy || !mounted) return;
    final currentBytes =
        int.tryParse('${_schedulerStatus['max_database_bytes'] ?? ''}') ??
        450 * 1024 * 1024;
    final values = await showDialog<List<int>>(
      context: context,
      builder: (_) => _LearningSchedulerLimitsDialog(
        arabic: _arabic,
        initialDatabaseMiB: (currentBytes / (1024 * 1024)).round(),
        initialBatches:
            int.tryParse(
              '${_schedulerStatus['max_batches_per_dispatch'] ?? ''}',
            ) ??
            2,
      ),
    );
    if (!mounted || values == null) return;

    setState(() {
      _busy = true;
      _corpusError = null;
    });
    try {
      await _repository.setLearningSchedulerLimits(
        maxDatabaseBytes: values[0] * 1024 * 1024,
        maxBatchesPerDispatch: values[1],
      );
      await _loadCorpus();
    } catch (_) {
      if (mounted) {
        setState(() {
          _corpusError = _arabic
              ? 'تعذّر حفظ حدود الموارد. تحقّق من صلاحية settings.write.'
              : 'Resource limits could not be saved. Check settings.write.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _runGenerationJob(Map<String, dynamic> job) async {
    if (!mounted || _schedulerCapacityPaused) return;
    final status = '${job['status'] ?? ''}';
    final action = switch (status) {
      'paused' => 'resume',
      'failed' => 'retry',
      _ => null,
    };
    setState(() {
      _busy = true;
      _corpusError = null;
    });
    try {
      if (action != null) {
        await _repository.controlGenerationJob(
          jobId: '${job['id']}',
          action: action,
        );
      }
      await _repository.runCapabilityGenerationJob('${job['id']}');
      await _loadCorpus();
    } catch (_) {
      if (mounted) {
        setState(() {
          _corpusError = _arabic
              ? 'تعذّر استئناف الوظيفة؛ قد تكون مهلة العامل سارية أو تغيّرت حالة الوظيفة.'
              : 'The job could not resume. Its worker lease may still be active or its state may have changed.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showReviewHistory(Map<String, dynamic> row) async {
    try {
      final history = await _repository.loadCorpusReviewHistory(
        target: 'utterance',
        targetId: '${row['id']}',
        limit: 20,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(_arabic ? 'سجل المراجعة' : 'Review history'),
          content: SizedBox(
            width: AppDimensions.dialogPanelWidth,
            child: history.isEmpty
                ? Text(_arabic ? 'لا توجد أحداث مراجعة.' : 'No review events.')
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: history.length,
                    itemBuilder: (context, index) {
                      final event = history[index];
                      return ListTile(
                        title: Text(
                          '${event['action']}: ${event['from_status'] ?? '—'} → ${event['to_status']}',
                        ),
                        subtitle: Text(
                          '${event['actor_user_id']} · ${event['happened_at']}${event['reason'] == null ? '' : '\n${event['reason']}'}',
                        ),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(_arabic ? 'إغلاق' : 'Close'),
            ),
          ],
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _corpusError = _arabic
              ? 'تعذّر تحميل سجل المراجعة.'
              : 'Review history could not load.';
        });
      }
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
        const SizedBox(height: AppSpacing.md),
        _corpusSection(),
      ],
    );
  }

  Widget _corpusSection() => AdminSectionCard(
    title: _arabic ? 'سجل التعلم الموحّد' : 'Normalized learning corpus',
    subtitle: _arabic
        ? 'المرشحات لا تدخل سياق المساعد قبل مراجعة مستقلة. المجدول يعالج المهام المحفوظة على الخادم ضمن حدود التخزين.'
        : 'Candidates stay out of assistant context until independently reviewed. The server scheduler resumes saved jobs within configured storage limits.',
    trailing: TextButton(
      onPressed: _corpusLoading ? null : () => _loadCorpus(),
      child: Text(_arabic ? 'تحديث' : 'Refresh'),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.canManage)
          Text(
            _arabic
                ? 'تتطلب إدارة سجل التعلم صلاحية settings.write.'
                : 'Managing the learning corpus requires settings.write.',
          )
        else if (_corpusLoading && !_corpusAvailable)
          const Center(child: CircularProgressIndicator())
        else if (!_corpusAvailable)
          Text(
            _corpusError ??
                (_arabic
                    ? 'واجهات سجل التعلم غير متاحة.'
                    : 'Learning corpus RPCs are unavailable.'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          )
        else ...[
          if (_corpusError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(
                _corpusError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          _corpusMetrics(),
          const SizedBox(height: AppSpacing.md),
          _schedulerPanel(),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _corpusQuery,
                  onSubmitted: (_) => _loadCorpus(),
                  decoration: InputDecoration(
                    labelText: _arabic ? 'ابحث في السجل' : 'Search corpus',
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              SizedBox(
                width: AppDimensions.dialogFormWidth,
                child: DropdownButtonFormField<String>(
                  initialValue: _corpusStatus,
                  decoration: InputDecoration(
                    labelText: _arabic ? 'الحالة' : 'Status',
                    border: const OutlineInputBorder(),
                  ),
                  items:
                      const [
                            'candidate',
                            'validated',
                            'pending_review',
                            'approved',
                            'published',
                            'rejected',
                            'archived',
                          ]
                          .map(
                            (status) => DropdownMenuItem(
                              value: status,
                              child: Text(_statusLabel(status)),
                            ),
                          )
                          .toList(growable: false),
                  onChanged: _busy
                      ? null
                      : (status) {
                          if (status == null) return;
                          setState(() {
                            _corpusStatus = status;
                            _corpusCursor = null;
                          });
                          _loadCorpus();
                        },
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (_corpusRows.isEmpty)
            Text(
              _arabic
                  ? 'لا توجد سجلات محفوظة بهذه الحالة. ملف المرشحات المحلي لم يُستورد إلى قاعدة البيانات.'
                  : 'No stored rows match this status. The local candidate seed has not been imported into the database.',
              style: TextStyle(color: AppColor.adminMuted),
            )
          else
            for (final row in _corpusRows) ...[
              _corpusRow(row),
              const SizedBox(height: AppSpacing.sm),
            ],
          if (_corpusHasMore)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: _corpusLoading
                    ? null
                    : () => _loadCorpus(append: true),
                child: Text(_arabic ? 'تحميل المزيد' : 'Load more'),
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          _generationJobList(),
        ],
      ],
    ),
  );

  Widget _schedulerPanel() {
    final enabled = _schedulerStatus['enabled'] == true;
    final capacityPaused = _schedulerCapacityPaused;
    final databaseBytes = int.tryParse(
      '${_schedulerStatus['database_bytes'] ?? ''}',
    );
    final limitBytes = int.tryParse(
      '${_schedulerStatus['max_database_bytes'] ?? ''}',
    );
    final generatedLastHour = _schedulerStatus['generated_last_hour'] ?? 0;
    final storageText = databaseBytes == null || limitBytes == null
        ? (_arabic ? 'السعة غير متاحة' : 'Capacity unavailable')
        : '${_formatMiB(databaseBytes)} / ${_formatMiB(limitBytes)} MiB · ${_schedulerStatus['database_limit_percent'] ?? 0}%';
    final status = _schedulerStatus['suspended_reason'];
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: AppColor.adminCardBorder),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: SwitchListTile.adaptive(
              value: enabled,
              onChanged: widget.canManage && !_busy && !capacityPaused
                  ? _setSchedulerEnabled
                  : null,
              title: Text(
                _arabic
                    ? 'التعلم المستمر على الخادم'
                    : 'Continuous server learning',
              ),
              subtitle: Text(
                capacityPaused
                    ? (_arabic
                          ? 'توقف التعلم لأن حجم قاعدة البيانات بلغ الحد المضبوط. خفّض الاستخدام أو عدّل الحد قبل الاستئناف.'
                          : 'Learning paused because the database reached its configured size limit. Reduce usage or adjust the limit before resuming.')
                    : enabled
                    ? (_arabic
                          ? 'العامل يفحص الطابور كل دقيقة ويعالج حتى ${_schedulerStatus['max_batches_per_dispatch'] ?? 2} دفعات في كل تشغيل.'
                          : 'The worker checks the queue every minute and processes up to ${_schedulerStatus['max_batches_per_dispatch'] ?? 2} batches per run.')
                    : (_arabic
                          ? 'متوقف. لا يبدأ حتى تفعّله موظفة أو موظف بصلاحية settings.write.'
                          : 'Paused. Only a staff member with settings.write can enable it.'),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.xs,
              children: [
                Text(
                  '${_arabic ? 'حجم قاعدة البيانات' : 'Database footprint'}: $storageText',
                  style: TextStyle(
                    color: AppColor.adminMuted,
                    fontSize: AppFontSizes.size11,
                  ),
                ),
                Text(
                  '${_arabic ? 'مرشحات آخر ساعة' : 'Candidates last hour'}: $generatedLastHour',
                  style: TextStyle(
                    color: AppColor.adminMuted,
                    fontSize: AppFontSizes.size11,
                  ),
                ),
                if (widget.canManage)
                  TextButton.icon(
                    onPressed: _busy ? null : _editSchedulerLimits,
                    icon: const Icon(Icons.tune),
                    label: Text(
                      _arabic ? 'تعديل حدود الموارد' : 'Adjust resource limits',
                    ),
                  ),
                if (status != null)
                  Text(
                    '${_arabic ? 'تعليق تلقائي' : 'Auto-suspended'}: ${capacityPaused ? (_arabic ? 'بلغ حد حجم قاعدة البيانات' : 'database size limit reached') : status}',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: AppFontSizes.size11,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatMiB(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

  bool get _schedulerCapacityPaused =>
      _schedulerStatus['suspended_reason'] == 'database_size_limit';

  Widget _corpusMetrics() {
    final labels = <String, String>{
      'candidate': _arabic ? 'مرشحات' : 'Candidates',
      'pending_review': _arabic ? 'قيد المراجعة' : 'In review',
      'approved': _arabic ? 'معتمدة' : 'Approved',
      'published': _arabic ? 'منشورة' : 'Published',
      'unique_utterances': _arabic ? 'عبارات فريدة' : 'Unique utterances',
    };
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final entry in labels.entries)
          Container(
            width: 136,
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
                  '${_corpusStats[entry.key] ?? 0}',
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

  Widget _corpusRow(Map<String, dynamic> row) {
    final status = '${row['status'] ?? ''}';
    final action = switch (status) {
      'candidate' || 'validated' => 'submit',
      'pending_review' => 'approve',
      'approved' => 'publish',
      'published' => 'archive',
      _ => null,
    };
    final actionLabel = switch (action) {
      'submit' => _arabic ? 'إرسال للمراجعة' : 'Submit for review',
      'approve' => _arabic ? 'اعتماد' : 'Approve',
      'publish' => _arabic ? 'نشر' : 'Publish',
      'archive' => _arabic ? 'أرشفة' : 'Archive',
      _ => null,
    };
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: AppColor.adminCardBorder),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${_arabic ? row['utterance'] ?? row['question_ar'] : row['utterance'] ?? row['question_en'] ?? row['candidate_key']}',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${row['domain']} · ${row['source_tool']} · ${row['dialect']} · ${_statusLabel(status)}',
            style: TextStyle(
              color: AppColor.adminMuted,
              fontSize: AppFontSizes.size11,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              if (action != null && widget.canManage)
                TextButton(
                  onPressed: _busy ? null : () => _reviewCorpus(row, action),
                  child: Text(actionLabel!),
                ),
              if (status == 'pending_review' && widget.canManage)
                TextButton(
                  onPressed: _busy ? null : () => _reviewCorpus(row, 'reject'),
                  child: Text(_arabic ? 'رفض' : 'Reject'),
                ),
              TextButton(
                onPressed: _busy ? null : () => _showReviewHistory(row),
                child: Text(_arabic ? 'سجل المراجعة' : 'Audit history'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _generationJobList() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        _arabic ? 'مهام توليد المرشحات' : 'Candidate generation jobs',
        style: Theme.of(context).textTheme.titleSmall,
      ),
      const SizedBox(height: AppSpacing.xs),
      Text(
        _arabic
            ? 'العامل يعمل داخل Edge بصلاحية خادم، ويكتب مرشحات فقط. يستعيد المؤشر التقدم بعد انقطاع التنفيذ.'
            : 'The Edge worker uses server authority and writes candidates only. Its durable cursor preserves progress after interruption.',
        style: TextStyle(
          color: AppColor.adminMuted,
          fontSize: AppFontSizes.size11,
        ),
      ),
      if (_generationJobs.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Text(_arabic ? 'لا توجد مهام محفوظة.' : 'No stored jobs.'),
        )
      else
        for (final job in _generationJobs) _generationJob(job),
      const SizedBox(height: AppSpacing.sm),
      if (widget.canManage)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton.icon(
            onPressed: _busy || _schedulerCapacityPaused
                ? null
                : _createAndRunGenerationJob,
            icon: const Icon(Icons.auto_awesome_outlined),
            label: Text(
              _arabic
                  ? 'توليد مرشحات القدرات'
                  : 'Generate capability candidates',
            ),
          ),
        ),
    ],
  );

  Widget _generationJob(Map<String, dynamic> job) {
    final status = '${job['status'] ?? ''}';
    final availableActions = switch (status) {
      'running' => const ['pause', 'cancel'],
      'pending' => const ['cancel'],
      'paused' => const ['resume', 'cancel'],
      'failed' => const ['retry', 'cancel'],
      _ => const <String>[],
    };
    final actions = _schedulerCapacityPaused
        ? availableActions.where((action) => action == 'cancel').toList()
        : availableActions;
    final canRun =
        !_schedulerCapacityPaused &&
        ['pending', 'running', 'paused', 'failed'].contains(status);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text('${job['dataset_version']} · ${_statusLabel(status)}'),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${job['inserted_count'] ?? 0} / ${job['generated_count'] ?? 0} · ${job['last_error_code'] ?? ''}',
          ),
          if (_schedulerCapacityPaused)
            Text(
              _arabic
                  ? 'الدفعة الأخيرة لم تُحفظ بسبب حد السعة؛ الدفعات السابقة المحفوظة باقية. الاستئناف متاح بعد معالجة حد قاعدة البيانات.'
                  : 'The last batch was rolled back at the capacity limit; earlier committed batches remain. Resume after addressing the database limit.',
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontSize: AppFontSizes.size11,
              ),
            ),
        ],
      ),
      trailing: Wrap(
        spacing: AppSpacing.xs,
        children: [
          if (canRun)
            TextButton(
              onPressed: _busy ? null : () => _runGenerationJob(job),
              child: Text(_arabic ? 'تشغيل العامل' : 'Run worker'),
            ),
          for (final action in actions)
            TextButton(
              onPressed: _busy ? null : () => _controlJob(job, action),
              child: Text(_statusLabel(action)),
            ),
        ],
      ),
    );
  }

  String _statusLabel(String status) {
    if (!_arabic) return status.replaceAll('_', ' ');
    return switch (status) {
      'candidate' => 'مرشح',
      'validated' => 'تم التحقق',
      'pending_review' => 'قيد المراجعة',
      'approved' => 'معتمد',
      'published' => 'منشور',
      'rejected' => 'مرفوض',
      'archived' => 'مؤرشف',
      'pending' => 'بانتظار التنفيذ',
      'running' => 'قيد التنفيذ',
      'paused' => 'متوقف مؤقتًا',
      'completed' => 'مكتمل',
      'cancelled' => 'ملغى',
      'failed' => 'فشل',
      'submit' => 'إرسال',
      'approve' => 'اعتماد',
      'publish' => 'نشر',
      'archive' => 'أرشفة',
      'retry' => 'إعادة المحاولة',
      'pause' => 'إيقاف مؤقت',
      'resume' => 'استئناف',
      'cancel' => 'إلغاء',
      _ => status,
    };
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
  late final TextEditingController _steps;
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
    _intent = TextEditingController(text: '${source['intent'] ?? ''}');
    _questionAr = TextEditingController(text: '${source['question_ar'] ?? ''}');
    _questionEn = TextEditingController(text: '${source['question_en'] ?? ''}');
    _steps = TextEditingController(
      text: const JsonEncoder.withIndent('  ').convert(
        source['expected_steps'] is List ? source['expected_steps'] : const [],
      ),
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
    _steps.dispose();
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
    var steps = <Map<String, dynamic>>[];
    if (_label == 'positive') {
      try {
        final decoded = jsonDecode(_steps.text);
        if (decoded is! List || decoded.isEmpty || decoded.length > 6) {
          throw const FormatException();
        }
        steps = decoded
            .map((step) {
              if (step is! Map ||
                  step['tool'] is! String ||
                  (step['tool'] as String).trim().isEmpty ||
                  step['arguments'] is! Map) {
                throw const FormatException();
              }
              final dependencies = step['depends_on'];
              if (dependencies != null &&
                  (dependencies is! List ||
                      dependencies.any((value) => value is! String))) {
                throw const FormatException();
              }
              return <String, dynamic>{
                'tool': (step['tool'] as String).trim(),
                'arguments': Map<String, dynamic>.from(
                  step['arguments'] as Map,
                ),
                if (dependencies is List) 'depends_on': dependencies,
              };
            })
            .toList(growable: false);
      } catch (_) {
        setState(
          () => _error = widget.arabic
              ? 'أدخل تسلسل JSON صالحًا من خطوة إلى 6 خطوات وأضف depends_on عند وجود اعتماد.'
              : 'A positive example needs one to six JSON steps. Add depends_on for prerequisite tools.',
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
      width: AppDimensions.dialogPanelWidth,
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
                _steps,
                widget.arabic
                    ? 'تسلسل الأدوات والوسائط بصيغة JSON'
                    : 'Expected tool sequence and arguments as JSON',
                lines: 8,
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
