import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/shared/widgets/admin_color_picker.dart';

Future<String?> showVisualEditorColorPicker({
  required BuildContext context,
  required Color initialColor,
}) => showAdminColorPicker(context: context, initialColor: initialColor);

String visualEditorColorHex(Color color) {
  final rgb = color.toARGB32().toRadixString(16).padLeft(8, '0');
  return '#${rgb.substring(2).toUpperCase()}';
}

Color visualEditorParseColor(String value) {
  final hex = value.trim().replaceFirst('#', '');
  final parsed = int.tryParse(hex, radix: 16);
  if (parsed == null) return AppColor.primaryColor;
  return Color(hex.length == 8 ? parsed : 0xFF000000 | parsed);
}
