import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/preview/preview_section.dart';
import 'package:new_coffee/features/categories/presentation/views/widgets/category_body.dart';
import 'package:new_coffee/features/categories/presentation/views/widgets/category_tabs.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/design_sections.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/design_section_chrome.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_section.dart';

/// أقسام مستند التصنيفات بترتيبها المنشور، وسقط منها ما لا يعرفه الهاتف.
///
/// القاعدة نفسها التي ترسم بها الصفحة الرئيسية من المستند: عقدة لا يعرفها
/// الهاتف تُترك، وفقرٌ خفي لا يحجز مكانه. الفرق الوحيد: قسم `category_list`
/// في هذا المستند هو **متصفّح التصنيفات التفاعلي نفسه** (تبويبات + منتجات
/// التصنيف)، لا شريط تصنيفات مصغّر — فهو عنصر الشاشة الثابت، وموضعه في
/// المستند يحدّد ماذا يليه: المحتوى الحر يُرسم فوقه، والمتصفّح يملأ ما بقي
/// من الشاشة أينما وُجد.
///
/// قائمة فارغة تعني أن المستند لا يحمل صفحة تصنيفات تُرسم — لا أن الصفحة
/// فارغة: الشاشة ترسم عندئذ ما كُتب في مصدرها.
List<Widget> buildCategoriesDocumentSections(List<PublishedSection> document) =>
    <Widget>[
      for (final section in document)
        // CategoryBody already renders the products for the selected tab.
        // A generic productGrid here creates a second, unbounded grid above
        // that body and makes the page's Column overflow on phone screens.
        if (section.visible &&
            section.type != DesignWidgetTypes.categoryList &&
            section.type != DesignWidgetTypes.productGrid)
          if (DesignSectionRenderers.build(section, pageId: 'categories')
              case Widget widget)
            previewSectionWrap(
              section,
              pageId: 'categories',
              child: HomeSection(
                child: DesignSectionChrome(section: section, child: widget),
              ),
            ),
    ];

/// The catalog owns its tabs and product list. Only the extras above the
/// browser should scroll when editors add large images or longer headings.
class CategoryDesignHeader extends StatelessWidget {
  const CategoryDesignHeader({
    super.key,
    required this.sections,
    required this.title,
  });
  final List<PublishedSection> sections;
  final Widget title;

  @override
  Widget build(BuildContext context) {
    final tabs = sections
        .where((s) => s.type == DesignWidgetTypes.categoryList)
        .firstOrNull;
    final extras = buildCategoriesDocumentSections(sections);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (tabs?.flagProperty('showTitle', fallback: true) != false) title,
        if (tabs == null)
          const CategoryTabs()
        else if (tabs.visible)
          previewSectionWrap(
            tabs,
            pageId: 'categories',
            child: DesignSectionChrome(
              section: tabs,
              child: const CategoryTabs(),
            ),
          ),
        ...extras,
      ],
    );
  }
}

/// هل المستند يحمل عنصر تصفّح التصنيفات ظاهرًا؟ غيابه يعني أن الموظف حذفه،
/// فتُلحق الشاشة بمتصفّحها بعد المحتوى المرسم — لا تسأل الزبون أين منتجاته.
bool categoriesDocumentHasBrowser(List<PublishedSection> document) =>
    document.any(
      (section) =>
          section.type == DesignWidgetTypes.categoryList && section.visible,
    );

/// المتصفّح التفاعلي (تبويبات + منتجات) داخل تركيب المستند: يملأ ما بقي من
/// الشاشة، ويُغلف بغلاف التحديد في وضع المعاينة.
///
/// غلاف المعاينة يقوم على GestureDetector، وExpanded لا يجوز أن يمرّ من
/// تحت غلاف غير Flex — لذا الغلاف داخل الـ Expanded لا خارجه: خارج
/// المعاينة الغلاف زائل والتركيب كما هو، وداخلها يبقى الـ Expanded طفلًا
/// مباشرًا للعمود الخارجي فلا تنهار الصفحة كلها في وضع المعاينة.
Widget buildCategoriesDocumentBrowser(List<PublishedSection> document) {
  final node = document.firstWhere(
    (section) => section.type == DesignWidgetTypes.categoryList,
    orElse: () => const PublishedSection(
      id: 'categories_browser',
      type: DesignWidgetTypes.categoryList,
    ),
  );
  return Expanded(
    child: previewSectionWrap(
      node,
      pageId: 'categories',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: const [
          CategoryTabs(),
          Expanded(child: CategoryBody()),
        ],
      ),
    ),
  );
}
