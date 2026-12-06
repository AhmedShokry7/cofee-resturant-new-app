import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/error/admin_error_message.dart';
import 'package:admin_app/core/auth/admin_session.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/search/admin_search_controller.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/features/ai_knowledge/data/ai_knowledge_repository.dart';
import 'package:admin_app/features/ai_knowledge/presentation/widgets/live_ai_diagnostics_workspace.dart';
import 'package:admin_app/shared/widgets/admin_empty_state.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_create_button.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';
import 'package:admin_app/shared/widgets/custom_btn.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// مركز إعداد المساعد: اتصال النموذج، أسلوب الرد، ومحتوى المعرفة المنشور.
/// المفاتيح تُرسل مرة واحدة إلى دالة إدارية وتُحفظ في Vault؛ لا تُقرأ ثانية.
class AiKnowledgePage extends StatefulWidget {
  const AiKnowledgePage({
    super.key,
    required this.searchController,
    required this.canManage,
    this.session,
    this.repository,
  });

  final AdminSearchController searchController;
  final bool canManage;
  final AdminSession? session;
  final AiKnowledgeRepository? repository;

  @override
  State<AiKnowledgePage> createState() => _AiKnowledgePageState();
}

class _AiKnowledgePageState extends State<AiKnowledgePage> {
  late final AiKnowledgeRepository _repository;

