import 'dart:convert';

import 'package:admin_app/features/visual_editor/presentation/widgets/studio_dialog_widgets.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/locale/app_strings.dart';

import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/error/admin_error_log.dart';
import 'package:admin_app/features/visual_editor/presentation/manager/visual_editor_cubit.dart';

Future<void> showVisualEditorJsonEditor(
  BuildContext context,
  VisualEditorCubit cubit,
) => showDialog<void>(context: context, builder: (_) => _SourceDialog(cubit));

class _SourceDialog extends StatefulWidget {
  const _SourceDialog(this.cubit);
  final VisualEditorCubit cubit;
  @override
  State<_SourceDialog> createState() => _SourceDialogState();
}

class _SourceDialogState extends State<_SourceDialog> {
  late final controller = TextEditingController(
    text: const JsonEncoder.withIndent('  ')
        .convert(widget.cubit.currentDesignDocument),
  );
  String? error;
  String syntaxError(FormatException exception) {
    final offset = exception.offset;
    final line = offset == null
        ? null
        : controller.text.substring(0, offset).split('\n').length;
    return line == null ? S.studioInvalidJson : S.studioJsonLine(line);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    insetPadding: const EdgeInsets.all(AppSpacing.md),
    title: StudioDialogHeading(AppIcons.edit01, S.studioJson),
    content: SizedBox(
      width: AppDimensions.dialogSheetWidth,
      height: 560,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'JSON',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
              TextButton.icon(
                icon: const Icon(AppIcons.edit01, size: AppSizes.px16),
                label: Text(S.studioFormat),
                onPressed: () {
                  try {
                    final formatted = const JsonEncoder.withIndent('  ')
                        .convert(jsonDecode(controller.text));
                    setState(() {
                      controller.text = formatted;
                      error = null;
                    });
                  } on FormatException catch (exception) {
                    setState(() => error = syntaxError(exception));
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: TextField(
              controller: controller,
              textDirection: TextDirection.ltr,
              autocorrect: false,
              enableSuggestions: false,
              onChanged: (_) {
                if (error != null) setState(() => error = null);
              },
              expands: true,
              minLines: null,
              maxLines: null,
              textAlignVertical: TextAlignVertical.top,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.all(12),
              ),
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: 8),
            Text(
              error!,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(S.cancel),
      ),
      FilledButton(
        onPressed: () {
          try {
            final decoded = jsonDecode(controller.text);
            if (decoded is! Map) {
              setState(() => error = S.studioObjectRequired);
              return;
            }
            final validation = widget.cubit.importDesignDocument(
              Map<String, dynamic>.from(decoded),
            );
            if (validation != null) {
              setState(() => error = '${S.studioInvalidDesign} — $validation');
              return;
            }
            Navigator.pop(context);
          } on FormatException catch (exception) {
            setState(() => error = syntaxError(exception));
          } catch (exception) {
            logAdminError(
              operation: 'visual_editor.import_design',
              error: exception,
            );
            setState(() => error = S.studioApplyFailed);
          }
        },
        child: Text(S.studioPreviewJson),
      ),
    ],
  );
}
