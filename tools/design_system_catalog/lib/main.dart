import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/custom_text_form_field.dart';
import 'package:widgetbook/widgetbook.dart';

void main() => runApp(const DesignCatalog());

class DesignCatalog extends StatelessWidget {
  const DesignCatalog({super.key});

  @override
  Widget build(BuildContext context) => Widgetbook.material(
    appBuilder: (context, child) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeClass.light(),
      home: Scaffold(body: child),
    ),
    directories: [
      WidgetbookFolder(
        name: 'Ghem & Sohob',
        children: [
          WidgetbookComponent(
            name: 'CustomBtn',
            useCases: [
              _button('Normal', 'متابعة', 'Continue'),
              _button('Pressed · interactive', 'متابعة', 'Continue'),
              _button('Disabled', 'متابعة', 'Continue', enabled: false),
              _button('Loading', 'جارٍ التحميل', 'Loading', loading: true),
              _button(
                'Error',
                'تعذّر الإكمال',
                'Could not continue',
                variant: BtnVariant.destructive,
              ),
              _button(
                'Success',
                'تم بنجاح',
                'Completed',
                variant: BtnVariant.secondary,
              ),
            ],
          ),
          WidgetbookComponent(
            name: 'CustomTextFormField',
            useCases: [
              _field('Normal', 'البريد الإلكتروني', 'Email address'),
              _field(
                'Focused',
                'البريد الإلكتروني',
                'Email address',
                focused: true,
              ),
              _field(
                'Read only',
                'البريد الإلكتروني',
                'Email address',
                readOnly: true,
              ),
              _field(
                'Error',
                'البريد الإلكتروني',
                'Email address',
                error: true,
              ),
              _field(
                'Success',
                'البريد الإلكتروني',
                'Email address',
                success: true,
              ),
            ],
          ),
          WidgetbookComponent(
            name: '01 · Design system overview',
            useCases: [_specimen('Current vs proposed', _comparison)],
          ),
          WidgetbookComponent(
            name: '02 · Colors',
            useCases: [
              _specimen('Current palette', _currentPalette),
              _specimen('Proposed semantic roles', _proposedPalette),
            ],
          ),
          WidgetbookComponent(
            name: '03 · Typography',
            useCases: [_specimen('Current and proposed type', _typeSpecimens)],
          ),
          WidgetbookComponent(
            name: '04 · Spacing and dimensions',
            useCases: [_specimen('Current 4pt rhythm', _spacingSpecimens)],
          ),
          WidgetbookComponent(
            name: '05 · Layout and responsive grids',
            useCases: [_specimen('Adaptive product grid', _gridSpecimens)],
          ),
          WidgetbookComponent(
            name: '06 · Shapes and effects',
            useCases: [
              _specimen('Current vs proposed shapes', _shapeSpecimens),
            ],
          ),
          WidgetbookComponent(
            name: '07 · Icon library',
            useCases: [_specimen('AppIcons samples', _iconSpecimens)],
          ),
          WidgetbookComponent(
            name: '08 · Motion playground',
            useCases: [_specimen('Tap to replay', _motionSpecimens)],
          ),
          WidgetbookComponent(
            name: '09 · Buttons',
            useCases: [
              _button('Primary and secondary', 'أضف إلى السلة', 'Add to cart'),
            ],
          ),
          WidgetbookComponent(
            name: '10 · Form controls',
            useCases: [
              _field(
                'Bilingual input states',
                'البريد الإلكتروني',
                'Email address',
              ),
            ],
          ),
          WidgetbookComponent(
            name: '11 · Cards and product cards',
            useCases: [_specimen('Product card specimen', _productCard)],
          ),
          WidgetbookComponent(
            name: '12 · Navigation',
            useCases: [
              _specimen('RTL and LTR navigation', _navigationSpecimens),
            ],
          ),
          WidgetbookComponent(
            name: '13 · Dialogs and bottom sheets',
            useCases: [_specimen('Surface and scrim', _dialogSpecimen)],
          ),
          WidgetbookComponent(
            name: '14 · Loading and feedback states',
            useCases: [
              _specimen('Loading, empty, error, success', _feedbackSpecimens),
            ],
          ),
          WidgetbookComponent(
            name: '15 · Commerce components',
            useCases: [
              _specimen('Price, cart and order summary', _commerceSpecimens),
            ],
          ),
          WidgetbookComponent(
            name: '16 · Actual application screen gallery',
            useCases: [
              _specimen('152 offline baseline captures', _screenGalleryNote),
            ],
          ),
          WidgetbookComponent(
            name: '17 · Current vs proposed',
            useCases: [_specimen('Review decisions', _comparison)],
          ),
        ],
      ),
    ],
  );
}

