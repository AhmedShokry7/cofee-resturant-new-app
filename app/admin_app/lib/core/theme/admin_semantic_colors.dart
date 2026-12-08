import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/theme/app_color.dart';

/// A status pair keeps its label legible on its matching container.
@immutable
class AdminStatusColors {
  const AdminStatusColors({
    required this.foreground,
    required this.container,
    required this.border,
  });

  final Color foreground;
  final Color container;
  final Color border;

  AdminStatusColors lerp(AdminStatusColors other, double t) =>
      AdminStatusColors(
        foreground: Color.lerp(foreground, other.foreground, t)!,
        container: Color.lerp(container, other.container, t)!,
        border: Color.lerp(border, other.border, t)!,
      );
}

/// Semantic status and financial colors for Admin surfaces.
///
/// Business states intentionally keep their own names even when two states
/// share a palette. That keeps the visual contract meaningful in widgets and
/// makes later brand adjustments safe and centralized.
@immutable
class AdminSemanticColors extends ThemeExtension<AdminSemanticColors> {
  const AdminSemanticColors({
    required this.success,
    required this.warning,
    required this.information,
    required this.pending,
    required this.failed,
    required this.cancelled,
    required this.refunded,
    required this.paid,
    required this.unpaid,
    required this.active,
    required this.inactive,
    required this.draft,
    required this.published,
    required this.financialPositive,
    required this.financialNegative,
  });

  final AdminStatusColors success;
  final AdminStatusColors warning;
  final AdminStatusColors information;
  final AdminStatusColors pending;
  final AdminStatusColors failed;
  final AdminStatusColors cancelled;
  final AdminStatusColors refunded;
  final AdminStatusColors paid;
  final AdminStatusColors unpaid;
  final AdminStatusColors active;
  final AdminStatusColors inactive;
  final AdminStatusColors draft;
  final AdminStatusColors published;
  final AdminStatusColors financialPositive;
  final AdminStatusColors financialNegative;

  static const AdminSemanticColors light = AdminSemanticColors(
    success: AdminStatusColors(
      foreground: Color(0xFF166534),
      container: Color(0xFFE9F7EE),
      border: Color(0xFF8DC4A0),
    ),
    warning: AdminStatusColors(
      foreground: Color(0xFF735000),
      container: Color(0xFFFFF4D6),
      border: Color(0xFFE2C26F),
    ),
    information: AdminStatusColors(
      foreground: Color(0xFF1E5A87),
      container: Color(0xFFE7F2FA),
      border: Color(0xFF94B8D0),
    ),
    pending: AdminStatusColors(
      foreground: Color(0xFF735000),
      container: Color(0xFFFFF4D6),
      border: Color(0xFFE2C26F),
    ),
    failed: AdminStatusColors(
      foreground: Color(0xFFA61B1B),
      container: Color(0xFFFDECEC),
      border: Color(0xFFE4A4A4),
    ),
    cancelled: AdminStatusColors(
      foreground: Color(0xFF475569),
      container: Color(0xFFEFF2F5),
      border: Color(0xFFB6C0CB),
    ),
    refunded: AdminStatusColors(
      foreground: Color(0xFF66418A),
      container: Color(0xFFF3ECFB),
      border: Color(0xFFBEA8D8),
    ),
    paid: AdminStatusColors(
      foreground: Color(0xFF166534),
      container: Color(0xFFE9F7EE),
      border: Color(0xFF8DC4A0),
    ),
    unpaid: AdminStatusColors(
      foreground: Color(0xFF735000),
      container: Color(0xFFFFF4D6),
      border: Color(0xFFE2C26F),
    ),
    active: AdminStatusColors(
      foreground: Color(0xFF166534),
      container: Color(0xFFE9F7EE),
      border: Color(0xFF8DC4A0),
    ),
    inactive: AdminStatusColors(
      foreground: Color(0xFF475569),
      container: Color(0xFFEFF2F5),
      border: Color(0xFFB6C0CB),
    ),
    draft: AdminStatusColors(
      foreground: Color(0xFF475569),
      container: Color(0xFFEFF2F5),
      border: Color(0xFFB6C0CB),
    ),
    published: AdminStatusColors(
      foreground: Color(0xFF166534),
      container: Color(0xFFE9F7EE),
      border: Color(0xFF8DC4A0),
    ),
    financialPositive: AdminStatusColors(
      foreground: Color(0xFF166534),
      container: Color(0xFFE9F7EE),
      border: Color(0xFF8DC4A0),
    ),
    financialNegative: AdminStatusColors(
      foreground: Color(0xFFA61B1B),
      container: Color(0xFFFDECEC),
      border: Color(0xFFE4A4A4),
    ),
  );

