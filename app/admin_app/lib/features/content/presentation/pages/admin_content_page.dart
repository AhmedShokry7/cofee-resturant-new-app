import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/search/admin_search_controller.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/features/content/domain/admin_content_record.dart';
import 'package:admin_app/features/content/presentation/manager/admin_content_cubit.dart';
import 'package:admin_app/features/content/presentation/manager/admin_content_state.dart';
import 'package:admin_app/features/content/presentation/widgets/admin_content_editor_dialog.dart';
import 'package:admin_app/shared/widgets/admin_empty_state.dart';
import 'package:admin_app/shared/widgets/admin_inline_error.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_read_only_hint.dart';
import 'package:admin_app/shared/widgets/admin_feedback.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';

class AdminContentPage extends StatefulWidget {
  const AdminContentPage({
    super.key,
    required this.searchController,
    this.canManage = false,
    this.cubit,
    this.onOpenVisualEditor,
  });

  final AdminSearchController searchController;
  final bool canManage;
  final AdminContentCubit? cubit;
  final VoidCallback? onOpenVisualEditor;

  @override
  State<AdminContentPage> createState() => _AdminContentPageState();
}

class _AdminContentPageState extends State<AdminContentPage> {
  late final AdminContentCubit _cubit;
  late final bool _ownsCubit;
  AdminContentKind _kind = AdminContentKind.legalDocument;
  String _search = '';
  final Set<String> _pending = <String>{};

