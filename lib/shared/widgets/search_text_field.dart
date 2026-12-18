import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/shared/widgets/search_pill.dart';

/// Search input styled with [SearchPill], so the search page and the Home bar
/// cannot drift apart.
class SearchTextField extends StatelessWidget {
  const SearchTextField({
    super.key,
    required this.onChanged,
    this.controller,
    this.hint,
    this.textInputAction = TextInputAction.search,
    this.readOnly = false,
    this.onTap,
    this.enableInteractiveSelection = true,
  });

  final ValueChanged<String> onChanged;
  final TextEditingController? controller;
  final String? hint;
  final TextInputAction textInputAction;

  /// للقراءة فقط: يعرض الحقل نفسه بلا تحرير ولا لوحة مفاتيح
  /// (مدخل الرئيسية الذي يفتح صفحة البحث عند لمسه)، فيبقى الشكل
  /// والهينت والارتفاع لصفحة البحث حرفيًا.
  final bool readOnly;
  final VoidCallback? onTap;
  final bool enableInteractiveSelection;

  @override
  Widget build(BuildContext context) {
    // Keep the entered text and placeholder on the one lead-grey role
    // ([AppColor.inputTextColor]) so every input field reads the same.
    final textStyle = AppFonts.regular16(context)
        .copyWith(color: AppColor.inputTextColor);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(SearchPill.radius()),
      borderSide: BorderSide.none,
    );
    return TextField(
      spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
      controller: controller,
      onChanged: onChanged,
      readOnly: readOnly,
      onTap: onTap,
      enableInteractiveSelection: enableInteractiveSelection,
      showCursor: readOnly ? false : null,
      textInputAction: textInputAction,
      style: textStyle,
      cursorColor: AppColor.greyColor,
      decoration: InputDecoration(
        hintText: hint ?? S.searchHint,
        hintStyle: AppFonts.regular14(context)
            .copyWith(color: AppColor.inputTextColor),
        prefixIcon: SearchPill.icon(),
        filled: true,
        fillColor: AppColor.lightGreyColor,
        contentPadding: SearchPill.padding(),
        border: border,
        enabledBorder: border,
        focusedBorder: border,
      ),
    );
  }
}