  static const AdminSemanticColors dark = AdminSemanticColors(
    success: AdminStatusColors(
      foreground: Color(0xFFACEBC0),
      container: Color(0xFF153926),
      border: Color(0xFF477A57),
    ),
    warning: AdminStatusColors(
      foreground: Color(0xFFFFD988),
      container: Color(0xFF443313),
      border: Color(0xFF80662D),
    ),
    information: AdminStatusColors(
      foreground: Color(0xFFA7D4F2),
      container: Color(0xFF123C5A),
      border: Color(0xFF3E7293),
    ),
    pending: AdminStatusColors(
      foreground: Color(0xFFFFD988),
      container: Color(0xFF443313),
      border: Color(0xFF80662D),
    ),
    failed: AdminStatusColors(
      foreground: Color(0xFFFFC2BC),
      container: Color(0xFF511D20),
      border: Color(0xFF8E4241),
    ),
    cancelled: AdminStatusColors(
      foreground: Color(0xFFCED6E0),
      container: Color(0xFF313B49),
      border: Color(0xFF596575),
    ),
    refunded: AdminStatusColors(
      foreground: Color(0xFFDEC5FF),
      container: Color(0xFF372747),
      border: Color(0xFF70518B),
    ),
    paid: AdminStatusColors(
      foreground: Color(0xFFACEBC0),
      container: Color(0xFF153926),
      border: Color(0xFF477A57),
    ),
    unpaid: AdminStatusColors(
      foreground: Color(0xFFFFD988),
      container: Color(0xFF443313),
      border: Color(0xFF80662D),
    ),
    active: AdminStatusColors(
      foreground: Color(0xFFACEBC0),
      container: Color(0xFF153926),
      border: Color(0xFF477A57),
    ),
    inactive: AdminStatusColors(
      foreground: Color(0xFFCED6E0),
      container: Color(0xFF313B49),
      border: Color(0xFF596575),
    ),
    draft: AdminStatusColors(
      foreground: Color(0xFFCED6E0),
      container: Color(0xFF313B49),
      border: Color(0xFF596575),
    ),
    published: AdminStatusColors(
      foreground: Color(0xFFACEBC0),
      container: Color(0xFF153926),
      border: Color(0xFF477A57),
    ),
    financialPositive: AdminStatusColors(
      foreground: Color(0xFFACEBC0),
      container: Color(0xFF153926),
      border: Color(0xFF477A57),
    ),
    financialNegative: AdminStatusColors(
      foreground: Color(0xFFFFC2BC),
      container: Color(0xFF511D20),
      border: Color(0xFF8E4241),
    ),
  );

  static AdminSemanticColors of(BuildContext context) =>
      Theme.of(context).extension<AdminSemanticColors>() ?? light;

  /// Maps established status colors to the semantic theme pairs while older
  /// feature APIs migrate from a raw `Color` argument to a status role.
  AdminStatusColors? forLegacyColor(Color color) {
    if (color == AppColor.adminAccent ||
        color == AppColor.trendPositive ||
        color == AppColor.greenColor ||
        color == AppColor.primaryColor) {
      return success;
    }
    if (color == AppColor.adminWarning ||
        color == AppColor.statusAmber ||
        color == AppColor.statusOrange) {
      return warning;
    }
    if (color == AppColor.adminInfo ||
        color == AppColor.statusBlue ||
        color == AppColor.statusIndigo) {
      return information;
    }
    if (color == AppColor.errorColor || color == AppColor.trendNegative) {
      return failed;
    }
    if (color == AppColor.statusViolet) return refunded;
    if (color == AppColor.greyColor || color == AppColor.quietNeutralInk) {
      return cancelled;
    }
    return null;
  }

  @override
  AdminSemanticColors copyWith({
    AdminStatusColors? success,
    AdminStatusColors? warning,
    AdminStatusColors? information,
    AdminStatusColors? pending,
    AdminStatusColors? failed,
    AdminStatusColors? cancelled,
    AdminStatusColors? refunded,
    AdminStatusColors? paid,
    AdminStatusColors? unpaid,
    AdminStatusColors? active,
    AdminStatusColors? inactive,
    AdminStatusColors? draft,
    AdminStatusColors? published,
    AdminStatusColors? financialPositive,
    AdminStatusColors? financialNegative,
  }) => AdminSemanticColors(
    success: success ?? this.success,
    warning: warning ?? this.warning,
    information: information ?? this.information,
    pending: pending ?? this.pending,
    failed: failed ?? this.failed,
    cancelled: cancelled ?? this.cancelled,
    refunded: refunded ?? this.refunded,
    paid: paid ?? this.paid,
    unpaid: unpaid ?? this.unpaid,
    active: active ?? this.active,
    inactive: inactive ?? this.inactive,
    draft: draft ?? this.draft,
    published: published ?? this.published,
    financialPositive: financialPositive ?? this.financialPositive,
    financialNegative: financialNegative ?? this.financialNegative,
  );

  @override
  AdminSemanticColors lerp(
    covariant ThemeExtension<AdminSemanticColors>? other,
    double t,
  ) {
    if (other is! AdminSemanticColors) return this;
    return AdminSemanticColors(
      success: success.lerp(other.success, t),
      warning: warning.lerp(other.warning, t),
      information: information.lerp(other.information, t),
      pending: pending.lerp(other.pending, t),
      failed: failed.lerp(other.failed, t),
      cancelled: cancelled.lerp(other.cancelled, t),
      refunded: refunded.lerp(other.refunded, t),
      paid: paid.lerp(other.paid, t),
      unpaid: unpaid.lerp(other.unpaid, t),
      active: active.lerp(other.active, t),
      inactive: inactive.lerp(other.inactive, t),
      draft: draft.lerp(other.draft, t),
      published: published.lerp(other.published, t),
      financialPositive: financialPositive.lerp(other.financialPositive, t),
      financialNegative: financialNegative.lerp(other.financialNegative, t),
    );
  }
}