WidgetbookUseCase _button(
  String name,
  String ar,
  String en, {
  bool enabled = true,
  bool loading = false,
  BtnVariant variant = BtnVariant.primary,
}) => WidgetbookUseCase(
  name: '$name · العربية / English',
  builder: (context) => _preview(
    context,
    ar,
    en,
    Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomBtn(
          text: ar,
          enabled: enabled,
          isLoading: loading,
          variant: variant,
          onPressed: enabled && !loading ? () {} : null,
        ),
        const SizedBox(height: 16),
        CustomBtn(
          text: en,
          enabled: enabled,
          isLoading: loading,
          variant: variant,
          onPressed: enabled && !loading ? () {} : null,
        ),
      ],
    ),
  ),
);

WidgetbookUseCase _specimen(String name, Widget Function(BuildContext) child) =>
    WidgetbookUseCase(name: name, builder: child);

Widget _canvas(BuildContext context, Widget child) => ColoredBox(
  color: AppColor.background,
  child: Padding(
    padding: const EdgeInsets.all(24),
    child: DefaultTextStyle(
      style: AppFonts.regular14(context).copyWith(color: AppColor.textPrimary),
      child: ListView(children: [child]),
    ),
  ),
);

Widget _heading(String text) => Padding(
  padding: const EdgeInsets.only(top: 20, bottom: 8),
  child: Text(
    text,
    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
  ),
);

Widget _swatch(String name, Color color, String value) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 5),
  child: Row(
    children: [
      Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0x22000000)),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(child: Text('$name  ·  $value')),
    ],
  ),
);

Widget _currentPalette(BuildContext context) => _canvas(
  context,
  Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _heading('Current light roles'),
      _swatch('Primary', AppColor.primaryDefault, '#1D4ED8'),
      _swatch('Secondary', AppColor.secondryDefault, '#033A58'),
      _swatch('Background', AppColor.backgroundDefault, '#FFFFFF'),
      _swatch('Surface', AppColor.surfaceDefault, '#F9F9F9'),
      _swatch('Text secondary', AppColor.textSecondaryDefault, '#797979'),
      _swatch('Border', AppColor.borderDefault, '#E6E6E6'),
      _swatch('Success', AppColor.successColor, '#22C55E'),
      _swatch('Error', AppColor.errorColor, '#DC2626'),
    ],
  ),
);

Widget _proposedPalette(BuildContext context) => _canvas(
  context,
  Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _heading('Proposed role samples · review only'),
      _swatch('Brand / primary', const Color(0xff1D4ED8), '#1D4ED8'),
      _swatch('Brand / dark', const Color(0xff93B4FF), '#93B4FF'),
      _swatch('Canvas / dark', const Color(0xff111827), '#111827'),
      _swatch('Text secondary', const Color(0xff595959), '#595959'),
      _swatch('Border', const Color(0xffD1D5DB), '#D1D5DB'),
      _swatch('Success', const Color(0xff15803D), '#15803D'),
      _swatch('Error', const Color(0xffB91C1C), '#B91C1C'),
      const Text(
        'Proposal swatches are isolated specimens; app theme and production widgets are untouched.',
      ),
    ],
  ),
);

Widget _typeSpecimens(BuildContext context) => _canvas(
  context,
  Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _heading('Current IBM Plex Sans Arabic type scale'),
      for (final size in [40.0, 32.0, 28.0, 24.0, 20.0, 16.0, 14.0, 12.0, 10.0])
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Text(
            'قهوة مختصة · Coffee  ${size.toInt()} / proposed role sample',
            style: AppFonts.semiBold16(context).copyWith(fontSize: size),
          ),
        ),
      _heading('Proposed roles: 32 / 24 / 20 / 16 / 14 / 12'),
    ],
  ),
);

Widget _spacingSpecimens(BuildContext context) => _canvas(
  context,
  Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _heading('Current named spacing'),
      for (final entry in {
        'xs': AppSpacing.xs,
        'sm': AppSpacing.sm,
        'md': AppSpacing.md,
        'lg': AppSpacing.lg,
        'xl': AppSpacing.xl,
        'xxl': AppSpacing.xxl,
        'xxxl': AppSpacing.xxxl,
      }.entries)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              SizedBox(width: 48, child: Text(entry.key)),
              Container(
                width: entry.value,
                height: 18,
                color: AppColor.primaryDefault,
              ),
              const SizedBox(width: 8),
              Text('${entry.value.toInt()} px'),
            ],
          ),
        ),
      const Text(
        'Proposed scale retains 4 / 8 / 12 / 16 / 24 / 32 / 48 px; dimensions stay role-specific.',
      ),
    ],
  ),
);

