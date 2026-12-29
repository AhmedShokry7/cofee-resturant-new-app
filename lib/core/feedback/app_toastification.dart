import 'package:material_ui/material_ui.dart';
import 'package:toastification/toastification.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';

/// Shared timing contract for transient customer notifications.
abstract final class AppToastDurations {
  static const success = MotionTokens.messageHold;
  static const info = Duration(seconds: 4);
  static const warning = Duration(seconds: 5);
  static const error = Duration(seconds: 6);
  static const action = Duration(seconds: 6);
}

/// One entry point for customer toasts, usable from widgets and Cubits.
///
/// The app root installs [ToastificationWrapper], so methods without a
/// [BuildContext] are safe after app startup.
abstract final class AppToastification {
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

  /// Converts existing message content into a toast while keeping its action
  /// and explicit display duration. This is the compatibility path used during
  /// the app-wide migration from ScaffoldMessenger.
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
      animationDuration: MotionTokens.stateChange,
      primaryColor: accent,
      backgroundColor: AppColor.cardSurface,
      foregroundColor: AppColor.textPrimary,
      borderSide: BorderSide(color: AppColor.borderColor),
      borderRadius: BorderRadius.circular(AppRadius.r24),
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
          final closeButton = CustomIconButton(
            tooltip: AppLocale.instance.isArabic ? 'إغلاق' : 'Close',
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded),
          );
          if (action == null) return closeButton;
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CustomTextButton(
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
      // toastification's drag listener pauses/starts its timer on every
      // pointer down/up. If the toast is dismissed while a touch is active,
      // the pointer-up callback can hit the disposed timer notifier.
      // Toasts still have an explicit close button and their normal timeout.
      dragToClose: false,
    );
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
      return AppToastDurations.action;
    }
    return _durationFor(type);
  }

  static Duration _durationFor(ToastificationType type) {
    if (type == ToastificationType.success) return AppToastDurations.success;
    if (type == ToastificationType.warning) return AppToastDurations.warning;
    if (type == ToastificationType.error) return AppToastDurations.error;
    return AppToastDurations.info;
  }

  static Duration _resolveDuration(
    Duration? requested,
    ToastificationType type,
  ) => requested == null || requested <= Duration.zero
      ? _durationFor(type)
      : requested;

  static ToastificationType _typeFor(SnackBar snackBar) {
    if (snackBar.backgroundColor == AppColor.errorColor ||
        snackBar.backgroundColor == AppColor.errorColorDeep) {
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
    if (type == ToastificationType.success) return AppColor.successColorDeep;
    if (type == ToastificationType.warning) return AppColor.brandGold;
    if (type == ToastificationType.error) return AppColor.errorColor;
    return AppColor.primaryColor;
  }

  static final _errorMessage = RegExp(
    r'failed|failure|error|invalid|unable|cannot|could not|not found|rejected|denied|try again|فشل|خطأ|تعذر|تعذّر|غير صالح|غير صحيح|لا يمكن|لم يتم|غير متاح',
  );
  static final _warningMessage = RegExp(r'warning|caution|تنبيه|تحذير|انتبه');
  static final _successMessage = RegExp(
    r'saved|added|updated|created|deleted|success|done|copied|sent|applied|completed|restored|removed|invited|تم|حفظ|محفوظ|أضيف|نجاح|إرسال|نسخ|تحديث|حذف',
  );
}

/// Transitional call-site adapter: all visible messages render through
/// Toastification, never through ScaffoldMessenger's snack bar queue.
extension AppToastificationMessenger on ScaffoldMessengerState {
  ToastificationItem showAppToast(SnackBar snackBar) =>
      AppToastification.fromSnackBar(snackBar);

  void dismissAppToasts() => AppToastification.dismissAll();
}
