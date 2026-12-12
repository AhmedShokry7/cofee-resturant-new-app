import 'package:new_coffee/core/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/features/design/data/model/published_design.dart';

/// طبقة المقاس والمظهر المشتركة لأقسام مستند التصميم.
///
/// تُقرأ من خصائص القسم نفسها فلا تحفظ في مكان ثانٍ: الخاصية الغائبة تعني
/// «كما هو» — لا قياس ولا خلفية ولا حدّ — فيبقى الرسم يوم النشر مطابقًا
/// لما كان عليه حرفيًا حين لم يلمس الموظف هذه الخصائص.
///
/// تطبيقها من الخارج إلى الداخل: الهامش، ثم المقاس والحدود المعلنة، ثم
/// الخلفية/الحدّ/الظل، ثم الحشو، ثم نسبة العرض إلى الارتفاع، ثم الشفافية.
/// القصّ يغلّف الصورة أو اللوحة كي لا يخرج المحتوى عنها؛ `Flex` لا يُطبَّق
/// هنا عمدًا: أبناء `ListView` بلا ارتفاع محدود فالمرونة داخل عمود تمرير
/// خطأ تخطيطي — موضعه الوحيد الصفّ (`section.row`) الذي يغلّف أبناءه بـ
/// `Expanded` عند طلب المرونة.
class DesignSectionChrome extends StatelessWidget {
  const DesignSectionChrome({
    super.key,
    required this.section,
    required this.child,
  });

  final PublishedSection section;
  final Widget child;

  static bool needsChrome(PublishedSection section) {
    const keys = [
      'width',
      'minWidth',
      'maxWidth',
      'height',
      'minHeight',
      'maxHeight',
      'padTop',
      'padBottom',
      'padLeft',
      'padRight',
      'marginTop',
      'marginBottom',
      'marginLeft',
      'marginRight',
      'backgroundColor',
      'borderColor',
      'borderWidth',
      'radiusTL',
      'radiusTR',
      'radiusBL',
      'radiusBR',
      'shadowColor',
      'shadowOffsetX',
      'shadowOffsetY',
      'shadowBlur',
      'opacity',
      'aspectRatio',
    ];
    for (final key in keys) {
      final value = section.properties[key];
      if (value is num || (value is String && value.trim().isNotEmpty)) {
        return true;
      }
    }
    return false;
  }

  /// أقسام يرسمها التطبيق بمكوّناتها الحقيقية بهندستها الخاصة —
  /// الترويسة والبحث كتلة خضراء واحدة بعرض الشاشة، والبانران بارتفاع
  /// شرائحهما — فلا يفرض عليها المستند نسبة أبعاد ولا مقاسًا هيكليًا.
  static bool _ownsGeometry(String type) =>
      type == DesignWidgetTypes.header ||
      type == DesignWidgetTypes.searchBar ||
      type == DesignWidgetTypes.bannerCarousel ||
      type == DesignWidgetTypes.promoBanner;

  Color? _hexColor(String? hex) {
    if (hex == null || hex.isEmpty) return null;
    final trimmed = hex.trim();
    final value = int.tryParse(trimmed.replaceFirst('#', ''), radix: 16);
    if (value == null) return null;
    return trimmed.replaceFirst('#', '').length == 8
        ? Color(value)
        : Color(0xFF000000 | value);
  }

