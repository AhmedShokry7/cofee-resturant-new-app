import 'dart:async';

import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:admin_app/core/error/admin_error_message.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';

/// Shows the failure of an action to the admin, replacing the last message.
void showErrorSnackBar(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.dismissAppToasts();
  messenger.showAppToast(
    SnackBar(content: Text(message), backgroundColor: AppColor.errorColor),
  );
}

/// حذفًا مؤجلًا واحدًا تحت الانتظار: زر «تراجع» في التنبيه يلغيه، وانتهاء
/// النافذة ينفّذه. لا يوجد إلا حذف مؤجل واحد في الوقت نفسه؛ بدء حذف جديد
/// يسلّم السابق فورًا حتى لا تضيع نافذة تراجعه بصمت.
class _PendingUndoableDelete {
  _PendingUndoableDelete({
    required this.onCommit,
    required this.onCommitError,
    required this.onUndo,
    required this.onSettled,
    required this.duration,
  });

  final Future<void> Function() onCommit;
  final void Function(Object error) onCommitError;
  final VoidCallback? onUndo;
  final VoidCallback? onSettled;
  final Duration duration;

  Timer? _timer;
  bool _settled = false;

  void start() {
    _timer = Timer(duration, commitNow);
  }

  Future<void> commitNow() async {
    if (_settled) return;
    _settled = true;
    _timer?.cancel();
    if (identical(_pendingUndoableDelete, this)) {
      _pendingUndoableDelete = null;
    }
    try {
      await onCommit();
    } catch (error) {
      onCommitError(error);
    } finally {
      onSettled?.call();
    }
  }

  void undo() {
    if (_settled) return;
    _settled = true;
    _timer?.cancel();
    if (identical(_pendingUndoableDelete, this)) {
      _pendingUndoableDelete = null;
    }
    onUndo?.call();
    onSettled?.call();
  }
}

_PendingUndoableDelete? _pendingUndoableDelete;

/// يجدول حذفًا قابلًا للتراجع: يعرض تنبيه «تم الحذف» مع زر تراجع لمدة
/// [AdminToastDurations.undoDelete] ولا يستدعي [onCommit] (الكتابة على
/// الخادم) إلا بانتهائها، فيكفي التراجع لإلغاء العملية كلها قبل أن تحدث.
/// أي خطأ يرميه [onCommit] يُعرض برسالة خطأ عند التنفيذ الفعلي.
void showUndoableDelete(
  BuildContext context, {
  required String deletedMessage,
  required Future<void> Function() onCommit,
  void Function(Object error)? onCommitError,
  VoidCallback? onUndo,
  VoidCallback? onSettled,
  Duration duration = AdminToastDurations.undoDelete,
}) {
  final messenger = ScaffoldMessenger.of(context);
  final pending = _PendingUndoableDelete(
    onCommit: onCommit,
    onCommitError:
        onCommitError ??
        (error) {
          messenger.dismissAppToasts();
          messenger.showAppToast(
            SnackBar(
              content: Text(adminErrorMessage(error)),
              backgroundColor: AppColor.errorColor,
            ),
          );
        },
    onUndo: onUndo,
    onSettled: onSettled,
    duration: duration,
  );
  final previous = _pendingUndoableDelete;
  _pendingUndoableDelete = pending;
  messenger.dismissAppToasts();
  messenger.showAppToast(
    SnackBar(
      content: Text(deletedMessage),
      duration: duration,
      action: SnackBarAction(label: S.undo, onPressed: pending.undo),
    ),
  );
  pending.start();
  unawaited(previous?.commitNow());
}

/// Asks the admin to confirm a deletion in a dialog, then runs it. With
/// [deletedMessage] the deletion is scheduled undoably instead: الحذف نفسه
/// لا يُنفَّذ إلا بعد انتهاء نافذة التراجع.
Future<void> showConfirmDeleteDialog(
  BuildContext context, {
  required String message,
  required Future<void> Function() onConfirm,
  String? deletedMessage,
}) {
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(S.confirmDeletionTitle),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(S.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: FilledButton.styleFrom(
            backgroundColor: AppColor.errorColor,
            foregroundColor: AppColor.whiteColor,
          ),
          child: Text(S.delete),
        ),
      ],
    ),
  ).then((confirmed) {
    if (confirmed != true || !context.mounted) return;
    if (deletedMessage != null) {
      showUndoableDelete(
        context,
        deletedMessage: deletedMessage,
        onCommit: onConfirm,
      );
    } else {
      onConfirm();
    }
  });
}

/// The confirmation text of a deletion, in the language of the panel.
String deleteConfirmationText(String nameAr, String nameEn) {
  return AppLocale.instance.isArabic
      ? 'هل تريد حذف "$nameAr"؟'
      : 'Do you want to delete "$nameEn"?';
}

/// Asks the admin to confirm a bulk deletion, runs it, then reports how many
/// records went and how many stayed selected after a failure. With
/// [totalCount] the deletion is scheduled undoably.
Future<void> confirmBulkDelete(
  BuildContext context, {
  required String title,
  required String message,
  required Future<({int deleted, int failed})> Function() onDelete,
  required String Function(int deleted) deletedMessage,
  required String Function(int failed) partialMessage,
  int? totalCount,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(S.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: FilledButton.styleFrom(
            backgroundColor: AppColor.errorColor,
            foregroundColor: AppColor.whiteColor,
          ),
          child: Text(S.delete),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;

  if (totalCount != null) {
    showUndoableDelete(
      context,
      deletedMessage: deletedMessage(totalCount),
      onCommit: () async {
        final outcome = await onDelete();
        if (!context.mounted || outcome.failed == 0) return;
        showErrorSnackBar(context, partialMessage(outcome.failed));
      },
    );
    return;
  }

  final outcome = await onDelete();
  if (!context.mounted) return;

  final messenger = ScaffoldMessenger.of(context);
  messenger.dismissAppToasts();
  if (outcome.failed == 0) {
    messenger.showAppToast(
      SnackBar(content: Text(deletedMessage(outcome.deleted))),
    );
  } else {
    messenger.showAppToast(
      SnackBar(
        content: Text(partialMessage(outcome.failed)),
        backgroundColor: AppColor.errorColor,
      ),
    );
  }
}