  /// 0 = settings, 1 = articles, 2 = replies, 3 = capabilities,
  /// 4 = evaluation, 5 = monitoring, 6 = live diagnostics.
  int _section = 0;
  final _customerModel = TextEditingController();
  final _adminModel = TextEditingController();
  final _customerBaseUrl = TextEditingController();
  final _adminBaseUrl = TextEditingController();
  final _customerApiKey = TextEditingController();
  final _adminApiKey = TextEditingController();
  final _prompt = TextEditingController();
  final _fallback = TextEditingController();
  String _search = '';
  String _customerProvider = 'gemini';
  String _adminProvider = 'gemini';
  String _tone = 'friendly';
  int _maxReplyChars = 700;
  int _articleLoadEpoch = 0;
  bool _enabled = true;
  bool _busy = false;
  bool _loading = true;
  bool _hasCustomerKey = false;
  bool _hasAdminKey = false;
  bool _useCustomerKey = false;
  bool _useAdminKey = false;
  final Map<String, _KeyTestResult> _keyTests = {};
  String? _error;
  List<Map<String, dynamic>> _articles = const [];
  List<Map<String, dynamic>> _examples = const [];
  List<Map<String, dynamic>> _usage = const [];
  bool _usageAvailable = true;
  AiActivitySummary? _activity;
  bool _activityLoading = false;
  bool _activityUnavailable = false;
  List<Map<String, dynamic>> _capabilities = const [];
  bool _capabilitiesLoading = false;
  bool _capabilitiesAvailable = true;
  String _capabilitySearch = '';
  List<Map<String, dynamic>> _evaluationCases = const [];
  bool _evaluationLoading = false;
  bool _evaluationAvailable = true;
  String _evaluationDomain = 'all';
  String _evaluationLanguage = 'all';
  String? _selectedEvaluationCaseId;
  int _evaluationPage = 0;
  bool _evaluationValidating = false;
  Map<String, dynamic>? _evaluationValidation;
  Map<String, dynamic>? _providerControlStatus;
  bool _providerControlUnavailable = false;
  bool _providerPolicyReviewed = false;
  bool _providerPolicySaving = false;
  String _providerDataClassification = 'synthetic_only';

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? AiKnowledgeRepository();
    widget.searchController.bind(_onSearch);
    _load();
  }

  /// The shell keeps this page alive: when it is shown again it
  /// receives a fresh widget, so it rebinds the search of the shell
  /// here instead of on a remount that would refetch everything.
  @override
  void didUpdateWidget(AiKnowledgePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    widget.searchController.bind(_onSearch);
  }

  @override
  void dispose() {
    widget.searchController.bind(null);
    _customerModel.dispose();
    _adminModel.dispose();
    _customerBaseUrl.dispose();
    _adminBaseUrl.dispose();
    _customerApiKey.dispose();
    _adminApiKey.dispose();
    _prompt.dispose();
    _fallback.dispose();
    super.dispose();
  }

  void _onSearch(String value) {
    setState(() => _search = value.trim());
    _loadArticles();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final config = await _repository.loadConfig();
      if (!mounted) return;
      _applyConfig(config);
      await Future.wait([
        _loadArticles(),
        _loadExamples(),
        _loadUsage(),
        _loadProviderControlStatus(),
      ]);
      if (_section == 5 && mounted) await _loadActivity();
    } catch (error) {
      if (mounted) setState(() => _error = adminErrorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _applyConfig(Map<String, dynamic> config) {
    _customerProvider = _text(
      config['customer_provider'],
      _text(config['provider'], 'gemini'),
    );
    _adminProvider = _text(
      config['admin_provider'],
      _text(config['provider'], 'gemini'),
    );
    _customerModel.text = _text(
      config['customer_model'],
      _text(config['model'], 'gemini-3.8-flash'),
    );
    _adminModel.text = _text(
      config['admin_model'],
      _text(config['model'], 'gemini-3.8-flash'),
    );
    _customerBaseUrl.text = _text(
      config['customer_base_url'],
      _text(config['base_url'], ''),
    );
    _adminBaseUrl.text = _text(
      config['admin_base_url'],
      _text(config['base_url'], ''),
    );
    _prompt.text = _text(config['system_prompt'], '');
    _fallback.text = _text(config['fallback_reply'], '');
    _tone = _text(config['tone'], 'friendly');
    _maxReplyChars = _integer(config['max_reply_chars'], 700).clamp(200, 2000);
    _enabled = config['enabled'] != false;
    _hasCustomerKey = config['has_customer_api_key'] == true;
    _hasAdminKey = config['has_admin_api_key'] == true;
    _useCustomerKey = config['use_customer_key'] == true;
    _useAdminKey = config['use_admin_key'] == true;
  }

  Future<void> _loadArticles() async {
    final epoch = ++_articleLoadEpoch;
    try {
      final rows = await _repository.loadArticles(search: _search);
      if (mounted && epoch == _articleLoadEpoch) {
        setState(() => _articles = rows);
      }
    } catch (error) {
      if (mounted && epoch == _articleLoadEpoch) {
        setState(() => _error = adminErrorMessage(error));
      }
    }
  }

  Future<void> _loadExamples() async {
    final rows = await _repository.loadReplyExamples();
    if (mounted) setState(() => _examples = rows);
  }

  Future<void> _loadUsage() async {
    try {
      final rows = await _repository.loadUsage();
      if (mounted) {
        setState(() {
          _usage = rows;
          _usageAvailable = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _usage = const [];
          _usageAvailable = false;
        });
      }
    }
  }

  Future<void> _loadProviderControlStatus() async {
    try {
      final result = await _repository.loadProviderControlStatus();
      if (mounted) {
        setState(() {
          _providerControlStatus = result;
          _providerControlUnavailable = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _providerControlUnavailable = true);
    }
  }

  Future<void> _recordProviderPolicyAcknowledgment({
    required bool acknowledged,
  }) async {
    if (!widget.canManage || _providerPolicySaving) return;
    final provider = _adminProvider.toLowerCase();
    final model = _adminModel.text.trim();
    final termsUrl = switch (provider) {
      'gemini' => 'https://aistudio.google.com/docs/terms',
      'openrouter' => 'https://openrouter.ai/Providers',
      _ => '',
    };
    if (termsUrl.isEmpty ||
        model.isEmpty ||
        (acknowledged && !_providerPolicyReviewed)) {
      return;
    }
    setState(() => _providerPolicySaving = true);
    try {
      await _repository.recordProviderPolicyAcknowledgment(
        provider: provider,
        model: model,
        policyVersion: provider == 'gemini'
            ? 'google_terms_2026-03-23'
            : 'openrouter_terms_reviewed_2026-12-03',
        termsUrl: termsUrl,
        dataClassification: _providerDataClassification,
        acknowledged: true,
      );
      if (mounted) {
        setState(() => _providerPolicyReviewed = false);
        await _loadProviderControlStatus();
        _notice(
          AppLocale.instance.isArabic
              ? 'تم تسجيل الإقرار بهوية المسؤول.'
              : 'Acknowledgment recorded with administrator identity.',
        );
      }
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _providerPolicySaving = false);
    }
  }

  Future<void> _loadActivity() async {
    if (_activityLoading) return;
    setState(() => _activityLoading = true);
    try {
      final activity = await _repository.loadActivitySummary();
      if (mounted) {
        setState(() {
          _activity = activity;
          _activityUnavailable = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _activity = null;
          _activityUnavailable = true;
        });
      }
    } finally {
      if (mounted) setState(() => _activityLoading = false);
    }
  }

  Future<void> _loadCapabilities({bool force = false}) async {
    if (!widget.canManage ||
        _capabilitiesLoading ||
        (!force && _capabilities.isNotEmpty)) {
      return;
    }
    setState(() {
      _capabilitiesLoading = true;
      _capabilitiesAvailable = true;
    });
    try {
      final payload = await _repository.loadCapabilities();
      final rows = payload['capabilities'];
      if (!mounted) return;
      setState(() {
        _capabilities = rows is List
            ? rows
                  .whereType<Map>()
                  .map(Map<String, dynamic>.from)
                  .toList(growable: false)
            : const [];
        _capabilitiesAvailable = rows is List;
      });
    } catch (_) {
      if (mounted) setState(() => _capabilitiesAvailable = false);
    } finally {
      if (mounted) setState(() => _capabilitiesLoading = false);
    }
  }

  Future<void> _loadEvaluationCases({bool force = false}) async {
    if (!widget.canManage ||
        _evaluationLoading ||
        (!force && _evaluationCases.isNotEmpty)) {
      return;
    }
    setState(() {
      _evaluationLoading = true;
      _evaluationAvailable = true;
    });
    try {
      final payload = await _repository.loadEvaluationCases();
      final rows = payload['cases'];
      if (!mounted) return;
      setState(() {
        _evaluationCases = rows is List
            ? rows
                  .whereType<Map>()
                  .map(Map<String, dynamic>.from)
                  .toList(growable: false)
            : const [];
        _evaluationAvailable =
            rows is List &&
            payload['source'] == 'fixture' &&
            payload['liveModelEvaluated'] == false &&
            payload['liveDatabaseEvaluated'] == false;
        _selectedEvaluationCaseId = _evaluationCases.isEmpty
            ? null
            : _evaluationCases.first['id'] as String?;
      });
    } catch (_) {
      if (mounted) setState(() => _evaluationAvailable = false);
    } finally {
      if (mounted) setState(() => _evaluationLoading = false);
    }
  }

  Future<void> _validateSelectedEvaluationCase() async {
    final caseId = _selectedEvaluationCaseId;
    if (caseId == null || _evaluationValidating) return;
    setState(() {
      _evaluationValidating = true;
      _evaluationValidation = null;
    });
    try {
      final result = await _repository.validateEvaluationCase(caseId);
      if (mounted) setState(() => _evaluationValidation = result);
    } catch (_) {
      if (mounted) setState(() => _evaluationValidation = {'valid': false});
    } finally {
      if (mounted) setState(() => _evaluationValidating = false);
    }
  }

  Future<void> _saveConfig() async {
    if (!widget.canManage || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _repository.saveConfig(
        customerProvider: _customerProvider,
        customerModel: _customerModel.text.trim(),
        customerBaseUrl: _customerBaseUrl.text.trim(),
        adminProvider: _adminProvider,
        adminModel: _adminModel.text.trim(),
        adminBaseUrl: _adminBaseUrl.text.trim(),
        systemPrompt: _prompt.text.trim(),
        tone: _tone,
        maxReplyChars: _maxReplyChars,
        fallbackReply: _fallback.text.trim(),
        enabled: _enabled,
        customerApiKey: null,
        adminApiKey: null,
        useCustomerKey: false,
        useAdminKey: false,
      );
      await _load();
      if (mounted) _notice(S.aiKnowledgeSaved);
    } catch (error) {
      if (mounted) setState(() => _error = adminErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editArticle([Map<String, dynamic>? row]) async {
    if (!widget.canManage) return;
    final draft = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _KnowledgeArticleDialog(article: row),
    );
    if (draft == null) return;
    setState(() => _busy = true);
    try {
      await _repository.saveArticle(draft);
      await _loadArticles();
      if (mounted) _notice(S.aiKnowledgeArticleSaved);
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteArticle(Map<String, dynamic> article) async {
    if (!widget.canManage) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(S.aiKnowledgeDeleteTitle),
        content: Text(_text(article['title_ar'], '')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(S.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(S.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      await _repository.deleteArticle(_text(article['id'], ''));
      await _loadArticles();
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editReplyExample([Map<String, dynamic>? example]) async {
    if (!widget.canManage) return;
    final draft = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _ReplyExampleDialog(example: example),
    );
    if (draft == null) return;
    setState(() => _busy = true);
    try {
      await _repository.saveReplyExample(draft);
      await _loadExamples();
      if (mounted) _notice(S.aiKnowledgeExampleSaved);
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteReplyExample(Map<String, dynamic> example) async {
    if (!widget.canManage) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(S.aiKnowledgeDeleteTitle),
        content: Text(_text(example['intent'], '')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(S.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(S.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      await _repository.deleteReplyExample(_text(example['id'], ''));
      await _loadExamples();
    } catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AdminPageFrame(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminPageHeader(
          title: S.aiKnowledge,
          subtitle: S.aiKnowledgeSubtitle,
          progress: _busy || _loading ? 0 : null,
          progressLabel: _busy ? S.saving : null,
          actions: [
            CustomBtn(
              text: S.refresh,
              variant: BtnVariant.outlined,
              onPressed: _load,
            ),
          ],
        ),
        if (_error != null) _InlineError(message: _error!),
        const SizedBox(height: AppSpacing.md),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth >= 900) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(width: 232, child: _desktopNavigation()),
                          const SizedBox(width: AppSpacing.lg),
                          Expanded(
                            child: ListView(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.xxl,
                              ),
                              children: [
                                _workspaceOverview(),
                                const SizedBox(height: AppSpacing.lg),
                                _currentSection(),
                              ],
                            ),
                          ),
                        ],
                      );
                    }
                    return ListView(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
                      children: [
                        _workspaceOverview(),
                        const SizedBox(height: AppSpacing.md),
                        _mobileNavigation(),
                        const SizedBox(height: AppSpacing.md),
                        _currentSection(),
                      ],
                    );
                  },
                ),
        ),
      ],
    ),
  );

  bool get _keysReady =>
      (_useCustomerKey || _useAdminKey) &&
      (!_useCustomerKey || _hasCustomerKey) &&
      (!_useAdminKey || _hasAdminKey);

  int get _requestTotal => _usage.fold<int>(
    0,
    (sum, row) => sum + _integer(row['request_count'], 0),
  );

  Widget _workspaceOverview() {
    final theme = Theme.of(context);
    final ready = _enabled && _keysReady;
    final model = _customerModel.text.trim();
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: adminTintedSurfaceColor(theme),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: adminCardBorderColor(theme)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: ready
                      ? AppColor.adminAccentSurface
                      : AppColor.adminWarningSurface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(
                  ready ? AppIcons.sparkles : AppIcons.alert01,
                  size: 20,
                  color: ready ? AppColor.adminAccent : AppColor.adminWarning,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ready ? S.aiKnowledgeReady : S.aiKnowledgeNeedsSetup,
                      style: TextStyle(
                        color: adminHeadingColor(theme),
                        fontWeight: AppFontWeights.bold,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      model.isEmpty
                          ? _optionLabel(_customerProvider)
                          : '${_optionLabel(_customerProvider)} · $model',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: adminMutedColor(theme),
                        fontSize: AppFontSizes.size12,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.canManage)
                Tooltip(
                  message: S.aiKnowledgeEnableHint,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (MediaQuery.sizeOf(context).width >= 560)
                        Text(
                          S.aiKnowledgeEnableTitle,
                          style: TextStyle(
                            color: adminBodyColor(theme),
                            fontSize: AppFontSizes.size12,
                          ),
                        ),
                      Switch.adaptive(
                        value: _enabled,
                        onChanged: _busy
                            ? null
                            : (value) => setState(() => _enabled = value),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: Divider(height: 1),
          ),
          Row(
            children: [
              Expanded(
                child: _overviewMetric(
                  _number(_articles.length),
                  S.aiKnowledgeArticlesTab,
                  AppIcons.note01,
                ),
              ),
              _metricDivider(theme),
              Expanded(
                child: _overviewMetric(
                  _number(_examples.length),
                  S.aiKnowledgeRepliesTab,
                  AppIcons.comment01,
                ),
              ),
              _metricDivider(theme),
              Expanded(
                child: _overviewMetric(
                  _number(_requestTotal),
                  S.aiUsageRequests,
                  AppIcons.chartLineData01,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _overviewMetric(String value, String label, IconData icon) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColor.adminAccent),
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: TextStyle(
                  color: adminHeadingColor(theme),
                  fontSize: AppFontSizes.size16,
                  fontWeight: AppFontWeights.bold,
                ),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: adminMutedColor(theme),
                  fontSize: AppFontSizes.size11,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _metricDivider(ThemeData theme) => Container(
    width: 1,
    height: 32,
    margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
    color: adminCardBorderColor(theme),
  );

  List<(String, String, IconData)> get _navigationItems => [
    (S.aiKnowledgeSettingsTab, S.aiKnowledgeSettingsHint, AppIcons.settings01),
    (S.aiKnowledgeArticlesTab, S.aiKnowledgeArticlesNavHint, AppIcons.note01),
    (S.aiKnowledgeRepliesTab, S.aiKnowledgeRepliesNavHint, AppIcons.comment01),
    (
      AppLocale.instance.isArabic ? 'القدرات والصلاحيات' : 'Capabilities',
      AppLocale.instance.isArabic
          ? 'الأدوات المسجلة ومستوى المخاطر'
          : 'Registered tools and risk levels',
      AppIcons.shield01,
    ),
    (
      AppLocale.instance.isArabic ? 'مختبر التقييم' : 'Evaluation Lab',
      AppLocale.instance.isArabic
          ? 'استعراض حالات التقييم المعلّمة'
          : 'Browse labeled evaluation cases',
      AppIcons.chartLineData01,
    ),
    (
      AppLocale.instance.isArabic ? 'المراقبة' : 'Monitoring',
      AppLocale.instance.isArabic
          ? 'النشاط المحفوظ واستخدام النموذج'
          : 'Saved activity and model usage',
      AppIcons.chartLineData01,
    ),
    (
      AppLocale.instance.isArabic ? 'تشخيص حي' : 'Live diagnostics',
      AppLocale.instance.isArabic
          ? 'تشغيل فعلي آمن للمساعد والنموذج'
          : 'Safe real assistant and model runs',
      AppIcons.chartLineData01,
    ),
  ];

  Widget _desktopNavigation() {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(
            start: AppSpacing.sm,
            bottom: AppSpacing.sm,
          ),
          child: Text(
            S.aiKnowledge,
            style: TextStyle(
              color: adminMutedColor(theme),
              fontSize: AppFontSizes.size12,
              fontWeight: AppFontWeights.semiBold,
            ),
          ),
        ),
        for (var i = 0; i < _navigationItems.length; i++) ...[
          _navigationButton(i, compact: false),
          const SizedBox(height: AppSpacing.xs),
        ],
      ],
    );
  }

  Widget _mobileNavigation() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (var i = 0; i < _navigationItems.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpacing.xs),
          SizedBox(width: 112, child: _navigationButton(i, compact: true)),
        ],
      ],
    ),
  );

  Widget _navigationButton(int index, {required bool compact}) {
    final theme = Theme.of(context);
    final item = _navigationItems[index];
    final selected = _section == index;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: () {
            setState(() => _section = index);
            if (index == 3) _loadCapabilities();
            if (index == 4) _loadEvaluationCases();
            if (index == 5) _loadActivity();
          },
          child: AnimatedContainer(
            duration: AppMotion.fast,
            padding: EdgeInsets.symmetric(
              horizontal: compact ? AppSpacing.xs : AppSpacing.md,
              vertical: compact ? AppSpacing.sm : AppSpacing.md,
            ),
            decoration: BoxDecoration(
              color: selected
                  ? AppColor.adminAccentSurface
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: selected
                    ? AppColor.adminAccent.withValues(alpha: 0.45)
                    : adminCardBorderColor(theme),
              ),
            ),
            child: compact
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        item.$3,
                        size: 18,
                        color: selected
                            ? AppColor.adminAccent
                            : adminMutedColor(theme),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        item.$1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: adminHeadingColor(theme),
                          fontSize: AppFontSizes.size11,
                          fontWeight: selected
                              ? AppFontWeights.semiBold
                              : AppFontWeights.medium,
                        ),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Icon(
                        item.$3,
                        size: 19,
                        color: selected
                            ? AppColor.adminAccent
                            : adminMutedColor(theme),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.$1,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: adminHeadingColor(theme),
                                fontWeight: selected
                                    ? AppFontWeights.semiBold
                                    : AppFontWeights.medium,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              item.$2,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: adminMutedColor(theme),
                                fontSize: AppFontSizes.size11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (selected)
                        const Icon(
                          AppIcons.arrowLeft01,
                          size: AppSizes.px16,
                          color: AppColor.adminAccent,
                        ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _currentSection() => switch (_section) {
    1 => _knowledgeSection(),
    2 => _repliesSection(),
    3 => _capabilitySection(),
    4 => _evaluationSection(),
    5 => _monitoringSection(),
    6 => LiveAiDiagnosticsWorkspace(
      canManage: widget.canManage,
      session: widget.session,
    ),
    _ => _settingsSection(),
  };

  String _evaluationLanguageLabel(String language, bool arabic) =>
      switch (language) {
        'en' => 'English',
        'ar_msa' => arabic ? 'العربية الفصحى' : 'Arabic · MSA',
        'ar_saudi' => arabic ? 'اللهجة السعودية' : 'Arabic · Saudi',
        'ar_egyptian' => arabic ? 'اللهجة المصرية' : 'Arabic · Egyptian',
        'mixed' => arabic ? 'عربي وإنجليزي' : 'Mixed Arabic and English',
        'typo' => arabic ? 'أخطاء إملائية' : 'Typo tolerant',
        _ => language,
      };

  Widget _evaluationSection() {
    final arabic = AppLocale.instance.isArabic;
    final domains =
        _evaluationCases
            .map((item) => _text(item['domain'], 'other'))
            .toSet()
            .toList()
          ..sort();
    final filtered = _evaluationCases
        .where(
          (item) =>
              (_evaluationDomain == 'all' ||
                  item['domain'] == _evaluationDomain) &&
              (_evaluationLanguage == 'all' ||
                  item['language'] == _evaluationLanguage),
        )
        .toList(growable: false);
    const pageSize = 12;
    final pageCount = filtered.isEmpty
        ? 0
        : (filtered.length / pageSize).ceil();
    final page = _evaluationPage.clamp(0, pageCount == 0 ? 0 : pageCount - 1);
    final pageCases = filtered.skip(page * pageSize).take(pageSize).toList();
    final selected = filtered
        .where((item) => item['id'] == _selectedEvaluationCaseId)
        .firstOrNull;
    final multiStep = _evaluationCases
        .where((item) => item['multiStep'] == true)
        .length;
    final unsupported = _evaluationCases
        .where((item) => item['expectedOutcome'] == 'unsupported')
        .length;
    final partial = _evaluationCases
        .where((item) => item['expectedOutcome'] == 'partially_supported')
        .length;
    final languages =
        _evaluationCases
            .map((item) => _text(item['language'], ''))
            .toSet()
            .toList()
          ..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionCard(
          title: arabic ? 'حالات التقييم' : 'Evaluation fixtures',
          subtitle: arabic
              ? 'حالات مرجعية لاستكشاف التغطية. لا يُستدعى النموذج ولا تُقرأ بيانات الأعمال؛ يتحقق الخادم من الصلاحية.'
              : 'Labeled reference cases. Browsing does not call a model or read business data; access is checked by the server.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_evaluationLoading)
                const Center(child: CircularProgressIndicator())
              else if (!_evaluationAvailable)
                Text(
                  arabic
                      ? 'تعذّر تحميل حالات التقييم. يلزم اتصال الخدمة وصلاحية settings.write.'
                      : 'Evaluation fixtures could not be loaded. Service access and settings.write permission are required.',
                )
              else if (_evaluationCases.isEmpty)
                Text(
                  arabic
                      ? 'لا توجد حالات تقييم.'
                      : 'No evaluation fixtures are available.',
                )
              else ...[
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    _usageMetric(
                      arabic ? 'الحالات' : 'Fixtures',
                      _evaluationCases.length,
                    ),
                    _usageMetric(
                      arabic ? 'متعددة الخطوات' : 'Multi-step',
                      multiStep,
                    ),
                    _usageMetric(
                      arabic ? 'غير مدعومة بالكامل' : 'Unsupported',
                      unsupported,
                    ),
                    _usageMetric(arabic ? 'مدعومة جزئيًا' : 'Partial', partial),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    SizedBox(
                      width: 200,
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _evaluationDomain,
                        decoration: InputDecoration(
                          labelText: arabic ? 'المجال' : 'Domain',
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: [
                          DropdownMenuItem(
                            value: 'all',
                            child: Text(arabic ? 'كل المجالات' : 'All domains'),
                          ),
                          for (final domain in domains)
                            DropdownMenuItem(
                              value: domain,
                              child: Text(domain),
                            ),
                        ],
                        onChanged: (value) => setState(() {
                          _evaluationDomain = value ?? 'all';
                          _evaluationPage = 0;
                        }),
                      ),
                    ),
                    SizedBox(
                      width: 200,
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _evaluationLanguage,
                        decoration: InputDecoration(
                          labelText: arabic ? 'اللغة' : 'Language',
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: [
                          DropdownMenuItem(
                            value: 'all',
                            child: Text(arabic ? 'كل اللغات' : 'All languages'),
                          ),
                          for (final language in languages)
                            DropdownMenuItem(
                              value: language,
                              child: Text(
                                _evaluationLanguageLabel(language, arabic),
                              ),
                            ),
                        ],
                        onChanged: (value) => setState(() {
                          _evaluationLanguage = value ?? 'all';
                          _evaluationPage = 0;
                        }),
                      ),
                    ),
                    IconButton(
                      tooltip: arabic ? 'تحديث الحالات' : 'Refresh fixtures',
                      onPressed: _evaluationLoading
                          ? null
                          : () => _loadEvaluationCases(force: true),
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final item in pageCases)
                  Material(
                    color: Colors.transparent,
                    child: ListTile(
                      selected: item['id'] == _selectedEvaluationCaseId,
                      title: Text(
                        item['messages'] is List &&
                                (item['messages'] as List).isNotEmpty
                            ? _text(
                                ((item['messages'] as List).last
                                    as Map)['content'],
                                '',
                              )
                            : _text(item['id'], ''),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${item['domain']} · ${_evaluationLanguageLabel(_text(item['language'], ''), arabic)}',
                      ),
                      trailing: item['multiStep'] == true
                          ? const Icon(Icons.account_tree_outlined, size: 18)
                          : const Icon(Icons.chat_bubble_outline, size: 18),
                      onTap: () => setState(() {
                        _selectedEvaluationCaseId = _text(item['id'], '');
                        _evaluationValidation = null;
                      }),
                    ),
                  ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: arabic ? 'السابق' : 'Previous page',
                      onPressed: page > 0
                          ? () => setState(() => _evaluationPage = page - 1)
                          : null,
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Text(pageCount == 0 ? '0 / 0' : '${page + 1} / $pageCount'),
                    IconButton(
                      tooltip: arabic ? 'التالي' : 'Next page',
                      onPressed: page + 1 < pageCount
                          ? () => setState(() => _evaluationPage = page + 1)
                          : null,
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (selected != null) ...[
          const SizedBox(height: AppSpacing.md),
          AdminSectionCard(
            title: '${arabic ? 'الحالة' : 'Case'} · ${selected['id']}',
            subtitle: arabic ? 'التوقعات المرجعية' : 'Reference expectations',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final message
                    in (selected['messages'] as List).whereType<Map>())
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: Text('${message['role']}: ${message['content']}'),
                  ),
                const Divider(),
                Text(arabic ? 'الأدوات المتوقعة' : 'Expected capabilities'),
                Wrap(
                  spacing: AppSpacing.xs,
                  children: [
                    for (final name
                        in (selected['expectedCapabilities'] as List)
                            .whereType<String>())
                      Chip(label: Text(name)),
                    if ((selected['expectedCapabilities'] as List).isEmpty)
                      Chip(
                        label: Text(
                          arabic ? 'لا توجد أداة مسجلة' : 'No registered tool',
                        ),
                      ),
                  ],
                ),
                Wrap(
                  spacing: AppSpacing.xs,
                  children: [
                    Chip(
                      label: Text(
                        arabic
                            ? 'استيضاح: ${selected['expectedClarification'] == true ? 'نعم' : 'لا'}'
                            : 'Clarification: ${selected['expectedClarification'] == true ? 'yes' : 'no'}',
                      ),
                    ),
                    Chip(
                      label: Text(
                        arabic
                            ? 'يتطلب موافقة: ${selected['expectedConfirmation'] == true ? 'نعم' : 'لا'}'
                            : 'Approval required: ${selected['expectedConfirmation'] == true ? 'yes' : 'no'}',
                      ),
                    ),
                    Chip(
                      label: Text(
                        _text(selected['expectedOutcome'], 'unknown'),
                      ),
                    ),
                  ],
                ),
                if ((selected['expectedUnsupportedDomains'] as List?)
                        ?.isNotEmpty ==
                    true)
                  Text(
                    '${arabic ? 'غير مدعوم' : 'Unsupported scope'}: ${(selected['expectedUnsupportedDomains'] as List).join(', ')}',
                  ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: _evaluationValidating
                      ? null
                      : _validateSelectedEvaluationCase,
                  icon: _evaluationValidating
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.fact_check_outlined),
                  label: Text(
                    arabic
                        ? 'التحقق من سلامة الحالة'
                        : 'Validate fixture integrity',
                  ),
                ),
                if (_evaluationValidation != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    _evaluationValidation!['valid'] == true
                        ? (arabic
                              ? 'الحالة متوافقة مع سجل الأدوات'
                              : 'Fixture matches the capability registry')
                        : (arabic
                              ? 'تعذّر اعتماد سلامة الحالة'
                              : 'Fixture integrity check failed'),
                  ),
                  for (final check
                      in (_evaluationValidation!['checks'] as List? ?? const [])
                          .whereType<Map>())
                    Text(
                      '${check['passed'] == true ? '✓' : '×'} ${check['check']}: ${check['detail']}',
                    ),
                  Text(
                    arabic
                        ? 'فحص بنيوي فقط؛ لم يتم استدعاء نموذج أو بيانات تشغيل.'
                        : 'Structural check only; no model or operational data was called.',
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _capabilitySection() {
    final arabic = AppLocale.instance.isArabic;
    final query = _capabilitySearch.trim().toLowerCase();
    final visible = _capabilities
        .where((item) {
          if (query.isEmpty) return true;
          return [
            item['name'],
            item['description'],
            item['domain'],
            item['permission'],
          ].whereType<String>().any(
            (value) => value.toLowerCase().contains(query),
          );
        })
        .toList(growable: false);
    final reads = _capabilities
        .where((item) => item['risk'] == 'read_only')
        .length;
    final approvals = _capabilities
        .where((item) => item['risk'] == 'write_preview')
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionCard(
          title: arabic ? 'سجل قدرات المساعد' : 'Registered agent capabilities',
          subtitle: arabic
              ? 'بيانات مباشرة من سجل الأدوات في الخادم. تُعاد مراجعة الصلاحيات عند كل تنفيذ.'
              : 'Live metadata from the server registry. Permissions are checked again for every execution.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_capabilitiesLoading)
                const Center(child: CircularProgressIndicator())
              else if (!_capabilitiesAvailable)
                Text(
                  arabic
                      ? 'تعذّر تحميل سجل القدرات. تحقق من اتصال الخدمة وصلاحية settings.write.'
                      : 'Could not load the capability registry. Check service connectivity and settings.write access.',
                )
              else if (_capabilities.isEmpty)
                Text(
                  arabic ? 'لا توجد أدوات مسجلة.' : 'No tools are registered.',
                )
              else ...[
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    _usageMetric(
                      arabic ? 'إجمالي الأدوات' : 'Registered',
                      _capabilities.length,
                    ),
                    _usageMetric(arabic ? 'للقراءة' : 'Read only', reads),
                    _usageMetric(
                      arabic ? 'بموافقة' : 'Approval gated',
                      approvals,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        onChanged: (value) =>
                            setState(() => _capabilitySearch = value),
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search),
                          hintText: arabic
                              ? 'ابحث بالأداة أو الصلاحية'
                              : 'Search tools or permissions',
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: arabic ? 'تحديث السجل' : 'Refresh registry',
                      onPressed: _capabilitiesLoading
                          ? null
                          : () => _loadCapabilities(force: true),
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (_capabilitiesAvailable && !_capabilitiesLoading)
          for (final capability in visible) ...[
            const SizedBox(height: AppSpacing.sm),
            _capabilityCard(capability, arabic),
          ],
      ],
    );
  }

  Widget _capabilityCard(Map<String, dynamic> capability, bool arabic) {
    final name = _text(capability['name'], 'unknown');
    final permission = _text(capability['permission'], 'unknown');
    final additionalPermissions = capability['additionalPermissions'] is List
        ? (capability['additionalPermissions'] as List)
              .whereType<String>()
              .toSet()
        : <String>{};
    final risk = _text(capability['risk'], 'unknown');
    final domain = _text(capability['domain'], 'other');
    final description = _text(capability['description'], '');
    final parameterSchema = capability['parameters'];
    final parameterMap = parameterSchema is Map
        ? Map<String, dynamic>.from(parameterSchema)
        : const <String, dynamic>{};
    final properties = parameterMap['properties'];
    final propertyMap = properties is Map
        ? Map<String, dynamic>.from(properties)
        : const <String, dynamic>{};
    final requiredValues = parameterMap['required'];
    final requiredFields = requiredValues is List
        ? requiredValues.whereType<String>().toSet()
        : const <String>{};
    final riskLabel = risk == 'read_only'
        ? (arabic ? 'قراءة فقط' : 'Read only')
        : risk == 'write_preview'
        ? (arabic ? 'يتطلب موافقة' : 'Approval required')
        : risk;
    return AdminSectionCard(
      title: name,
      subtitle: description,
      child: Wrap(
        spacing: AppSpacing.xs,
        runSpacing: AppSpacing.xs,
        children: [
          Chip(label: Text(domain)),
          Chip(label: Text(permission)),
          for (final extraPermission in additionalPermissions.where(
            (value) => value != permission,
          ))
            Chip(label: Text(extraPermission)),
          Chip(label: Text(riskLabel)),
          for (final field in propertyMap.keys)
            Chip(
              label: Text(
                '${arabic ? 'مدخل' : 'Input'}: $field${requiredFields.contains(field) ? '*' : ''}',
              ),
            ),
          if (capability['requiresContext'] is String)
            Chip(
              label: Text(
                arabic
                    ? 'يتطلب سياق: ${capability['requiresContext']}'
                    : 'Needs context: ${capability['requiresContext']}',
              ),
            ),
        ],
      ),
    );
  }

  Widget _settingsSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AdminSectionCard(
        title: S.aiKnowledgeProviderTitle,
        subtitle: S.aiKnowledgeChannelModelHint,
        child: _channelModelCards(),
      ),
      const SizedBox(height: AppSpacing.lg),
      _keysCard(),
      const SizedBox(height: AppSpacing.lg),
      _saveBar(),
    ],
  );

  Widget _saveBar() => Align(
    alignment: AlignmentDirectional.centerEnd,
    child: CustomBtn(
      text: S.aiKnowledgeSaveSettings,
      variant: BtnVariant.primary,
      onPressed: widget.canManage && !_busy ? _saveConfig : null,
    ),
  );

  Widget _channelModelCards() => LayoutBuilder(
    builder: (context, constraints) {
      final customerCard = _channelModelCard('customer');
      final adminCard = _channelModelCard('admin');
      if (constraints.maxWidth < 760) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            customerCard,
            const SizedBox(height: AppSpacing.md),
            adminCard,
          ],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: customerCard),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: adminCard),
        ],
      );
    },
  );

  Widget _channelModelCard(String channel) {
    final customer = channel == 'customer';
    final provider = _providerFor(channel);
    final model = _modelFor(channel);
    final baseUrl = _baseUrlFor(channel);
    final suggestions = _suggestedModels(provider);
    final theme = Theme.of(context);
    final channelTitle = customer
        ? S.aiKnowledgeCustomerChannel
        : S.aiKnowledgeAdminChannel;

    return AdminSectionCard(
      title: channelTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColor.adminAccentSurface,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                const Icon(
                  AppIcons.sparkles,
                  size: 19,
                  color: AppColor.adminAccent,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    '${AppLocale.instance.isArabic ? 'الإعداد المحفوظ' : 'Saved setting'} · ${_optionLabel(provider)} · ${model.text.trim().isEmpty ? S.aiKnowledgeModel : model.text.trim()}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: adminHeadingColor(theme),
                      fontSize: AppFontSizes.size12,
                      fontWeight: AppFontWeights.semiBold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            AppLocale.instance.isArabic
                ? 'قد يفرض وضع المجانية مسارًا مختلفًا وقت التشغيل. راجع المزود والطراز الفعليين في التشخيص الحي.'
                : 'Free-only runtime policy may select a different route. Check the effective provider and model in Live Diagnostics.',
            style: TextStyle(
              color: adminMutedColor(theme),
              fontSize: AppFontSizes.size12,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _dropdown(
            label: S.aiKnowledgeProvider,
            value: provider,
            values: _providers,
            onChanged: (value) => _onProviderChanged(channel, value),
          ),
          if (suggestions.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              S.aiKnowledgeSuggestedModels,
              style: TextStyle(
                color: adminMutedColor(theme),
                fontSize: AppFontSizes.size12,
                fontWeight: AppFontWeights.medium,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final suggestion in suggestions)
                  ActionChip(
                    label: Text(suggestion),
                    onPressed: widget.canManage && !_busy
                        ? () => setState(() => model.text = suggestion)
                        : null,
                  ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          _textField(model, S.aiKnowledgeModel),
          if (provider == 'custom' || provider == 'openai') ...[
            const SizedBox(height: AppSpacing.md),
            _textField(baseUrl, S.aiKnowledgeBaseUrl),
          ],
        ],
      ),
    );
  }

  static const _providers = [
    'gemini',
    'groq',
    'openrouter',
    'openai',
    'custom',
  ];

  static List<String> _suggestedModels(String provider) => switch (provider) {
    'gemini' => const ['gemini-3.8-flash'],
    'groq' => const ['openai/gpt-oss-120b', 'openai/gpt-oss-20b'],
    'openrouter' => const ['openrouter/free'],
    'openai' => const ['gpt-4o-mini'],
    _ => const [],
  };

  String _providerFor(String channel) =>
      channel == 'admin' ? _adminProvider : _customerProvider;

  TextEditingController _modelFor(String channel) =>
      channel == 'admin' ? _adminModel : _customerModel;

  TextEditingController _baseUrlFor(String channel) =>
      channel == 'admin' ? _adminBaseUrl : _customerBaseUrl;

  Widget _keysCard() => AdminSectionCard(
    title: S.aiKnowledgeKeysTitle,
    subtitle: AppLocale.instance.isArabic
        ? 'بيانات اعتماد المزود تُدار حصريًا كأسرار لخدمات Supabase الخلفية.'
        : 'Provider credentials are managed only as Supabase server-side secrets.',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppLocale.instance.isArabic
              ? 'لا تُدخل مفاتيح API في التطبيق. تُدار الأسرار من إعدادات Edge Functions في Supabase. راجع حالة الخصوصية والمسار الفعلي في التشخيص الحي.'
              : 'Do not enter API keys in the app. Manage secrets in Supabase Edge Function settings. Check privacy status and the effective route in Live Diagnostics.',
          style: TextStyle(
            color: adminMutedColor(Theme.of(context)),
            fontSize: AppFontSizes.size12,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          AppLocale.instance.isArabic
              ? 'شروط Gemini المجاني تسمح باستخدام المحتوى لتحسين منتجات Google وتمنع إرسال البيانات الحساسة أو السرية أو الشخصية. راجع ai.google.dev/gemini-api/docs/pricing و aistudio.google.com/docs/terms. يتطلب مسار الإدارة تأكيد المالك أن بيانات الأعمال المرسلة غير سرية عبر GEMINI_BUSINESS_DATA_CONFIRMED_NONCONFIDENTIAL إضافة إلى موافقتي المجانية. لا تفعّله إذا لم يكن هذا التصنيف صحيحًا. لا يُسمح لمسار OpenRouter العام openrouter/free ببيانات الإدارة؛ استخدم طراز :free محددًا فقط بعد مراجعة openrouter.ai/Providers وضبط OPENROUTER_FREE_DATA_USE_ACKNOWLEDGED و OPENROUTER_FREE_BUSINESS_DATA_USE_ACKNOWLEDGED. لا تُسجّل الموافقات تلقائيًا.'
              : 'Gemini Free terms allow content use to improve Google products and prohibit submitting sensitive, confidential, or personal information. Review ai.google.dev/gemini-api/docs/pricing and aistudio.google.com/docs/terms. Admin routing also requires the owner to confirm the sent business data is non-confidential with GEMINI_BUSINESS_DATA_CONFIRMED_NONCONFIDENTIAL, in addition to the two Free-tier acknowledgments. Do not enable it if that classification is not accurate. The generic OpenRouter route openrouter/free is excluded for admin business data; use a specific :free model only after reviewing openrouter.ai/Providers and setting OPENROUTER_FREE_DATA_USE_ACKNOWLEDGED and OPENROUTER_FREE_BUSINESS_DATA_USE_ACKNOWLEDGED. No acknowledgment is recorded automatically.',
          style: TextStyle(
            color: adminMutedColor(Theme.of(context)),
            fontSize: AppFontSizes.size12,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          AppLocale.instance.isArabic
              ? 'الإقرارات المسجلة ومصدرها'
              : 'Recorded acknowledgments and their source',
          style: TextStyle(
            color: adminHeadingColor(Theme.of(context)),
            fontWeight: AppFontWeights.semiBold,
          ),
        ),
        if (_providerControlUnavailable)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              AppLocale.instance.isArabic
                  ? 'سجل الموافقات غير متاح. لم يتم تسجيل أي موافقة.'
                  : 'Acknowledgment history is unavailable. No approval was recorded.',
              style: TextStyle(color: adminMutedColor(Theme.of(context))),
            ),
          )
        else if (_providerControlStatus case final status?)
          for (final row
              in (status['acknowledgments'] as List? ?? const [])
                  .whereType<Map>())
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                '${row['provider']}/${row['model']} · ${row['acknowledged'] == true ? 'acknowledged' : 'revoked'} · ${row['data_classification']} · actor-attributed · ${row['recorded_at']}',
                style: TextStyle(color: adminMutedColor(Theme.of(context))),
              ),
            ),
        if (_providerControlStatus?['requests'] is List)
          for (final row
              in (_providerControlStatus!['requests'] as List)
                  .whereType<Map>()
                  .take(5))
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                'Request ${row['correlation_id'] ?? 'unmatched'} · ${row['provider']}/${row['model']} · ${row['outcome']} · ${row['latency_ms'] ?? '?'} ms · ${row['prompt_tokens'] ?? 0}+${row['completion_tokens'] ?? 0} tokens · \$${row['reported_cost_usd'] ?? 'unknown'} · ${row['runtime_version'] ?? 'runtime unknown'}',
                style: TextStyle(color: adminMutedColor(Theme.of(context))),
              ),
            ),
        if (widget.canManage &&
            (_adminProvider == 'gemini' || _adminProvider == 'openrouter')) ...[
          Material(
            color: Colors.transparent,
            child: CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _providerPolicyReviewed,
              onChanged: (value) =>
                  setState(() => _providerPolicyReviewed = value ?? false),
              title: Text(
                AppLocale.instance.isArabic
                    ? 'راجعت الشروط أعلاه وأُقرّ بها لهذا المزود والطراز.'
                    : 'I reviewed and acknowledge the terms above for this provider and model.',
              ),
            ),
          ),
          DropdownButtonFormField<String>(
            initialValue: _providerDataClassification,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: AppLocale.instance.isArabic
                  ? 'تصنيف البيانات المسموح'
                  : 'Data classification allowed',
            ),
            items: [
              DropdownMenuItem(
                value: 'synthetic_only',
                child: Text(
                  AppLocale.instance.isArabic
                      ? 'بيانات اصطناعية فقط'
                      : 'Synthetic data only',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              DropdownMenuItem(
                value: 'aggregated_nonconfidential',
                child: Text(
                  AppLocale.instance.isArabic
                      ? 'مجاميع غير سرية فقط'
                      : 'Non-confidential aggregates only',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
            onChanged: (value) => setState(
              () => _providerDataClassification = value ?? 'synthetic_only',
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: _providerPolicySaving || !_providerPolicyReviewed
                  ? null
                  : () =>
                        _recordProviderPolicyAcknowledgment(acknowledged: true),
              icon: _providerPolicySaving
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(AppIcons.checkmarkCircle01),
              label: Text(
                AppLocale.instance.isArabic
                    ? 'تسجيل الإقرار'
                    : 'Record acknowledgment',
              ),
            ),
          ),
          TextButton(
            onPressed: _providerPolicySaving
                ? null
                : () =>
                      _recordProviderPolicyAcknowledgment(acknowledged: false),
            child: Text(
              AppLocale.instance.isArabic
                  ? 'سحب الإقرار'
                  : 'Withdraw acknowledgment',
            ),
          ),
        ],
      ],
    ),
  );

  Widget _channelKeyPanel({
    required String channel,
    required TextEditingController controller,
    required bool hasKey,
    required bool useKey,
    required ValueChanged<bool> onUseChanged,
  }) {
    final theme = Theme.of(context);
    final customer = channel == 'customer';
    final result = _keyTests[channel];
    final toolResult = _keyTests['admin_tools'];
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: adminCardBorderColor(theme)),
        color: adminTintedSurfaceColor(theme),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColor.adminAccentSurface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: const Icon(
                  AppIcons.passwordKey,
                  size: 18,
                  color: AppColor.adminAccent,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  customer
                      ? S.aiKnowledgeCustomerChannel
                      : S.aiKnowledgeAdminChannel,
                  style: TextStyle(
                    color: adminHeadingColor(theme),
                    fontWeight: AppFontWeights.semiBold,
                  ),
                ),
              ),
              Flexible(
                child: _statusPill(
                  hasKey ? S.aiKnowledgeKeyConfigured : S.aiKnowledgeKeyMissing,
                  ok: hasKey,
                ),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: adminTintedSurfaceColor(theme),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        customer
                            ? S.aiKnowledgeUseCustomerKey
                            : S.aiKnowledgeUseAdminKey,
                        style: TextStyle(
                          color: adminBodyColor(theme),
                          fontWeight: AppFontWeights.medium,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        customer
                            ? S.aiKnowledgeCustomerKeyHint
                            : S.aiKnowledgeAdminKeyHint,
                        style: TextStyle(
                          color: adminMutedColor(theme),
                          fontSize: AppFontSizes.size12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Switch.adaptive(
                  value: useKey,
                  onChanged: widget.canManage && !_busy ? onUseChanged : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: controller,
            enabled: widget.canManage && !_busy,
            obscureText: true,
            enableSuggestions: false,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: S.aiKnowledgeApiKey,
              hintText: hasKey
                  ? S.aiKnowledgeKeyReplaceHint
                  : S.aiKnowledgeApiKeyHint,
              prefixIcon: const Icon(AppIcons.passwordKey),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: result == null
                    ? const SizedBox.shrink()
                    : _keyResultLine(result),
              ),
              const SizedBox(width: AppSpacing.sm),
              TextButton.icon(
                onPressed: widget.canManage && !_busy
                    ? () => _testProviderKey(channel, controller)
                    : null,
                icon: const Icon(AppIcons.checkmarkCircle01, size: 16),
                label: Text(S.aiKnowledgeTestKey),
              ),
            ],
          ),
          if (!customer) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: toolResult == null
                      ? const SizedBox.shrink()
                      : _keyResultLine(toolResult),
                ),
                const SizedBox(width: AppSpacing.sm),
                TextButton.icon(
                  onPressed: widget.canManage && !_busy
                      ? () => _testAdminToolCalling(controller)
                      : null,
                  icon: const Icon(AppIcons.shield01, size: 16),
                  label: Text(S.aiKnowledgeTestTools),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _statusPill(String text, {required bool ok}) {
    final theme = Theme.of(context);
    final color = ok ? AppColor.adminAccent : AppColor.adminWarning;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: ok ? AppColor.adminAccentSurface : AppColor.adminWarningSurface,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: adminFlagForeground(theme, color),
          fontSize: AppFontSizes.size12,
          fontWeight: AppFontWeights.semiBold,
        ),
      ),
    );
  }

  Widget _keyResultLine(_KeyTestResult result) {
    final theme = Theme.of(context);
    final color = result.ok ? AppColor.adminAccent : theme.colorScheme.error;
    return Row(
      children: [
        Icon(
          result.ok ? AppIcons.checkmarkCircle01 : AppIcons.alert02,
          size: 16,
          color: color,
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            result.message,
            style: TextStyle(color: color, fontSize: AppFontSizes.size12),
          ),
        ),
      ],
    );
  }

  /// Wraps cards in a responsive grid: 1, 2 or 3 columns by available width.
  Widget _cardGrid(List<Widget> cards) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final columns = width >= 1000 ? 3 : (width >= 620 ? 2 : 1);
      final itemWidth = (width - AppSpacing.md * (columns - 1)) / columns;
      return Wrap(
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.md,
        children: [
          for (final card in cards) SizedBox(width: itemWidth, child: card),
        ],
      );
    },
  );

  Widget _knowledgeSection() => AdminSectionCard(
    title: S.aiKnowledgeArticlesTab,
    subtitle: S.aiKnowledgeArticlesHint,
    trailing: widget.canManage
        ? AdminCreateButton(
            label: S.aiKnowledgeAddArticle,
            onPressed: _busy ? null : () => _editArticle(),
          )
        : null,
    child: _articles.isEmpty
        ? AdminEmptyState(
            icon: AppIcons.note01,
            message: S.aiKnowledgeNoArticles,
            hint: S.aiKnowledgeArticlesHint,
          )
        : _cardGrid([
            for (final article in _articles)
              _KnowledgeCard(
                tag: _textOf(article['category']),
                title: _articleTitle(article),
                body: _articleBody(article),
                chips: _stringList(article['keywords']).take(4).toList(),
                status: article['is_active'] == false
                    ? S.aiKnowledgeArticleInactive
                    : S.aiKnowledgeArticleActive,
                statusOk: article['is_active'] != false,
                canManage: widget.canManage,
                onEdit: () => _editArticle(article),
                onDelete: () => _deleteArticle(article),
              ),
          ]),
  );

  Widget _repliesSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AdminSectionCard(
        title: S.aiKnowledgeRepliesTitle,
        subtitle: S.aiKnowledgeRepliesHint,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _fieldRow([
              _dropdown(
                label: S.aiKnowledgeTone,
                value: _tone,
                values: const ['friendly', 'professional', 'casual'],
                onChanged: (value) => setState(() => _tone = value),
              ),
              _dropdown(
                label: S.aiKnowledgeReplyLength,
                value: '$_maxReplyChars',
                values: const ['350', '700', '1200', '1800'],
                onChanged: (value) =>
                    setState(() => _maxReplyChars = int.tryParse(value) ?? 700),
              ),
            ]),
            const SizedBox(height: AppSpacing.md),
            _textArea(_prompt, S.aiKnowledgeSystemPrompt, minLines: 7),
            const SizedBox(height: AppSpacing.md),
            _textArea(_fallback, S.aiKnowledgeFallbackReply, minLines: 3),
            const SizedBox(height: AppSpacing.lg),
            _saveBar(),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      AdminSectionCard(
        title: S.aiKnowledgeExamplesTitle,
        subtitle: S.aiKnowledgeExamplesHint,
        trailing: widget.canManage
            ? AdminCreateButton(
                label: S.aiKnowledgeAddExample,
                onPressed: _busy ? null : () => _editReplyExample(),
              )
            : null,
        child: _examples.isEmpty
            ? AdminEmptyState(
                icon: AppIcons.comment01,
                message: S.aiKnowledgeNoExamples,
                hint: S.aiKnowledgeRepliesHint,
              )
            : _cardGrid([
                for (final example in _examples)
                  _KnowledgeCard(
                    tag: _optionLabel(
                      _firstText([example['intent'], 'general']),
                    ),
                    title: _firstText([
                      example['user_message_ar'],
                      example['question_ar'],
                    ]),
                    body: _exampleReply(example),
                    chips: [
                      _optionLabel(_firstText([example['tone'], _tone])),
                    ],
                    status: example['is_pinned'] == true
                        ? S.aiKnowledgePinExample
                        : null,
                    statusOk: true,
                    canManage: widget.canManage,
                    onEdit: () => _editReplyExample(example),
                    onDelete: () => _deleteReplyExample(example),
                  ),
              ]),
      ),
    ],
  );

  String _articleTitle(Map<String, dynamic> article) {
    final ar = AppLocale.instance.isArabic;
    return _firstText([
      article[ar ? 'title_ar' : 'title_en'],
      article['title_ar'],
    ]);
  }

  String _articleBody(Map<String, dynamic> article) {
    final ar = AppLocale.instance.isArabic;
    return _textOf(article[ar ? 'body_ar' : 'body_en']);
  }

  String _exampleReply(Map<String, dynamic> example) {
    final variants = example['response_variants'];
    final first =
        variants is List && variants.isNotEmpty && variants.first is Map
        ? Map<String, dynamic>.from(variants.first as Map)
        : const <String, dynamic>{};
    return _textOf(first['text_ar']);
  }

  static String _textOf(dynamic value) => value is String ? value.trim() : '';

  static String _firstText(List<dynamic> values) {
    for (final value in values) {
      final text = _textOf(value);
      if (text.isNotEmpty) return text;
    }
    return '';
  }

  static List<String> _stringList(dynamic raw) => raw is List
      ? [
          for (final item in raw)
            if (item is String && item.trim().isNotEmpty) item.trim(),
        ]
      : const [];

  void _onProviderChanged(String channel, String value) => setState(() {
    final model = _modelFor(channel);
    final baseUrl = _baseUrlFor(channel);
    if (channel == 'admin') {
      _adminProvider = value;
    } else {
      _customerProvider = value;
    }
    final defaults = <String, String>{
      'gemini': 'https://generativelanguage.googleapis.com/v1beta/openai',
      'groq': 'https://api.groq.com/openai/v1',
      'openrouter': 'https://openrouter.ai/api/v1',
      'openai': 'https://api.openai.com/v1',
    };
    baseUrl.text = defaults[value] ?? baseUrl.text;
    final suggested = _suggestedModels(value);
    if (suggested.isNotEmpty) model.text = suggested.first;
  });

  Widget _monitoringSection() {
    final arabic = AppLocale.instance.isArabic;
    final activity = _activity;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionCard(
          title: arabic ? 'نشاط المساعد الإداري' : 'Admin assistant activity',
          subtitle: arabic
              ? 'آخر 30 محادثة محفوظة لك فقط؛ تُحسب آثار المهام المحتفظ بها، وليس كل نشاط المؤسسة.'
              : 'Your 30 most recent saved conversations only. Counts use retained task traces, not organization-wide activity.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_activityLoading)
                const LinearProgressIndicator()
              else if (_activityUnavailable)
                Text(
                  arabic
                      ? 'تعذر تحميل النشاط المحفوظ. تحقق من اتصال قاعدة البيانات ثم أعد المحاولة.'
                      : 'Saved activity is unavailable. Check the database connection and retry.',
                  style: _usageBodyStyle(),
                )
              else if (activity == null || activity.conversations == 0)
                Text(
                  arabic
                      ? 'لا توجد محادثات محفوظة لك في العينة الحالية.'
                      : 'No saved conversations in your current sample.',
                  style: _usageBodyStyle(),
                )
              else ...[
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    _usageMetric(
                      arabic ? 'محادثات' : 'Conversations',
                      activity.conversations,
                    ),
                    _usageMetric(
                      arabic ? 'مهام مكتملة' : 'Completed tasks',
                      activity.completed,
                    ),
                    _usageMetric(
                      arabic ? 'مهام جزئية' : 'Partial tasks',
                      activity.partial,
                    ),
                    _usageMetric(
                      arabic ? 'مهام متوقفة' : 'Blocked tasks',
                      activity.blocked,
                    ),
                    _usageMetric(
                      arabic ? 'بانتظار الموافقة' : 'Pending approval',
                      activity.pending,
                    ),
                    _usageMetric(
                      arabic ? 'خطوات أدوات' : 'Tool steps',
                      activity.toolSteps,
                    ),
                    _usageMetric(
                      arabic ? 'خطوات فاشلة' : 'Failed steps',
                      activity.failedSteps,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  arabic
                      ? 'حالة انتظار الموافقة تعكس آخر أثر محفوظ فقط؛ قد تكون الموافقة منتهية أو غير قابلة للاستئناف.'
                      : 'Pending approval reflects the last saved trace only; the approval may have expired or be unrecoverable.',
                  style: _usageBodyStyle(),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: _activityLoading ? null : _loadActivity,
                  icon: const Icon(AppIcons.refresh, size: 16),
                  label: Text(arabic ? 'تحديث النشاط' : 'Refresh activity'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _usageCard(),
      ],
    );
  }

  Widget _usageCard() {
    final requestCount = _usage.fold<int>(
      0,
      (sum, row) => sum + _integer(row['request_count'], 0),
    );
    final reportedCount = _usage.fold<int>(
      0,
      (sum, row) => sum + _integer(row['reported_usage_count'], 0),
    );
    final promptTokens = _usage.fold<int>(
      0,
      (sum, row) => sum + _integer(row['prompt_tokens'], 0),
    );
    final completionTokens = _usage.fold<int>(
      0,
      (sum, row) => sum + _integer(row['completion_tokens'], 0),
    );
    final totalTokens = _usage.fold<int>(
      0,
      (sum, row) => sum + _integer(row['total_tokens'], 0),
    );
    final latencySamples = _usage.fold<int>(
      0,
      (sum, row) => sum + _integer(row['latency_sample_count'], 0),
    );
    final latencyTotalMs = _usage.fold<int>(
      0,
      (sum, row) => sum + _integer(row['latency_total_ms'], 0),
    );
    final arabic = AppLocale.instance.isArabic;

    return AdminSectionCard(
      title: S.aiUsageTitle,
      subtitle: S.aiUsageSubtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!_usageAvailable)
            Text(S.aiUsageUnavailable, style: _usageBodyStyle())
          else if (_usage.isEmpty)
            Text(S.aiUsageNoData, style: _usageBodyStyle())
          else ...[
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                _usageMetric(S.aiUsageRequests, requestCount),
                _usageMetric(S.aiUsageReported, reportedCount),
                _usageMetric(S.aiUsagePromptTokens, promptTokens),
                _usageMetric(S.aiUsageCompletionTokens, completionTokens),
                _usageMetric(S.aiUsageTotalTokens, totalTokens),
                if (latencySamples > 0)
                  _usageMetric(
                    arabic
                        ? 'متوسط زمن النموذج (مللي ثانية)'
                        : 'Mean provider latency (ms)',
                    (latencyTotalMs / latencySamples).round(),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            for (final row in _usage) ...[
              Text(
                '${_text(row['provider'], '')} · ${_text(row['model'], '')}',
                style: TextStyle(
                  color: adminHeadingColor(Theme.of(context)),
                  fontWeight: AppFontWeights.semiBold,
                ),
              ),
              Text(_usageRowDescription(row, arabic), style: _usageBodyStyle()),
              const SizedBox(height: AppSpacing.sm),
            ],
          ],
          const SizedBox(height: AppSpacing.md),
          Text(S.aiUsageBillingNote, style: _usageBodyStyle()),
          if (_billingUri != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: _openBillingDashboard,
                icon: const Icon(AppIcons.link01, size: 16),
                label: Text(S.aiUsageOpenBillingDashboard),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _usageRowDescription(Map<String, dynamic> row, bool arabic) {
    final details = StringBuffer(
      '${S.aiUsageRequests}: ${_number(row['request_count'])}  ·  '
      '${S.aiUsageTotalTokens}: ${_number(row['total_tokens'])}',
    );
    final samples = _integer(row['latency_sample_count'], 0);
    if (samples > 0) {
      final mean = (_integer(row['latency_total_ms'], 0) / samples).round();
      details.write(
        '  ·  ${arabic ? 'متوسط زمن النموذج' : 'Mean provider latency'}: '
        '${_number(mean)} ms',
      );
    }
    return details.toString();
  }

  Widget _usageMetric(String label, int value) => Container(
    constraints: const BoxConstraints(minWidth: 124),
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.sm,
    ),
    decoration: BoxDecoration(
      color: adminFlagBackground(
        Theme.of(context),
        AppColor.adminAccent,
        AppColor.adminAccentSurface,
      ),
      borderRadius: BorderRadius.circular(AppRadius.md),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _number(value),
          style: TextStyle(
            color: adminFlagForeground(Theme.of(context), AppColor.adminAccent),
            fontSize: AppFontSizes.size15,
            fontWeight: AppFontWeights.bold,
          ),
        ),
        Text(label, style: _usageBodyStyle()),
      ],
    ),
  );

  TextStyle _usageBodyStyle() => TextStyle(
    color: adminMutedColor(Theme.of(context)),
    fontSize: AppFontSizes.size10,
  );

  Uri? get _billingUri => switch (_customerProvider) {
    'gemini' => Uri.parse('https://aistudio.google.com/usage'),
    'groq' => Uri.parse('https://console.groq.com/usage'),
    'openrouter' => Uri.parse('https://openrouter.ai/settings/credits'),
    'openai' => Uri.parse('https://platform.openai.com/usage'),
    _ => null,
  };

  Future<void> _openBillingDashboard() async {
    final uri = _billingUri;
    if (uri == null ||
        !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) _notice(S.aiUsageDashboardCouldNotOpen);
    }
  }

  String _number(dynamic value) => localizeDigits('${_integer(value, 0)}');

  Future<void> _testProviderKey(
    String channel,
    TextEditingController keyController,
  ) async {
    if (!widget.canManage || _busy) return;
    setState(() {
      _busy = true;
      _keyTests.remove(channel);
    });
    _KeyTestResult outcome;
    try {
      final result = await _repository.testProviderKey(
        channel: channel,
        provider: _providerFor(channel),
        model: _modelFor(channel).text.trim(),
        baseUrl: _baseUrlFor(channel).text.trim(),
        apiKey: keyController.text.trim().isEmpty
            ? null
            : keyController.text.trim(),
      );
      outcome = result['ok'] == true
          ? _KeyTestResult(true, S.aiKnowledgeKeyTestSucceeded)
          : _KeyTestResult(false, S.aiKnowledgeKeyTestFailed);
    } on AiProviderKeyTestException catch (error) {
      outcome = _KeyTestResult(false, S.aiKnowledgeKeyTestReason(error.code));
    } catch (_) {
      outcome = _KeyTestResult(false, S.aiKnowledgeKeyTestFailed);
    }
    if (!mounted) return;
    setState(() {
      _keyTests[channel] = outcome;
      _busy = false;
    });
  }

  Future<void> _testAdminToolCalling(
    TextEditingController keyController,
  ) async {
    if (!widget.canManage || _busy) return;
    setState(() {
      _busy = true;
      _keyTests.remove('admin_tools');
    });
    _KeyTestResult outcome;
    try {
      final result = await _repository.testAdminToolCalling(
        provider: _adminProvider,
        model: _adminModel.text.trim(),
        baseUrl: _adminBaseUrl.text.trim(),
        apiKey: keyController.text.trim().isEmpty
            ? null
            : keyController.text.trim(),
      );
      outcome = result['supportsNativeTools'] == true
          ? _KeyTestResult(true, S.aiKnowledgeToolTestSucceeded)
          : _KeyTestResult(
              false,
              S.aiKnowledgeKeyTestReason('native_tool_calling_unavailable'),
            );
    } on AiProviderKeyTestException catch (error) {
      outcome = _KeyTestResult(false, S.aiKnowledgeKeyTestReason(error.code));
    } catch (_) {
      outcome = _KeyTestResult(false, S.aiKnowledgeKeyTestFailed);
    }
    if (!mounted) return;
    setState(() {
      _keyTests['admin_tools'] = outcome;
      _busy = false;
    });
  }

  Widget _textField(TextEditingController controller, String label) =>
      TextField(
        controller: controller,
        enabled: widget.canManage,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      );

  Widget _textArea(
    TextEditingController controller,
    String label, {
    required int minLines,
  }) => TextField(
    controller: controller,
    enabled: widget.canManage,
    minLines: minLines,
    maxLines: minLines + 3,
    decoration: InputDecoration(
      labelText: label,
      alignLabelWithHint: true,
      border: const OutlineInputBorder(),
    ),
  );

  Widget _dropdown({
    required String label,
    required String value,
    required List<String> values,
    required ValueChanged<String> onChanged,
  }) => DropdownButtonFormField<String>(
    initialValue: values.contains(value) ? value : values.first,
    isExpanded: true,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    items: [
      for (final item in values)
        DropdownMenuItem(value: item, child: Text(_optionLabel(item))),
    ],
    onChanged: widget.canManage
        ? (next) {
            if (next != null) onChanged(next);
          }
        : null,
  );

  Widget _fieldRow(List<Widget> fields) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 620;
      return Flex(
        direction: wide ? Axis.horizontal : Axis.vertical,
        crossAxisAlignment: wide
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < fields.length; i++) ...[
            if (i > 0)
              SizedBox(
                width: wide ? AppSpacing.md : 0,
                height: wide ? 0 : AppSpacing.md,
              ),
            if (wide) Expanded(child: fields[i]) else fields[i],
          ],
        ],
      );
    },
  );

  String _optionLabel(String value) => switch (value) {
    'gemini' => S.aiProviderGemini,
    'groq' => S.aiProviderGroq,
    'openrouter' => S.aiProviderOpenRouter,
    'openai' => S.aiProviderOpenAI,
    'custom' => S.aiProviderCustom,
    'friendly' => S.aiToneFriendly,
    'professional' => S.aiToneProfessional,
    'casual' => S.aiToneCasual,
    _ => value,
  };

  String _text(dynamic value, String fallback) =>
      value is String && value.trim().isNotEmpty ? value.trim() : fallback;

  int _integer(dynamic value, int fallback) =>
      value is num ? value.toInt() : int.tryParse('$value') ?? fallback;

  void _notice(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(adminErrorMessage(error))));
  }
}

