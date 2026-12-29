import 'package:material_ui/material_ui.dart';
import 'package:toastification/toastification.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_theme.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';

/// Durations used by every transient Admin notification.
abstract final class AdminToastDurations {
  static const success = Duration(seconds: 3);
  static const info = Duration(seconds: 4);
  static const warning = Duration(seconds: 5);
  static const error = Duration(seconds: 6);
  static const action = Duration(seconds: 6);

  /// نافذة التراجع عن الحذف: يظهر زر «تراجع» طوال المدة ولا يُنفَّذ الحذف
  /// على الخادم إلا بانتهائها.
  static const undoDelete = Duration(seconds: 10);
}

/// Shared Admin toast API. It can be called by widgets or Cubits without a
/// BuildContext because [AdminApp] installs [ToastificationWrapper].
abstract final class AdminToastification {
  @visibleForTesting
  static bool disableAutoCloseForTests = false;

  static ToastificationItem success(
    String message, {
    BuildContext? context,
    Duration? autoCloseDuration,
  }) => showText(
    message,
    context: context,
    type: ToastificationType.success,
    autoCloseDuration: autoCloseDuration,
  );

  static ToastificationItem error(
    String message, {
    BuildContext? context,
    Duration? autoCloseDuration,
  }) => showText(
    message,
    context: context,
    type: ToastificationType.error,
    autoCloseDuration: autoCloseDuration,
  );

  static ToastificationItem warning(
    String message, {
    BuildContext? context,
    Duration? autoCloseDuration,
  }) => showText(
    message,
    context: context,
    type: ToastificationType.warning,
    autoCloseDuration: autoCloseDuration,
  );

  static ToastificationItem info(
    String message, {
    BuildContext? context,
    Duration? autoCloseDuration,
  }) => showText(
    message,
    context: context,
    type: ToastificationType.info,
    autoCloseDuration: autoCloseDuration,
  );

  static ToastificationItem showText(
    String message, {
    BuildContext? context,
    ToastificationType type = ToastificationType.info,
    Duration? autoCloseDuration,
  }) => _show(
    Text(message),
    context: context,
    type: type,
    autoCloseDuration: _resolveDuration(autoCloseDuration, type),
  );

  /// Adapts existing message content and actions to the shared toast layout.
  static ToastificationItem fromSnackBar(
    SnackBar snackBar, {
    BuildContext? context,
    ToastificationType? type,
  }) {
    final resolvedType = type ?? _typeFor(snackBar);
    return _show(
      snackBar.content,
      context: context,
      type: resolvedType,
      autoCloseDuration: _durationFromSnackBar(snackBar, resolvedType),
      action: snackBar.action,
    );
  }

  static void dismissAll() => toastification.dismissAll();