Widget _gridSpecimens(BuildContext context) => _canvas(
  context,
  LayoutBuilder(
    builder: (context, c) {
      final count = (c.maxWidth / 150).floor().clamp(1, 4);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heading(
            'Responsive product grid · ${c.maxWidth.toInt()} px available · $count columns',
          ),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: count,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: .72,
            children: List.generate(
              8,
              (i) => Container(
                color: AppColor.surfaceDefault,
                alignment: Alignment.center,
                child: Text('Product ${i + 1}'),
              ),
            ),
          ),
          const Text(
            'Resize Widgetbook to inspect adaptive column count. Proposal content max: 1200 px; reading max: 720 px.',
          ),
        ],
      );
    },
  ),
);

Widget _shapeSpecimens(BuildContext context) => _canvas(
  context,
  Wrap(
    spacing: 16,
    runSpacing: 16,
    children: [
      for (final r in [6.0, 12.0, 16.0, 24.0])
        Container(
          width: 110,
          height: 80,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColor.cardSurface,
            borderRadius: BorderRadius.circular(r),
            boxShadow: AppColor.isDarkMode
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: .10),
                      blurRadius: r,
                      offset: const Offset(0, 4),
                    ),
                  ],
          ),
          child: Text('r${r.toInt()}'),
        ),
    ],
  ),
);

Widget _iconSpecimens(BuildContext context) => _canvas(
  context,
  Wrap(
    spacing: 18,
    runSpacing: 18,
    children: [
      for (final item in <(String, IconData)>[
        ('home', AppIcons.home),
        ('back', AppIcons.back),
        ('search', AppIcons.search),
        ('cart', AppIcons.cart),
        ('coffee', AppIcons.coffee),
        ('favourite', AppIcons.favouriteFilled),
        ('user', AppIcons.user),
        ('star', AppIcons.star),
      ])
        SizedBox(
          width: 80,
          child: Column(children: [Icon(item.$2, size: 24), Text(item.$1)]),
        ),
    ],
  ),
);

Widget _motionSpecimens(BuildContext context) =>
    _canvas(context, _MotionDemo());

class _MotionDemo extends StatefulWidget {
  const _MotionDemo();
  @override
  State<_MotionDemo> createState() => _MotionDemoState();
}

class _MotionDemoState extends State<_MotionDemo> {
  bool expanded = false;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _heading(
        'Current ${MotionTokens.stateChange.inMilliseconds} ms · proposed 180 ms',
      ),
      GestureDetector(
        onTap: () => setState(() => expanded = !expanded),
        child: AnimatedContainer(
          duration: MotionTokens.stateChange,
          curve: MotionTokens.entranceCurve,
          width: expanded ? 220 : 120,
          height: 72,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: expanded ? AppColor.primaryColor : AppColor.surfaceDefault,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            expanded ? 'Tap to reset' : 'Tap to replay',
            style: TextStyle(
              color: expanded ? Colors.white : AppColor.textPrimary,
            ),
          ),
        ),
      ),
    ],
  );
}

Widget _productCard(BuildContext context) => _canvas(
  context,
  Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColor.cardSurface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColor.borderColor),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 150,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColor.surfaceColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(AppIcons.coffee, size: 40),
        ),
        _heading('قهوة كولومبية · Colombia'),
        const Text('250 g · Medium roast'),
        const SizedBox(height: 8),
        const Text(
          '٢٨ ر.س  ·  SAR 28',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        CustomBtn(text: 'أضف إلى السلة · Add to cart', onPressed: () {}),
      ],
    ),
  ),
);

