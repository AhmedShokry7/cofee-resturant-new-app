import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/search/presentation/manager/search/search_cubit.dart';
import 'package:new_coffee/features/search/presentation/views/search_page.dart';
import 'package:new_coffee/shared/widgets/search_text_field.dart';

/// شريط بحث الرئيسية: النصف السفلي من الكتلة الخضراء العليا، يلي
/// الترويسة مباشرة بلا فجوة في الصفحة فيبدوان كتلة واحدة.
///
/// المربع نفسه هو [SearchTextField] التي في صفحة البحث حرفيًا —
/// الشكل والزوايا والحشو والتعبئة والأيقونة والهينت والارتفاع —
/// للقراءة فقط ولمسته تفتح صفحة البحث، حتى لا يختلف شكله في
/// الرئيسة عنه في الصفحة التي يفتحها ولا يتبدل أي شيء بينهما.
///
/// الخلفية النصف الثاني من تدرج الترويسة نفسه: تبدأ من درجته الوسطى
/// عند أعلى الكتلة وتنتهي عند أفتح درجاته في أسفلها، فتبدو الكتلة
/// الخضراء كلها تدرجًا واحدًا متواصلًا بلا خط فاصل بين الكتلتين.
class HomeSearchBar extends StatelessWidget {
  const HomeSearchBar({super.key, this.hint});

  final String? hint;

  void _openSearch(BuildContext context) {
    context.read<SearchCubit>().search('');
    Navigator.of(context).pushNamed(SearchPage.routeName);
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColor.homeHeaderMid, AppColor.homeHeaderEnd],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        // أسفل الكتلة الخضراء مستدير كزوايا مربع البحث الذي يعلوه:
        // آخر الكتلة في الصفحة، فتنتهي بزوايا ناعمة لا حافة حادة.
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(AppRadius.r24),
          bottomRight: Radius.circular(AppRadius.r24),
        ),
      ),
      // الحشو السفلي `md` هو نفسه حشو ما فوق المربع في الترويسة:
      // المسافة فوق المربع وتحته واحدة ومن توكن واحد.
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.none,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        child: Semantics(
          button: true,
          label: hint ?? S.searchHint,
          child: ExcludeSemantics(
            child: SearchTextField(
              hint: hint,
              onChanged: (_) {},
              readOnly: true,
              enableInteractiveSelection: false,
              onTap: () => _openSearch(context),
            ),
          ),
        ),
      ),
    );
  }
}