  static ToastificationItem _show(
    Widget content, {
    BuildContext? context,
    required ToastificationType type,
    required Duration autoCloseDuration,
    SnackBarAction? action,
  }) {
    final isDark = context?.mounted == true
        ? Theme.of(context!).brightness == Brightness.dark
        : _systemIsDark;
    final accent = _accentFor(type);
    final resolvedDuration = disableAutoCloseForTests
        ? null
        : autoCloseDuration;
    return toastification.show(
      context: context?.mounted == true ? context : null,
      alignment: AlignmentDirectional.topCenter,
      direction: AppLocale.instance.textDirection,
      type: type,
      style: ToastificationStyle.flat,
      title: content,
      autoCloseDuration: resolvedDuration,
      animationDuration: AppMotion.normal,
      primaryColor: accent,
      backgroundColor: isDark ? AppColor.darkSurface : AppColor.whiteColor,
      foregroundColor: isDark ? AppColor.darkText : AppColor.adminHeading,
      borderSide: BorderSide(
        color: isDark ? AppColor.darkBorder : AppColor.adminCardBorder,
      ),
      borderRadius: BorderRadius.circular(AppRadius.xl),
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      margin: EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.sm,
      ),
      showIcon: true,
      showProgressBar: resolvedDuration != null,
      closeButton: ToastCloseButton(
        showType: CloseButtonShowType.always,
        buttonBuilder: (context, onClose) {
          final closeButton = IconButton(
            tooltip: S.close,
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded),
          );
          if (action == null) return closeButton;
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton(
                onPressed: () {
                  onClose();
                  action.onPressed();
                },
                child: Text(action.label),
              ),
              closeButton,
            ],
          );
        },
      ),
      closeOnClick: false,
      pauseOnHover: true,
      dragToClose: true,
    );
  }

  static bool get _systemIsDark {
    final mode = AppTheme.instance.mode;
    if (mode == AppThemeMode.dark) return true;
    if (mode == AppThemeMode.light) return false;
    return WidgetsBinding.instance.platformDispatcher.platformBrightness ==
        Brightness.dark;
  }

  static Duration _durationFromSnackBar(
    SnackBar snackBar,
    ToastificationType type,
  ) {
    const defaultSnackBarDuration = Duration(seconds: 4);
    final requested = snackBar.duration;
    if (requested > Duration.zero && requested != defaultSnackBarDuration) {
      return requested;
    }
    if (snackBar.persist || snackBar.action != null) {
      return AdminToastDurations.action;
    }
    return _durationFor(type);
  }

  static Duration _durationFor(ToastificationType type) {
    if (type == ToastificationType.success) return AdminToastDurations.success;
    if (type == ToastificationType.warning) return AdminToastDurations.warning;
    if (type == ToastificationType.error) return AdminToastDurations.error;
    return AdminToastDurations.info;
  }

  static Duration _resolveDuration(
    Duration? requested,
    ToastificationType type,
  ) => requested == null || requested <= Duration.zero
      ? _durationFor(type)
      : requested;

  static ToastificationType _typeFor(SnackBar snackBar) {
    if (snackBar.backgroundColor == AppColor.errorColor) {
      return ToastificationType.error;
    }
    final content = snackBar.content;
    final message = switch (content) {
      Text(:final data, :final textSpan) =>
        data ?? textSpan?.toPlainText() ?? '',
      RichText(:final text) => text.toPlainText(),
      _ => '',
    }.toLowerCase();
    if (_errorMessage.hasMatch(message)) return ToastificationType.error;
    if (_warningMessage.hasMatch(message)) return ToastificationType.warning;
    if (_successMessage.hasMatch(message)) return ToastificationType.success;
    return ToastificationType.info;
  }

  static Color _accentFor(ToastificationType type) {
    if (type == ToastificationType.success) return AppColor.adminStatusSafe;
    if (type == ToastificationType.warning) return AppColor.adminStatusCaution;
    if (type == ToastificationType.error) return AppColor.errorColor;
    return AppColor.adminInfo;
  }

  static final _errorMessage = RegExp(
    r'failed|failure|error|invalid|unable|cannot|could not|not found|rejected|refused|denied|try again|فشل|خطأ|تعذر|تعذّر|غير صالح|غير صحيح|لا يمكن|لم يتم|غير متاح|مرفوض|رفض',
  );
  static final _warningMessage = RegExp(r'warning|caution|تنبيه|تحذير|انتبه');
  static final _successMessage = RegExp(
    r'saved|added|updated|created|deleted|success|done|copied|sent|applied|completed|restored|removed|invited|تم|حفظ|محفوظ|أضيف|نجاح|إرسال|نسخ|تحديث|حذف',
  );
}

/// Transitional adapter for existing ScaffoldMessenger call sites.
extension AdminToastificationMessenger on ScaffoldMessengerState {
  ToastificationItem? showAppToast(SnackBar snackBar) {
    if (ToastificationConfigProvider.maybeOf(context) == null) {
      showSnackBar(snackBar);
      return null;
    }
    return AdminToastification.fromSnackBar(snackBar);
  }

  void dismissAppToasts() => AdminToastification.dismissAll();
}