  bool get _arabic => Localizations.localeOf(context).languageCode == 'ar';

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? AdminContentCubit();
    if (_ownsCubit) _cubit.load();
    widget.searchController.bind(_onSearch);
  }

  @override
  void didUpdateWidget(AdminContentPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    widget.searchController.bind(_onSearch);
  }

  @override
  void dispose() {
    widget.searchController.bind(null);
    if (_ownsCubit) _cubit.close();
    super.dispose();
  }

  void _onSearch(String query) => setState(() => _search = query.trim());

  List<_ContentRowData> _rows(AdminContentState state) {
    final rows = switch (_kind) {
      AdminContentKind.legalDocument => [
        for (final item in state.legalDocuments)
          _ContentRowData(
            kind: _kind,
            record: item,
            title: _arabic ? item.titleAr : item.titleEn,
            secondaryTitle: _arabic ? item.titleEn : item.titleAr,
            preview: _arabic ? item.contentAr : item.contentEn,
            metadata: '${item.slug} · ${S.contentVersion} ${item.version}',
            enabled: item.isPublished,
            isStarter: state.usesStarterLegalDocument,
          ),
      ],
      AdminContentKind.faq => [
        for (final item in state.faqItems)
          _ContentRowData(
            kind: _kind,
            record: item,
            title: _arabic ? item.questionAr : item.questionEn,
            secondaryTitle: _arabic ? item.questionEn : item.questionAr,
            preview: _arabic ? item.answerAr : item.answerEn,
            metadata:
                '${S.contentCategory}: ${item.category} · '
                '${S.contentSortOrder}: ${item.sortOrder}',
            enabled: item.isActive,
            isStarter: state.usesStarterFaqItems,
          ),
      ],
      AdminContentKind.onboardingSlide => [
        for (final item in state.onboardingSlides)
          _ContentRowData(
            kind: _kind,
            record: item,
            title: _arabic ? item.titleAr : item.titleEn,
            secondaryTitle: _arabic ? item.titleEn : item.titleAr,
            preview: _arabic ? item.bodyAr : item.bodyEn,
            metadata: '${S.contentSortOrder}: ${item.sortOrder}',
            enabled: item.isActive,
            isStarter: false,
          ),
      ],
    };
    if (_search.isEmpty) return rows;
    final needle = _search.toLowerCase();
    return rows
        .where(
          (row) =>
              row.title.toLowerCase().contains(needle) ||
              row.secondaryTitle.toLowerCase().contains(needle) ||
              row.preview.toLowerCase().contains(needle) ||
              row.metadata.toLowerCase().contains(needle),
        )
        .toList(growable: false);
  }

  String get _kindLabel => switch (_kind) {
    AdminContentKind.legalDocument => S.contentLegalDocuments,
    AdminContentKind.faq => S.contentFaqItems,
    AdminContentKind.onboardingSlide => S.contentOnboardingSlides,
  };

  int get _nextSortOrder {
    if (_kind == AdminContentKind.faq) {
      final values = _cubit.state.faqItems.map((item) => item.sortOrder);
      return values.isEmpty ? 0 : values.reduce((a, b) => a > b ? a : b) + 1;
    }
    final values = _cubit.state.onboardingSlides.map((item) => item.sortOrder);
    return values.isEmpty ? 0 : values.reduce((a, b) => a > b ? a : b) + 1;
  }

  Future<void> _edit([AdminContentRecord? initial]) async {
    final record = await showDialog<AdminContentRecord>(
      context: context,
      builder: (_) => AdminContentEditorDialog(
        kind: _kind,
        initial: initial,
        initialSortOrder: _nextSortOrder,
      ),
    );
    if (!mounted || record == null) return;
    final ok = switch (record) {
      LegalDocumentContent item => await _cubit.saveLegalDocument(item),
      FaqContent item => await _cubit.saveFaqItem(item),
      OnboardingSlideContent item => await _cubit.saveOnboardingSlide(item),
    };
    if (mounted) {
      _showMessage(
        ok ? S.contentSaveSucceeded : S.contentActionFailed,
        error: !ok,
      );
    }
  }

  Future<void> _setEnabled(_ContentRowData row, bool enabled) async {
    final id = row.record.id;
    if (id == null || !_pending.add(id)) return;
    try {
      final ok = switch (row.record) {
        LegalDocumentContent _ => await _cubit.setLegalPublished(id, enabled),
        FaqContent _ => await _cubit.setFaqActive(id, enabled),
        OnboardingSlideContent _ => await _cubit.setOnboardingActive(
          id,
          enabled,
        ),
      };
      if (mounted) {
        _showMessage(
          ok ? S.contentSaveSucceeded : S.contentActionFailed,
          error: !ok,
        );
      }
    } finally {
      _pending.remove(id);
    }
  }

  Future<void> _delete(_ContentRowData row) async {
    final id = row.record.id;
    if (id == null || _pending.contains(id)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(S.contentDeleteTitle),
        content: Text(S.contentDeleteMessage(row.title)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(S.cancel),
          ),
          FilledButton(
            key: const ValueKey('content-delete-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColor.errorColor),
            child: Text(S.contentDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || !_pending.add(id)) return;
    showUndoableDelete(
      context,
      deletedMessage: S.contentDeleteSucceeded,
      onCommit: () async {
        try {
          final ok = switch (row.record) {
            LegalDocumentContent _ => await _cubit.deleteLegalDocument(id),
            FaqContent _ => await _cubit.deleteFaqItem(id),
            OnboardingSlideContent _ => await _cubit.deleteOnboardingSlide(id),
          };
          if (mounted && !ok) {
            _showMessage(S.contentActionFailed, error: true);
          }
        } finally {
          _pending.remove(id);
        }
      },
      onSettled: () => _pending.remove(id),
    );
  }

  void _showMessage(String message, {bool error = false}) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..dismissAppToasts()
      ..showAppToast(
        SnackBar(
          content: Text(message),
          backgroundColor: error ? AppColor.errorColor : null,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AdminContentCubit>.value(
      value: _cubit,
      child: BlocBuilder<AdminContentCubit, AdminContentState>(
        builder: (context, state) {
          if (state.isLoading && !state.hasContent) {
            return const AdminLoadingView();
          }
          if (state.isFailure && !state.hasContent) {
            return AdminFailureView(
              message: state.errorMessage,
              onRetry: _cubit.load,
            );
          }
          final rows = _rows(state);
          final usesStarterContent = switch (_kind) {
            AdminContentKind.legalDocument => state.usesStarterLegalDocument,
            AdminContentKind.faq => state.usesStarterFaqItems,
            AdminContentKind.onboardingSlide => false,
          };
          final canCreate =
              widget.canManage &&
              !usesStarterContent &&
              (_kind != AdminContentKind.onboardingSlide || rows.isNotEmpty);
          return AdminPageFrame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AdminPageHeader(
                  title: S.content,
                  subtitle: S.contentDescription,
                  footer: widget.canManage
                      ? null
                      : AdminReadOnlyHint(message: S.noAccessMessage),
                  actions: canCreate
                      ? [
                          FilledButton.icon(
                            key: const ValueKey('content-add'),
                            onPressed: () => _edit(),
                            icon: const Icon(AppIcons.add01),
                            label: Text(S.contentCreate),
                          ),
                        ]
                      : const [],
                ),
                if (state.errorMessage != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  AdminInlineError(
                    message: state.errorMessage!,
                    onRetry: _cubit.load,
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    _sectionChip(
                      AdminContentKind.legalDocument,
                      S.contentLegalDocuments,
                    ),
                    _sectionChip(AdminContentKind.faq, S.contentFaqItems),
                    _sectionChip(
                      AdminContentKind.onboardingSlide,
                      S.contentOnboardingSlides,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    '$_kindLabel · ${rows.length}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                if (usesStarterContent) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(S.contentStarterNotice),
                          if (widget.canManage) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: FilledButton.icon(
                                key: const ValueKey('content-publish-starter'),
                                onPressed: () async {
                                  final ok = _kind == AdminContentKind.faq
                                      ? await _cubit.publishStarterFaqItems()
                                      : await _cubit
                                            .publishStarterLegalDocument();
                                  if (mounted) {
                                    _showMessage(
                                      ok
                                          ? S.contentSaveSucceeded
                                          : S.contentActionFailed,
                                      error: !ok,
                                    );
                                  }
                                },
                                icon: const Icon(AppIcons.tick01),
                                label: Text(S.contentPublishStarter),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                Expanded(
                  child: rows.isEmpty
                      ? _emptySectionState()
                      : ListView.separated(
                          key: const ValueKey('content-record-list'),
                          itemCount: rows.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (context, index) {
                            final row = rows[index];
                            return _ContentRecordTile(
                              key: ValueKey(
                                row.record.id == null
                                    ? 'content-starter-${row.kind.name}-$index'
                                    : 'content-row-${row.record.id}',
                              ),
                              row: row,
                              canManage: widget.canManage,
                              busy:
                                  row.record.id != null &&
                                  _pending.contains(row.record.id),
                              onEnabledChanged: (enabled) =>
                                  _setEnabled(row, enabled),
                              onEdit: () => _edit(row.record),
                              onDelete: () => _delete(row),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _emptySectionState() {
    if (_search.isNotEmpty) {
      return Center(
        child: Text(S.contentNoSearchResults, textAlign: TextAlign.center),
      );
    }
    if (_kind == AdminContentKind.onboardingSlide) {
      return AdminEmptyState(
        icon: AppIcons.layers01,
        message: S.contentOnboardingManagedByVisualEditor,
        action: widget.onOpenVisualEditor == null
            ? null
            : OutlinedButton.icon(
                key: const ValueKey('content-open-visual-editor'),
                onPressed: widget.onOpenVisualEditor,
                icon: const Icon(AppIcons.layers01),
                label: Text(S.contentOpenVisualEditor),
              ),
      );
    }
    return Center(child: Text(S.contentNoItems, textAlign: TextAlign.center));
  }

  Widget _sectionChip(AdminContentKind kind, String label) => ChoiceChip(
    key: ValueKey('content-section-${kind.name}'),
    label: Text(label),
    selected: _kind == kind,
    onSelected: (_) => setState(() => _kind = kind),
  );
}

class _ContentRowData {
  const _ContentRowData({
    required this.kind,
    required this.record,
    required this.title,
    required this.secondaryTitle,
    required this.preview,
    required this.metadata,
    required this.enabled,
    required this.isStarter,
  });

  final AdminContentKind kind;
  final AdminContentRecord record;
  final String title;
  final String secondaryTitle;
  final String preview;
  final String metadata;
  final bool enabled;
  final bool isStarter;
}

class _ContentRecordTile extends StatelessWidget {
  const _ContentRecordTile({
    super.key,
    required this.row,
    required this.canManage,
    required this.busy,
    required this.onEnabledChanged,
    required this.onEdit,
    required this.onDelete,
  });

  final _ContentRowData row;
  final bool canManage;
  final bool busy;
  final ValueChanged<bool> onEnabledChanged;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final statusLabel = row.isStarter
        ? S.contentStarterPreview
        : switch (row.kind) {
            AdminContentKind.legalDocument =>
              row.enabled ? S.contentStatusPublished : S.contentStatusDraft,
            _ => row.enabled ? S.contentStatusActive : S.contentStatusInactive,
          };
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              row.title,
              style: Theme.of(context).textTheme.titleMedium,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (row.secondaryTitle.isNotEmpty)
              Text(
                row.secondaryTitle,
                style: Theme.of(context).textTheme.bodySmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              row.preview,
              style: Theme.of(context).textTheme.bodyMedium,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              row.metadata,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColor.adminMuted),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Chip(label: Text(statusLabel)),
                if (canManage && !row.isStarter)
                  Semantics(
                    label: row.kind == AdminContentKind.legalDocument
                        ? S.contentPublished
                        : S.contentActive,
                    child: Switch(
                      key: ValueKey('content-status-${row.record.id}'),
                      value: row.enabled,
                      onChanged: busy ? null : onEnabledChanged,
                    ),
                  ),
                if (canManage && !row.isStarter)
                  IconButton(
                    tooltip: S.edit,
                    onPressed: busy ? null : onEdit,
                    icon: const Icon(AppIcons.edit01),
                  ),
                if (canManage && !row.isStarter)
                  IconButton(
                    tooltip: S.delete,
                    onPressed: busy ? null : onDelete,
                    icon: const Icon(AppIcons.delete02),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
