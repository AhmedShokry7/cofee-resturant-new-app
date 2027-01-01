import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/hr/documents/hr_employee_documents_cubit.dart';
import 'package:admin_app/features/hr/documents/hr_employee_documents_repository.dart';
import 'package:admin_app/features/hr/documents/supabase_hr_employee_documents_repository.dart';
import 'package:admin_app/features/hr/presentation/strings/hr_employee_strings.dart';
import 'package:admin_app/shared/widgets/admin_inline_error.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';

class HrEmployeeDocumentsPanel extends StatefulWidget {
  const HrEmployeeDocumentsPanel({
    super.key,
    required this.staffId,
    required this.canWrite,
    this.canRead = true,
    this.repository,
  });

  final String staffId;
  final bool canWrite;
  final bool canRead;
  final HrEmployeeDocumentsRepository? repository;

  @override
  State<HrEmployeeDocumentsPanel> createState() =>
      _HrEmployeeDocumentsPanelState();
}

class _HrEmployeeDocumentsPanelState extends State<HrEmployeeDocumentsPanel> {
  late final HrEmployeeDocumentsCubit _cubit;

  @override
  void initState() {
    super.initState();
    _cubit = HrEmployeeDocumentsCubit(
      repository: widget.repository ?? SupabaseHrEmployeeDocumentsRepository(),
    );
    if (widget.canRead) _cubit.load(widget.staffId);
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _pickDocument() async {
    try {
      final file = await FilePicker.pickFile(
        dialogTitle: HrEmployeeStrings.uploadDocument,
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
      );
      if (!mounted || file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        _showMessage(HrEmployeeStrings.documentBytesUnavailable);
        return;
      }
      if (!mounted) return;
      final details = await showDialog<_DocumentUploadDetails>(
        context: context,
        builder: (_) => _DocumentUploadDialog(fileName: file.name),
      );
      if (!mounted || details == null) return;
      final saved = await _cubit.upload(
        staffId: widget.staffId,
        documentKey: details.documentKey,
        title: details.title,
        fileName: file.name,
        bytes: bytes,
        expiresOn: details.expiresOn,
      );
      if (saved && mounted) _showMessage(HrEmployeeStrings.documentUploaded);
    } catch (_) {
      if (mounted) _showMessage(HrEmployeeStrings.documentUploadFailed);
    }
  }

  Future<void> _open(String documentId) async {
    final uri = await _cubit.access(documentId);
    if (uri == null || !mounted) return;
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) _showMessage(HrEmployeeStrings.documentOpenFailed);
  }