  @override
  Widget build(BuildContext context) {
    Widget current = child;
    if (!needsChrome(section)) return current;

    // الشفافية أولًا حتى يُحسب كل ما تحتها معتمًا كأثر بصري واحد.
    final opacity = section.numberProperty('opacity');
    if (opacity != null && (opacity < 0 || opacity > 1)) {
      // قيمة خارج [0,1] لا تُطبَّق: توليد ظلّ بلا محتوى أسوأ من تجاهلها.
    } else if (opacity != null) {
      current = Opacity(opacity: opacity, child: current);
    }

    // الأقسام التي تملك هندستها بنفسها (الترويسة والبحث والبانران)
    // لا تُفرض عليها نسبة أبعاد ولا مقاس هيكلي من المستند: قيم شاردة
    // محفوظة في المستند (نسبة 10 مثلًا) كانت تسحق مربع البحث إلى
    // عُشر عرضه في الصفحة المحمّلة بينما يظهر سليمًا في شاشة
    // التحميل التي لا تمر بهذه الطبقة، فيبدو مربعان مختلفان.
    final ownsGeometry = _ownsGeometry(section.type);
    final aspectRatio = section.numberProperty('aspectRatio');
    if (!ownsGeometry && aspectRatio != null && aspectRatio > 0) {
      current = AspectRatio(aspectRatio: aspectRatio, child: current);
    }

    final padLeft = section.numberProperty('padLeft');
    final padRight = section.numberProperty('padRight');
    final padTop = section.numberProperty('padTop');
    final padBottom = section.numberProperty('padBottom');
    if (padLeft != null ||
        padRight != null ||
        padTop != null ||
        padBottom != null) {
      current = Padding(
        padding: EdgeInsets.only(
          left: padLeft ?? AppSpacing.none,
          right: padRight ?? AppSpacing.none,
          top: padTop ?? AppSpacing.none,
          bottom: padBottom ?? AppSpacing.none,
        ),
        child: current,
      );
    }

    final background = _hexColor(section.property('backgroundColor'));
    final borderColor = _hexColor(section.property('borderColor'));
    final borderWidth = section.numberProperty('borderWidth');
    final hasRadius =
        section.properties.containsKey('radiusTL') ||
        section.properties.containsKey('radiusTR') ||
        section.properties.containsKey('radiusBL') ||
        section.properties.containsKey('radiusBR');
    if (background != null ||
        borderColor != null ||
        hasRadius ||
        section.properties.containsKey('shadowColor')) {
      final tl = section.numberProperty('radiusTL') ?? 0;
      final tr = section.numberProperty('radiusTR') ?? 0;
      final bl = section.numberProperty('radiusBL') ?? 0;
      final br = section.numberProperty('radiusBR') ?? 0;
      final radius = BorderRadius.only(
        topLeft: Radius.circular(tl),
        topRight: Radius.circular(tr),
        bottomLeft: Radius.circular(bl),
        bottomRight: Radius.circular(br),
      );
      final shadowColor = _hexColor(section.property('shadowColor'));
      final decoration = BoxDecoration(
        color: background,
        borderRadius: radius,
        // حدّ بلا لون لا يُرسم: قيمة سمك وحيدة محفوظة في المستند
        // كانت تتحول إلى إطار أسود سميك حول القسم لم يطلبه أحد.
        border: borderColor != null
            ? Border.all(color: borderColor, width: borderWidth ?? AppSizes.px1)
            : null,
        boxShadow: shadowColor == null
            ? null
            : AppShadows.custom(
                color: shadowColor,
                offset: Offset(
                  section.numberProperty('shadowOffsetX') ?? AppSpacing.none,
                  section.numberProperty('shadowOffsetY') ?? AppSizes.px2,
                ),
                blurRadius:
                    section.numberProperty('shadowBlur') ?? AppSizes.px8,
              ),
      );
      current = DecoratedBox(decoration: decoration, child: current);
      // القصّ يغلّف حين توجد زوايا أو حدّ أو ظلّ: محتوى يخرج عن الخلفية
      // الملوّنة يمزّق الشكل الذي طلبه الموظف.
      if (hasRadius || borderColor != null) {
        current = ClipRRect(borderRadius: radius, child: current);
      }
    }

    // الأقسام مالكة الهندسة (الترويسة والبحث والبانران) تُدار مقاساتها
    // من مكوّناتها الحقيقية وخصائصها المختصة (`height` البانر مثلًا
    // يقرأها قسم البانر نفسه): تكبيرها هنا يضاعف الارتفاع أو يسحقه
    // ويخرج الشكل عن إطاره، كما فعلت قيمة `height` الشاردة بمربع
    // البحث في المستند المنشور.
    final width = section.numberProperty('width');
    final height = section.numberProperty('height');
    final minWidth = section.numberProperty('minWidth');
    final maxWidth = section.numberProperty('maxWidth');
    final minHeight = section.numberProperty('minHeight');
    final maxHeight = section.numberProperty('maxHeight');
    if (!ownsGeometry &&
        (width != null ||
            height != null ||
            minWidth != null ||
            maxWidth != null ||
            minHeight != null ||
            maxHeight != null)) {
      current = ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: minWidth ?? 0,
          maxWidth: maxWidth ?? double.infinity,
          minHeight: minHeight ?? 0,
          maxHeight: maxHeight ?? double.infinity,
        ),
        child: SizedBox(width: width, height: height, child: current),
      );
    }

    final mLeft = section.numberProperty('marginLeft');
    final mRight = section.numberProperty('marginRight');
    final mTop = section.numberProperty('marginTop');
    final mBottom = section.numberProperty('marginBottom');
    if (mLeft != null || mRight != null || mTop != null || mBottom != null) {
      current = Padding(
        padding: EdgeInsets.only(
          left: mLeft ?? AppSpacing.none,
          right: mRight ?? AppSpacing.none,
          top: mTop ?? AppSpacing.none,
          bottom: mBottom ?? AppSpacing.none,
        ),
        child: current,
      );
    }
    return current;
  }
}