/// Outcome of a provider key test, shown beside that channel's key field.
class _KeyTestResult {
  const _KeyTestResult(this.ok, this.message);

  final bool ok;
  final String message;
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.sm),
    child: Text(
      message,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );
}

class _KnowledgeCard extends StatelessWidget {
  const _KnowledgeCard({
    required this.tag,
    required this.title,
    required this.body,
    required this.chips,
    required this.status,
    required this.statusOk,
    required this.canManage,
    required this.onEdit,
    required this.onDelete,
  });

  final String tag;
  final String title;
  final String body;
  final List<String> chips;
  final String? status;
  final bool statusOk;
  final bool canManage;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: adminTintedSurfaceColor(theme),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: adminCardBorderColor(theme)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (tag.isNotEmpty)
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: AppColor.adminAccentSurface,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      tag,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColor.adminAccent,
                        fontSize: AppFontSizes.size12,
                        fontWeight: AppFontWeights.semiBold,
                      ),
                    ),
                  ),
                ),
              const Spacer(),
              if (status != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: AppSpacing.xs),
                  child: Text(
                    status!,
                    style: TextStyle(
                      color: statusOk
                          ? AppColor.adminAccent
                          : AppColor.adminWarning,
                      fontSize: AppFontSizes.size12,
                      fontWeight: AppFontWeights.semiBold,
                    ),
                  ),
                ),
              if (canManage) ...[
                IconButton(
                  tooltip: S.edit,
                  visualDensity: VisualDensity.compact,
                  icon: Icon(AppIcons.edit01, size: 18),
                  onPressed: onEdit,
                ),
                IconButton(
                  tooltip: S.delete,
                  visualDensity: VisualDensity.compact,
                  icon: Icon(AppIcons.delete01, size: 18),
                  onPressed: onDelete,
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            title.isEmpty ? '—' : title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: adminHeadingColor(theme),
              fontSize: AppFontSizes.size15,
              fontWeight: AppFontWeights.semiBold,
            ),
          ),
          if (body.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              body,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: adminMutedColor(theme),
                fontSize: AppFontSizes.size13,
                height: 1.4,
              ),
            ),
          ],
          if (chips.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final chip in chips)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: adminCardBorderColor(theme)),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      chip,
                      style: TextStyle(
                        color: adminBodyColor(theme),
                        fontSize: AppFontSizes.size11,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _KnowledgeArticleDialog extends StatefulWidget {
  const _KnowledgeArticleDialog({this.article});
  final Map<String, dynamic>? article;

  @override
  State<_KnowledgeArticleDialog> createState() =>
      _KnowledgeArticleDialogState();
}

class _KnowledgeArticleDialogState extends State<_KnowledgeArticleDialog> {
  final _slug = TextEditingController();
  final _category = TextEditingController();
  final _titleAr = TextEditingController();
  final _titleEn = TextEditingController();
  final _bodyAr = TextEditingController();
  final _bodyEn = TextEditingController();
  final _keywords = TextEditingController();
  bool _active = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    final row = widget.article;
    _slug.text = _get(row, 'slug');
    _category.text = _get(row, 'category', 'faq');
    _titleAr.text = _get(row, 'title_ar');
    _titleEn.text = _get(row, 'title_en');
    _bodyAr.text = _get(row, 'body_ar');
    _bodyEn.text = _get(row, 'body_en');
    _keywords.text = (row?['keywords'] is List)
        ? (row!['keywords'] as List).join(', ')
        : '';
    _active = row?['is_active'] != false;
  }

  @override
  void dispose() {
    for (final controller in [
      _slug,
      _category,
      _titleAr,
      _titleEn,
      _bodyAr,
      _bodyEn,
      _keywords,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.article == null
          ? S.aiKnowledgeAddArticle
          : S.aiKnowledgeEditArticle,
    ),
    content: SizedBox(
      width: AppDimensions.dialogWideWidth,
      child: SingleChildScrollView(
        child: Column(
          children: [
            if (_error != null) _InlineError(message: _error!),
            _dialogField(_slug, S.aiKnowledgeSlug),
            const SizedBox(height: AppSpacing.md),
            _dialogField(_category, S.aiKnowledgeCategory),
            const SizedBox(height: AppSpacing.md),
            _dialogField(_titleAr, S.aiKnowledgeTitleAr),
            const SizedBox(height: AppSpacing.md),
            _dialogField(_titleEn, S.aiKnowledgeTitleEn),
            const SizedBox(height: AppSpacing.md),
            _dialogField(_bodyAr, S.aiKnowledgeBodyAr, lines: 4),
            const SizedBox(height: AppSpacing.md),
            _dialogField(_bodyEn, S.aiKnowledgeBodyEn, lines: 4),
            const SizedBox(height: AppSpacing.md),
            _dialogField(_keywords, S.aiKnowledgeKeywords),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _active,
              title: Text(S.aiKnowledgeArticleActive),
              onChanged: (value) => setState(() => _active = value),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(S.cancel),
      ),
      FilledButton(onPressed: _save, child: Text(S.save)),
    ],
  );

  Widget _dialogField(
    TextEditingController controller,
    String label, {
    int lines = 1,
  }) => TextField(
    controller: controller,
    minLines: lines,
    maxLines: lines == 1 ? 1 : lines + 2,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
  );

  void _save() {
    final requiredFields = [_slug, _titleAr, _titleEn, _bodyAr, _bodyEn];
    if (requiredFields.any((c) => c.text.trim().isEmpty)) {
      setState(() => _error = S.aiKnowledgeRequiredFields);
      return;
    }
    Navigator.pop(context, <String, dynamic>{
      if (widget.article?['id'] != null) 'id': widget.article!['id'],
      'slug': _slug.text.trim().toLowerCase().replaceAll(
        RegExp(r'[^a-z0-9_]+'),
        '_',
      ),
      'category': _category.text.trim().isEmpty ? 'faq' : _category.text.trim(),
      'title_ar': _titleAr.text.trim(),
      'title_en': _titleEn.text.trim(),
      'body_ar': _bodyAr.text.trim(),
      'body_en': _bodyEn.text.trim(),
      'keywords': _keywords.text
          .split(',')
          .map((word) => word.trim())
          .where((word) => word.isNotEmpty)
          .toList(),
      'is_active': _active,
    });
  }

  String _get(Map<String, dynamic>? row, String key, [String fallback = '']) {
    final value = row?[key];
    return value is String ? value : fallback;
  }
}

class _ReplyExampleDialog extends StatefulWidget {
  const _ReplyExampleDialog({this.example});
  final Map<String, dynamic>? example;

  @override
  State<_ReplyExampleDialog> createState() => _ReplyExampleDialogState();
}

class _ReplyExampleDialogState extends State<_ReplyExampleDialog> {
  final _category = TextEditingController(text: 'general');
  final _intent = TextEditingController();
  final _questionAr = TextEditingController();
  final _questionEn = TextEditingController();
  final _replyAr = TextEditingController();
  final _replyEn = TextEditingController();
  String _tone = 'friendly';
  bool _pinned = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final row = widget.example;
    _category.text = _value(row?['category'], 'general');
    _intent.text = _value(row?['intent']);
    _questionAr.text = _value(row?['user_message_ar']);
    _questionEn.text = _value(row?['user_message_en']);
    final variants = row?['response_variants'];
    final first =
        variants is List && variants.isNotEmpty && variants.first is Map
        ? Map<String, dynamic>.from(variants.first as Map)
        : const <String, dynamic>{};
    _replyAr.text = _value(first['text_ar']);
    _replyEn.text = _value(first['text_en']);
    _tone = _value(row?['tone'], 'friendly');
    _pinned = row?['is_pinned'] == true;
  }

  @override
  void dispose() {
    for (final controller in [
      _category,
      _intent,
      _questionAr,
      _questionEn,
      _replyAr,
      _replyEn,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.example == null
          ? S.aiKnowledgeAddExample
          : S.aiKnowledgeEditExample,
    ),
    content: SizedBox(
      width: AppDimensions.dialogWideWidth,
      child: SingleChildScrollView(
        child: Column(
          children: [
            if (_error != null) _InlineError(message: _error!),
            _field(_category, S.aiKnowledgeCategory),
            const SizedBox(height: AppSpacing.md),
            _field(_intent, S.aiKnowledgeIntent),
            const SizedBox(height: AppSpacing.md),
            _field(_questionAr, S.aiKnowledgeQuestionAr, lines: 2),
            const SizedBox(height: AppSpacing.md),
            _field(_questionEn, S.aiKnowledgeQuestionEn, lines: 2),
            const SizedBox(height: AppSpacing.md),
            _field(_replyAr, S.aiKnowledgeExampleReplyAr, lines: 3),
            const SizedBox(height: AppSpacing.md),
            _field(_replyEn, S.aiKnowledgeExampleReplyEn, lines: 3),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              initialValue: _tone,
              decoration: InputDecoration(
                labelText: S.aiKnowledgeTone,
                border: const OutlineInputBorder(),
              ),
              items: [
                for (final value in const [
                  'friendly',
                  'professional',
                  'casual',
                ])
                  DropdownMenuItem(value: value, child: Text(value)),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _tone = value);
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _pinned,
              title: Text(S.aiKnowledgePinExample),
              onChanged: (value) => setState(() => _pinned = value),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(S.cancel),
      ),
      FilledButton(onPressed: _save, child: Text(S.save)),
    ],
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    int lines = 1,
  }) => TextField(
    controller: controller,
    minLines: lines,
    maxLines: lines == 1 ? 1 : lines + 2,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
  );

  void _save() {
    if ([_intent, _questionAr, _replyAr].any((c) => c.text.trim().isEmpty)) {
      setState(() => _error = S.aiKnowledgeRequiredFields);
      return;
    }
    Navigator.pop(context, <String, dynamic>{
      if (widget.example?['id'] != null) 'id': widget.example!['id'],
      'category': _category.text.trim().isEmpty
          ? 'general'
          : _category.text.trim(),
      'intent': _intent.text.trim(),
      'user_message_ar': _questionAr.text.trim(),
      'user_message_en': _questionEn.text.trim(),
      'response_ar': _replyAr.text.trim(),
      'response_en': _replyEn.text.trim(),
      'tone': _tone,
      'is_pinned': _pinned,
    });
  }

  String _value(dynamic raw, [String fallback = '']) =>
      raw is String ? raw : fallback;
}