  Future<void> _archive(String documentId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(HrEmployeeStrings.archiveDocument),
        content: Text(HrEmployeeStrings.archiveDocumentHelp),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(HrEmployeeStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(HrEmployeeStrings.archive),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final saved = await _cubit.archive(widget.staffId, documentId);
    if (saved && mounted) _showMessage(HrEmployeeStrings.documentArchived);
  }

  void _showMessage(String message) => ScaffoldMessenger.of(context)
    ..dismissAppToasts()
    ..showAppToast(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) => BlocProvider.value(
    value: _cubit,
    child: BlocBuilder<HrEmployeeDocumentsCubit, HrEmployeeDocumentsState>(
      builder: (context, state) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final help = Text(
                  HrEmployeeStrings.documentsPrivateHelp,
                  style: const TextStyle(fontSize: AppFontSizes.size10_5),
                );
                final upload = widget.canRead && widget.canWrite
                    ? FilledButton.icon(
                        onPressed: state.saving ? null : _pickDocument,
                        icon: const AppIcon(
                          AppIcons.upload01,
                          size: AppSizes.px18,
                        ),
                        label: Text(HrEmployeeStrings.uploadDocument),
                      )
                    : null;
                if (constraints.maxWidth < AppBreakpoints.pageCanvas) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      help,
                      if (upload != null) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: upload,
                        ),
                      ],
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: help),
                    if (upload != null) ...[
                      const SizedBox(width: AppSpacing.md),
                      upload,
                    ],
                  ],
                );
              },
            ),
          ),
          if (state.errorMessage != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: AdminInlineError(message: state.errorMessage!),
            ),
          if (state.saving) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: !widget.canRead
                ? Center(
                    child: Text(
                      HrEmployeeStrings.documentsRestricted,
                      textAlign: TextAlign.center,
                    ),
                  )
                : state.loading && state.documents.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : state.documents.isEmpty
                ? Center(
                    child: Text(
                      HrEmployeeStrings.noDocuments,
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    itemCount: state.documents.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final document = state.documents[index];
                      final available =
                          document.status == 'active' ||
                          document.status == 'ready';
                      return Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: AppSpacing.sm,
                                runSpacing: AppSpacing.xs,
                                children: [
                                  Text(
                                    document.title,
                                    style: const TextStyle(
                                      fontSize: AppFontSizes.size12,
                                      fontWeight: AppFontWeights.bold,
                                    ),
                                  ),
                                  _DocumentStatus(status: document.status),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(document.fileName),
                              const SizedBox(height: AppSpacing.xs),
                              Wrap(
                                spacing: AppSpacing.md,
                                runSpacing: AppSpacing.xs,
                                children: [
                                  if (document.version != null)
                                    Text(
                                      '${HrEmployeeStrings.documentVersion} ${document.version}',
                                    ),
                                  Text(_size(document.sizeBytes)),
                                  if (document.expiresOn != null)
                                    Text(
                                      '${HrEmployeeStrings.documentExpires}: ${_date(document.expiresOn!)}',
                                    ),
                                  if ((document.uploadedByName ?? '')
                                      .isNotEmpty)
                                    Text(
                                      '${HrEmployeeStrings.documentUploadedBy}: ${document.uploadedByName}',
                                    ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Wrap(
                                alignment: WrapAlignment.end,
                                spacing: AppSpacing.sm,
                                runSpacing: AppSpacing.xs,
                                children: [
                                  if (available)
                                    OutlinedButton.icon(
                                      onPressed: state.saving
                                          ? null
                                          : () => _open(document.id),
                                      icon: const AppIcon(
                                        AppIcons.arrowUpRight01,
                                        size: AppSizes.px18,
                                      ),
                                      label: Text(
                                        HrEmployeeStrings.openDocument,
                                      ),
                                    ),
                                  if (widget.canWrite && available)
                                    TextButton.icon(
                                      onPressed: state.saving
                                          ? null
                                          : () => _archive(document.id),
                                      icon: const AppIcon(
                                        AppIcons.archive,
                                        size: AppSizes.px18,
                                      ),
                                      label: Text(HrEmployeeStrings.archive),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    ),
  );

  String _date(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  String _size(int bytes) => bytes >= 1024 * 1024
      ? '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB'
      : '${(bytes / 1024).ceil()} KB';
}

class _DocumentStatus extends StatelessWidget {
  const _DocumentStatus({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final label = switch (status) {
      'active' => HrEmployeeStrings.documentActive,
      'ready' => HrEmployeeStrings.documentReady,
      'superseded' => HrEmployeeStrings.documentSuperseded,
      'archived' => HrEmployeeStrings.documentArchivedStatus,
      _ => status,
    };
    final color = status == 'active' || status == 'ready'
        ? AppColor.adminAccent
        : AppColor.adminDate;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Text(
          label,
          style: TextStyle(color: color, fontSize: AppFontSizes.size10),
        ),
      ),
    );
  }
}

class _DocumentUploadDetails {
  const _DocumentUploadDetails({
    required this.documentKey,
    required this.title,
    this.expiresOn,
  });

  final String documentKey;
  final String title;
  final DateTime? expiresOn;
}

class _DocumentUploadDialog extends StatefulWidget {
  const _DocumentUploadDialog({required this.fileName});

  final String fileName;

  @override
  State<_DocumentUploadDialog> createState() => _DocumentUploadDialogState();
}

class _DocumentUploadDialogState extends State<_DocumentUploadDialog> {
  final _title = TextEditingController();
  String _key = 'employment_contract';
  DateTime? _expiresOn;

  @override
  void initState() {
    super.initState();
    _title.text = widget.fileName.contains('.')
        ? widget.fileName.substring(0, widget.fileName.lastIndexOf('.'))
        : widget.fileName;
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _chooseExpiry() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _expiresOn ?? DateTime.now().add(const Duration(days: 365)),
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );
    if (selected != null && mounted) setState(() => _expiresOn = selected);
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) return;
    Navigator.pop(
      context,
      _DocumentUploadDetails(
        documentKey: _key,
        title: title,
        expiresOn: _expiresOn,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(HrEmployeeStrings.uploadDocument),
    content: SizedBox(
      width: AppDimensions.dialogBodyWidthLarge,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.fileName),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              initialValue: _key,
              decoration: InputDecoration(
                labelText: HrEmployeeStrings.documentType,
              ),
              items: [
                DropdownMenuItem(
                  value: 'employment_contract',
                  child: Text(HrEmployeeStrings.documentContract),
                ),
                DropdownMenuItem(
                  value: 'identity',
                  child: Text(HrEmployeeStrings.documentIdentity),
                ),
                DropdownMenuItem(
                  value: 'deduction_consent',
                  child: Text(HrEmployeeStrings.documentDeductionConsent),
                ),
                DropdownMenuItem(
                  value: 'overtime_consent',
                  child: Text(HrEmployeeStrings.documentOvertimeConsent),
                ),
                DropdownMenuItem(
                  value: 'damage_evidence',
                  child: Text(HrEmployeeStrings.documentDamageEvidence),
                ),
                DropdownMenuItem(
                  value: 'article91_notice_delivery',
                  child: Text(
                    HrEmployeeStrings.documentArticle91NoticeDelivery,
                  ),
                ),
                DropdownMenuItem(
                  value: 'labor_court_judgment',
                  child: Text(HrEmployeeStrings.documentCourtJudgment),
                ),
                DropdownMenuItem(
                  value: 'deduction_refund_payment',
                  child: Text(HrEmployeeStrings.documentRefundPayment),
                ),
                DropdownMenuItem(
                  value: 'qualification',
                  child: Text(HrEmployeeStrings.documentQualification),
                ),
                DropdownMenuItem(
                  value: 'medical',
                  child: Text(HrEmployeeStrings.documentMedical),
                ),
                DropdownMenuItem(
                  value: 'other',
                  child: Text(HrEmployeeStrings.documentOther),
                ),
              ],
              onChanged: (value) => setState(() => _key = value ?? _key),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _title,
              maxLength: 120,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: HrEmployeeStrings.documentTitle,
              ),
            ),
            OutlinedButton.icon(
              onPressed: _chooseExpiry,
              icon: const AppIcon(AppIcons.calendar01, size: AppSizes.px18),
              label: Text(
                _expiresOn == null
                    ? HrEmployeeStrings.documentExpiryOptional
                    : '${HrEmployeeStrings.documentExpires}: ${_expiresOn!.year}-'
                          '${_expiresOn!.month.toString().padLeft(2, '0')}-'
                          '${_expiresOn!.day.toString().padLeft(2, '0')}',
              ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(HrEmployeeStrings.cancel),
      ),
      FilledButton(
        onPressed: _title.text.trim().isEmpty ? null : _save,
        child: Text(HrEmployeeStrings.save),
      ),
    ],
  );
}