Widget _navigationSpecimens(BuildContext context) => _canvas(
  context,
  Row(
    mainAxisAlignment: MainAxisAlignment.spaceAround,
    children: [
      for (final i in [
        AppIcons.home,
        AppIcons.search,
        AppIcons.cart,
        AppIcons.user,
      ])
        Icon(i, size: 24, color: AppColor.primaryColor),
    ],
  ),
);
Widget _dialogSpecimen(BuildContext context) => _canvas(
  context,
  Container(
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: AppColor.cardSurface,
      borderRadius: BorderRadius.circular(24),
      boxShadow: AppColor.isDarkMode
          ? null
          : [
              const BoxShadow(
                color: Color(0x29000000),
                blurRadius: 24,
                offset: Offset(0, 8),
              ),
            ],
    ),
    child: const Text('Dialog / bottom sheet surface · 24 px radius'),
  ),
);
Widget _feedbackSpecimens(BuildContext context) => _canvas(
  context,
  Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const LinearProgressIndicator(),
      _heading('Loading'),
      const Text('No orders yet · Empty'),
      _heading('Error'),
      const Text('Could not load orders · Error'),
      _heading('Success'),
      const Text('Order confirmed · Success'),
    ],
  ),
);
Widget _commerceSpecimens(BuildContext context) => _canvas(
  context,
  Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text('Subtotal                      56 SAR'),
      const Text('Delivery                         8 SAR'),
      const Divider(),
      const Text(
        'Total                             64 SAR',
        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 20),
      ),
      const SizedBox(height: 16),
      CustomBtn(text: 'متابعة الدفع · Continue to checkout', onPressed: () {}),
    ],
  ),
);
Widget _screenGalleryNote(BuildContext context) => _canvas(
  context,
  Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _heading('Current screen gallery'),
      const Text(
        'Real Flutter route captures are stored in docs/design-system/screenshots. Each route has Arabic and English captures at 390×844 and 1280×800. Open the route contact sheets for Home, listing, product, cart, checkout, auth, profile, orders, loyalty and subscriptions.',
      ),
      const SizedBox(height: 12),
      const Text(
        'Proposed route renders are pending. Screen-level alternatives require offline route fixtures and must remain isolated from production.',
      ),
    ],
  ),
);

Widget _comparison(BuildContext context) => _canvas(
  context,
  Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _heading('Current system'),
      const Text(
        'Primary #1D4ED8 · IBM Plex Sans Arabic · current semantic tokens and real controls.',
      ),
      _swatch('Current primary', AppColor.primaryDefault, '#1D4ED8'),
      const SizedBox(height: 12),
      CustomBtn(text: 'متابعة · Continue', onPressed: () {}),
      _heading('Proposed direction · isolated specimen'),
      const Text(
        'Keep the blue identity and font; unify dark-theme brand, tighten type and shape roles, raise tap floor to 48 px.',
      ),
      _swatch('Proposed dark brand', const Color(0xff93B4FF), '#93B4FF'),
      Container(
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xff1D4ED8),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Text(
          'متابعة · Continue',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      const SizedBox(height: 12),
      const Text(
        'This compares specimen-level values only. No route-level proposed screenshot has been generated.',
      ),
    ],
  ),
);

WidgetbookUseCase _field(
  String name,
  String ar,
  String en, {
  bool focused = false,
  bool readOnly = false,
  bool error = false,
  bool success = false,
}) => WidgetbookUseCase(
  name: '$name · العربية / English',
  builder: (context) => _preview(
    context,
    ar,
    en,
    Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomTextFormField(
          hint: ar,
          label: ar,
          readOnly: readOnly,
          focusNode: focused ? (FocusNode()..requestFocus()) : null,
          helper: error
              ? 'يرجى التحقق من القيمة'
              : success
              ? 'تم التحقق'
              : null,
          autovalidateMode: error ? AutovalidateMode.always : null,
          controller: error ? TextEditingController(text: 'invalid') : null,
          validator: error ? (_) => 'قيمة غير صالحة' : null,
        ),
        CustomTextFormField(
          hint: en,
          label: en,
          readOnly: readOnly,
          helper: error
              ? 'Please check this value'
              : success
              ? 'Verified'
              : null,
          autovalidateMode: error ? AutovalidateMode.always : null,
          controller: error ? TextEditingController(text: 'invalid') : null,
          validator: error ? (_) => 'Invalid value' : null,
        ),
      ],
    ),
  ),
);

Widget _preview(BuildContext context, String ar, String en, Widget child) =>
    Directionality(
      textDirection: TextDirection.rtl,
      child: ColoredBox(
        color: AppColor.background,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ListView(
            children: [
              Text(
                'العربية  ·  $ar',
                style: AppFonts.semiBold16(context)
                    .copyWith(color: AppColor.textPrimary),
              ),
              const SizedBox(height: 8),
              child,
              const SizedBox(height: 28),
              const Divider(),
              const SizedBox(height: 12),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'English  ·  $en',
                      style: AppFonts.semiBold16(context)
                          .copyWith(color: AppColor.textPrimary),
                    ),
                    const SizedBox(height: 8),
                    child,
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
