import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/semantic_colors.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/custom_text_form_field.dart';

import 'v3_tokens.dart';

enum V3StudioTab { components, m3Components, screens, tokens, contrast }

const v3Families = <String>[
  'Buttons and icon buttons',
  'Inputs, search and OTP',
  'Checkbox, radio and switch',
  'Tabs, chips and badges',
  'Dropdown and selection',
  'Navigation and app bars',
  'Product cards and quantity',
  'Dialogs and bottom sheets',
  'Snackbars and notifications',
  'Loading, skeleton, empty and error',
  'Order tracking and status',
  'Loyalty and subscriptions',
];

const v3Routes = <String>[
  'Home',
  'Product listing',
  'Product details',
  'Cart',
  'Checkout',
  'Login',
  'Profile',
  'Orders',
  'Loyalty',
  'Subscriptions',
];

int v3ProductColumnsForWidth(double viewportWidth) {
  final pageInset = viewportWidth >= 840
      ? 32.0
      : viewportWidth >= 600
      ? 24.0
      : 16.0;
  final gutter = viewportWidth < 600 ? 12.0 : 16.0;
  final available = (math.min(viewportWidth, 1024) - 2 * pageInset).clamp(
    0,
    double.infinity,
  );
  return ((available + gutter) / (150 + gutter)).floor().clamp(1, 4);
}

double v3ProductTileWidthForWidth(double viewportWidth) {
  final pageInset = viewportWidth >= 840
      ? 32.0
      : viewportWidth >= 600
      ? 24.0
      : 16.0;
  final gutter = viewportWidth < 600 ? 12.0 : 16.0;
  final available = (math.min(viewportWidth, 1024) - 2 * pageInset).clamp(
    0,
    double.infinity,
  );
  final columns = v3ProductColumnsForWidth(viewportWidth);
  return math
      .min(240, (available - (columns - 1) * gutter) / columns)
      .toDouble();
}

class V3Studio extends StatefulWidget {
  const V3Studio({super.key, this.initialTab = V3StudioTab.components});
  final V3StudioTab initialTab;
  @override
  State<V3Studio> createState() => _V3StudioState();
}

class _V3StudioState extends State<V3Studio> {
  late V3StudioTab _tab;
  String _family = v3Families.first;
  String _route = v3Routes.first;
  CatalogAppearance _appearance = CatalogAppearance.light;
  CatalogSide _side = CatalogSide.proposed;
  bool _arabic = true;
  double _viewport = 390;
  double _textScale = 1;
  double _fontSize = 16;
  double _spacing = 16;
  double _radius = 16;
  double _height = 52;
  double _iconSize = 24;
  double _motion = 220;
  bool _m3Checked = true;
  bool _m3Switch = true;
  int _m3Navigation = 0;
  String _m3Radio = 'pickup';
  Color _primaryOverride = const Color(0xff007E69);
  final _colorController = TextEditingController(text: '#007E69');
  String? _exportText;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
  }

  @override
  void dispose() {
    _colorController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final page = switch (_tab) {
      V3StudioTab.components => _componentsPage(),
      V3StudioTab.m3Components => _m3ComponentsPage(),
      V3StudioTab.screens => _screensPage(),
      V3StudioTab.tokens => _tokensPage(),
      V3StudioTab.contrast => _contrastPage(),
    };
    return Material(
      color: const Color(0xffF2F5F2),
      child: DefaultTextStyle(
        style: const TextStyle(
          fontFamily: 'IBM Plex Sans Arabic',
          color: Color(0xff22332D),
        ),
        child: Column(
          children: [
            _toolbar(),
            Expanded(child: page),
          ],
        ),
      ),
    );
  }

  Widget _toolbar() => ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).width < 600 ? 220 : 190,
    ),
    child: Container(
      color: const Color(0xffFFFFFF),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'Ghem & Sohob · V3 visual review',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                _pill(
                  'Published identity · #007C63',
                  const Color(0xffE5F3EF),
                  const Color(0xff075A49),
                ),
                _pill(
                  'Candidates · #007E69 / #65D6BD',
                  const Color(0xffF0F7F4),
                  const Color(0xff3B5B4F),
                ),
                OutlinedButton.icon(
                  onPressed: _exportJson,
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: const Text('Export JSON'),
                ),
              ],
            ),
            if (_exportText != null) _exportPanel(),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final entry in V3StudioTab.values)
                  ChoiceChip(
                    label: Text(switch (entry) {
                      V3StudioTab.components => 'Components',
                      V3StudioTab.m3Components => 'Live M3 components',
                      V3StudioTab.screens => 'Routes',
                      V3StudioTab.tokens => 'Editable tokens',
                      V3StudioTab.contrast => 'Contrast gate',
                    }),
                    selected: _tab == entry,
                    onSelected: (_) => setState(() => _tab = entry),
                  ),
                _drop<CatalogAppearance>(
                  'Appearance',
                  _appearance,
                  CatalogAppearance.values,
                  (v) => setState(() => _appearance = v),
                  (v) => v.name,
                ),
                _drop<bool>(
                  'Language',
                  _arabic,
                  const [true, false],
                  (v) => setState(() => _arabic = v),
                  (v) => v ? 'العربية · RTL' : 'English · LTR',
                ),
                _drop<double>(
                  'Viewport',
                  _viewport,
                  const <double>[320, 360, 390, 430, 768, 1024],
                  (v) => setState(() => _viewport = v),
                  (v) => '${v.toInt()} px',
                ),
                _drop<double>(
                  'Text scale',
                  _textScale,
                  const [1, 1.15, 1.3, 1.5, 2],
                  (v) => setState(() => _textScale = v),
                  (v) => '${v.toStringAsFixed(v == 1 ? 0 : 2)}×',
                ),
                _drop<CatalogSide>(
                  'Compare',
                  _side,
                  CatalogSide.values,
                  (v) => setState(() => _side = v),
                  (v) => v == CatalogSide.current ? 'Current' : 'Proposed',
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  Widget _drop<T>(
    String label,
    T value,
    List<T> values,
    ValueChanged<T> changed,
    String Function(T) text,
  ) => InputDecorator(
    decoration: InputDecoration(
      labelText: label,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      border: const OutlineInputBorder(),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<T>(
        value: value,
        isDense: true,
        items: [
          for (final v in values)
            DropdownMenuItem(
              value: v,
              child: Text(text(v), style: const TextStyle(fontSize: 12)),
            ),
        ],
        onChanged: (v) {
          if (v != null) changed(v);
        },
      ),
    ),
  );

  Widget _componentsPage() => Column(
    children: [
      SizedBox(
        height: 48,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          children: [
            for (final family in v3Families)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: ChoiceChip(
                  label: Text(family),
                  selected: _family == family,
                  onSelected: (_) => setState(() => _family = family),
                ),
              ),
          ],
        ),
      ),
      Expanded(
        child: V3ComponentGallery(
          family: _family,
          appearance: _appearance,
          arabic: _arabic,
          scale: _textScale,
          side: _side,
          primaryOverride: _primaryOverride,
        ),
      ),
    ],
  );

  Widget _screensPage() => Column(
    children: [
      SizedBox(
        height: 48,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          children: [
            for (final route in v3Routes)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: ChoiceChip(
                  label: Text(route),
                  selected: _route == route,
                  onSelected: (_) => setState(() => _route = route),
                ),
              ),
          ],
        ),
      ),
      Expanded(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _routeFrame(CatalogSide.current),
              _routeFrame(CatalogSide.proposed),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _routeFrame(CatalogSide side) => Padding(
    padding: const EdgeInsets.all(10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          side == CatalogSide.current
              ? 'Current · ${_route}'
              : 'Proposed · ${_route}',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            width: _viewport,
            height: 820,
            child: V3RoutePreview(
              route: _route,
              side: side,
              appearance: _appearance,
              arabic: _arabic,
              scale: _textScale,
              primaryOverride: side == CatalogSide.proposed
                  ? _primaryOverride
                  : null,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _tokensPage() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const Text(
        'Editable proposal controls · exact units appear beside each value',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 12),
      _slider(
        'Typography size',
        _fontSize,
        12,
        32,
        'px',
        (v) => setState(() => _fontSize = v),
      ),
      _slider(
        'Spacing',
        _spacing,
        0,
        40,
        'px',
        (v) => setState(() => _spacing = v),
      ),
      _slider(
        'Radius',
        _radius,
        0,
        32,
        'px',
        (v) => setState(() => _radius = v),
      ),
      _slider(
        'Control height',
        _height,
        40,
        60,
        'px',
        (v) => setState(() => _height = v),
      ),
      _slider(
        'Icon size',
        _iconSize,
        16,
        48,
        'px',
        (v) => setState(() => _iconSize = v),
      ),
      _slider(
        'Motion duration',
        _motion,
        0,
        400,
        'ms',
        (v) => setState(() => _motion = v),
      ),
      Row(
        children: [
          SizedBox(
            width: 190,
            child: TextField(
              controller: _colorController,
              decoration: const InputDecoration(
                labelText: 'Candidate brand color',
                hintText: '#007E69',
              ),
            ),
          ),
          const SizedBox(width: 12),
          FilledButton(
            onPressed: _applyCandidateColor,
            child: const Text('Apply to preview'),
          ),
          const SizedBox(width: 12),
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: _primaryOverride,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ],
      ),
      const SizedBox(height: 20),
      Wrap(
        spacing: 16,
        runSpacing: 12,
        children: [
          _knobCard(
            'Button',
            '${_height.round()} × 52',
            'radius ${_radius.round()} · target 48',
          ),
          _knobCard(
            'Product title',
            '${_fontSize.round()}/600',
            'IBM Plex Sans Arabic',
          ),
          _knobCard(
            'Spacing sample',
            '${_spacing.round()} px',
            'editable token',
          ),
          _knobCard('Icon specimen', '${_iconSize.round()} px', 'AppIcons'),
          _knobCard(
            'Motion',
            '${_motion.round()} ms',
            _motion == 0 ? 'reduced motion' : 'state transition',
          ),
        ],
      ),
      const SizedBox(height: 20),
      _sectionTitle('Responsive product grid rule'),
      const SelectableText(
        'available = min(viewportWidth,1024) − 2 × pagePadding\ncolumns = min(4, floor((available + gutter) / (150 + gutter)))\ntileWidth = min(240, (available − (columns − 1) × gutter) / columns)\ncompact page inset = 16 px · compact gutter = 12 px · minimum tile = 150 px',
      ),
      const SizedBox(height: 10),
      SizedBox(
        width: _viewport,
        height: 560,
        child: V3RoutePreview(
          route: 'Product listing',
          side: _side,
          appearance: _appearance,
          arabic: _arabic,
          scale: _textScale,
          primaryOverride: _side == CatalogSide.proposed
              ? _primaryOverride
              : null,
        ),
      ),
    ],
  );

  Widget _contrastPage() {
    final current = CatalogTokens.forView(CatalogSide.current, _appearance);
    final proposal = CatalogTokens.forView(
      CatalogSide.proposed,
      _appearance,
      primaryOverride: _primaryOverride,
    );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Contrast gate · review, never auto-publish',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        const Text(
          'Checks text 4.5:1, large text 3:1, and needed control/focus boundaries 3:1. Published overrides are checked against every applicable surface; a failing pair blocks a future publish. Existing published data is never silently rewritten.',
        ),
        _matrix('Published/source values', current),
        _matrix('Candidate values', proposal),
        _sectionTitle('Published override preview'),
        const Text(
          'The primary color field edits only the local candidate specimen. Admin theme editing remains the publishing surface. V3 does not connect this catalog to any database write path.',
        ),
      ],
    );
  }

  Widget _matrix(String title, CatalogTokens tokens) {
    final pairs = contrastPairs(tokens);
    final failed = pairs.where((p) => !p.passes).length;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$title · ${tokens.appearance.name} · ${failed == 0 ? 'all pass' : '$failed review failures'}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            for (final p in pairs)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Container(width: 14, height: 14, color: p.foreground),
                    const SizedBox(width: 4),
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: p.background,
                        border: Border.all(color: Colors.black12),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${p.name}  ${p.ratio.toStringAsFixed(2)}:1 / ${p.minimum}:1',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    Text(
                      p.passes ? 'PASS' : 'REVIEW',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: p.passes
                            ? const Color(0xff166534)
                            : const Color(0xffB91C1C),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _slider(
    String label,
    double value,
    double min,
    double max,
    String unit,
    ValueChanged<double> update,
  ) => Row(
    children: [
      SizedBox(width: 160, child: Text('$label · ${value.round()} $unit')),
      Expanded(
        child: Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: (max - min).round(),
          onChanged: update,
        ),
      ),
    ],
  );

  Widget _knobCard(String title, String value, String detail) => SizedBox(
    width: 200,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(
              value,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            Text(detail, style: const TextStyle(fontSize: 12)),
          ],
        ),
      ),
    ),
  );

  void _applyCandidateColor() {
    final hex = _colorController.text.trim().replaceFirst('#', '');
    final value = int.tryParse(hex, radix: 16);
    if (value == null || hex.length != 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a six-digit hex color, such as #007E69.'),
        ),
      );
      return;
    }
    setState(() => _primaryOverride = Color(0xff000000 | value));
  }

  void _exportJson() {
    final json = const JsonEncoder.withIndent('  ').convert({
      'status': 'review candidate only; not a production migration',
      'publishedSnapshot': {
        'lightPrimary': '#007C63',
        'darkRuntimePrimary': '#267660',
      },
      'selection': {
        'tab': _tab.name,
        'component': _family,
        'route': _route,
        'appearance': _appearance.name,
        'side': _side.name,
        'locale': _arabic ? 'ar' : 'en',
        'viewportWidth': _viewport.round(),
        'textScale': _textScale,
      },
      'tokens': {
        'fontFamily': 'IBM Plex Sans Arabic',
        'fontSizePx': _fontSize.round(),
        'spacingPx': _spacing.round(),
        'radiusPx': _radius.round(),
        'controlHeightPx': _height.round(),
        'iconSizePx': _iconSize.round(),
        'motionMs': _motion.round(),
        'brandPrimary': _primaryOverride.hex,
        'buttonHeightPx': 52,
        'compactButtonHeightPx': 44,
        'hitTargetPx': 48,
        'fieldMinHeightPx': 52,
        'fieldRadiusPx': 16,
        'cardRadiusPx': 16,
        'productImageAspectRatio': '1:1',
        'bannerAspectRatio': '16:9',
        'productTileMinWidthPx': 150,
        'compactGridGutterPx': 12,
      },
    });
    setState(() => _exportText = json);
  }

  Widget _exportPanel() => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 8),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: const Color(0xffF2F5F2),
      border: Border.all(color: const Color(0xffD2DDD6)),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Selected configuration · JSON',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: _exportText!));
              },
              child: const Text('Copy JSON'),
            ),
            IconButton(
              tooltip: 'Close JSON preview',
              onPressed: () => setState(() => _exportText = null),
              icon: const Icon(Icons.close, size: 20),
            ),
          ],
        ),
        SizedBox(
          height: 112,
          child: SingleChildScrollView(
            child: SelectableText(
              _exportText!,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _m3ComponentsPage() {
    final dark = _appearance == CatalogAppearance.dark;
    final theme = dark
        ? ThemeClass.dark(preset: DesignPreset.modern)
        : ThemeClass.light(preset: DesignPreset.modern);
    return Theme(
      data: theme,
      child: Builder(
        builder: (context) {
          final colors = theme.colorScheme;
          final semantic = theme.extension<AppSemanticColors>()!;
          return Scaffold(
            backgroundColor: colors.surface,
            appBar: AppBar(
              title: const Text('Material 3 · live component states'),
              actions: [
                IconButton(
                  tooltip: 'Show state feedback',
                  onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('State feedback is active')),
                  ),
                  icon: const Icon(Icons.notifications_outlined),
                ),
              ],
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _m3Navigation,
              onDestinationSelected: (index) =>
                  setState(() => _m3Navigation = index),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: 'Home',
                ),
                NavigationDestination(
                  icon: Icon(Icons.shopping_bag_outlined),
                  selectedIcon: Icon(Icons.shopping_bag),
                  label: 'Orders',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline),
                  selectedIcon: Icon(Icons.person),
                  label: 'Account',
                ),
              ],
            ),
            body: Directionality(
              textDirection: _arabic ? TextDirection.rtl : TextDirection.ltr,
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: math.min(
                      _viewport,
                      AppBreakpoints.contentMaxWidth,
                    ),
                  ),
                  child: MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(textScaler: TextScaler.linear(_textScale)),
                    child: ListView(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      children: [
                        Text(
                          'Modern uses the customer theme roles',
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'These are live Flutter controls with the same theme used by the app. '
                          'Try the toggles, focus a field, open the dialog, or change the gallery controls above.',
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        _m3Section(
                          context,
                          'Buttons and interactive states',
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: [
                              FilledButton.icon(
                                onPressed: () => ScaffoldMessenger.of(context)
                                    .showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Primary action confirmed',
                                        ),
                                      ),
                                    ),
                                icon: const Icon(Icons.check),
                                label: const Text('Continue'),
                              ),
                              FilledButton.tonal(
                                onPressed: () {},
                                child: const Text('Secondary'),
                              ),
                              OutlinedButton(
                                onPressed: () {},
                                child: const Text('Outlined'),
                              ),
                              TextButton(
                                onPressed: () {},
                                child: const Text('Text action'),
                              ),
                              const FilledButton(
                                onPressed: null,
                                child: Text('Disabled'),
                              ),
                              IconButton.filledTonal(
                                tooltip: 'Add one item',
                                onPressed: () {},
                                icon: const Icon(Icons.add),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        _m3Section(
                          context,
                          'Text fields, selection and text scaling',
                          Column(
                            children: [
                              const TextField(
                                decoration: InputDecoration(
                                  labelText: 'Delivery note',
                                  hintText: 'Add a longer note for the branch',
                                  prefixIcon: Icon(Icons.edit_outlined),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              const TextField(
                                decoration: InputDecoration(
                                  labelText: 'Unavailable field',
                                  enabled: false,
                                ),
                              ),
                              CheckboxListTile(
                                value: _m3Checked,
                                onChanged: (value) =>
                                    setState(() => _m3Checked = value ?? false),
                                title: const Text('Save this location'),
                              ),
                              SwitchListTile(
                                value: _m3Switch,
                                onChanged: (value) =>
                                    setState(() => _m3Switch = value),
                                title: const Text('Order updates'),
                              ),
                              RadioListTile<String>(
                                value: 'pickup',
                                groupValue: _m3Radio,
                                onChanged: (value) => setState(
                                  () => _m3Radio = value ?? 'pickup',
                                ),
                                title: const Text('Pick up at branch'),
                              ),
                              RadioListTile<String>(
                                value: 'delivery',
                                groupValue: _m3Radio,
                                onChanged: (value) => setState(
                                  () => _m3Radio = value ?? 'delivery',
                                ),
                                title: const Text('Deliver to address'),
                              ),
                              Wrap(
                                spacing: AppSpacing.sm,
                                children: [
                                  for (final label in [
                                    'Coffee',
                                    'Tea',
                                    'Pastry',
                                  ])
                                    ChoiceChip(
                                      label: Text(label),
                                      selected: _family == label,
                                      onSelected: (_) =>
                                          setState(() => _family = label),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        _m3Section(
                          context,
                          'Semantic status and recovery surfaces',
                          Column(
                            children: [
                              _m3Status(
                                colors.surfaceContainerLow,
                                colors.onSurface,
                                Icons.check_circle_outline,
                                'Order received · success role',
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              _m3Status(
                                semantic.warningContainer,
                                semantic.onWarningContainer,
                                Icons.warning_amber_outlined,
                                'Branch is busy · warning role',
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              _m3Status(
                                semantic.informationContainer,
                                semantic.onInformationContainer,
                                Icons.info_outline,
                                'Your saved card remains available · information role',
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Row(
                                children: [
                                  Expanded(
                                    child: FilledButton.tonal(
                                      onPressed: () => showDialog<void>(
                                        context: context,
                                        builder: (context) => AlertDialog(
                                          title: const Text('Cancel order?'),
                                          content: const Text(
                                            'This preview keeps the action local and does not submit an order.',
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(context),
                                              child: const Text('Keep order'),
                                            ),
                                            FilledButton(
                                              onPressed: () =>
                                                  Navigator.pop(context),
                                              child: const Text(
                                                'Close preview',
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      child: const Text('Open dialog'),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () =>
                                          showModalBottomSheet<void>(
                                            context: context,
                                            builder: (context) => SafeArea(
                                              child: Padding(
                                                padding: const EdgeInsets.all(
                                                  AppSpacing.xl,
                                                ),
                                                child: Text(
                                                  'Material bottom sheet',
                                                  style: theme
                                                      .textTheme
                                                      .titleLarge,
                                                ),
                                              ),
                                            ),
                                          ),
                                      child: const Text('Open sheet'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _m3Section(BuildContext context, String title, Widget child) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: AppSpacing.md),
          child,
        ],
      ),
    ),
  );

  Widget _m3Status(
    Color background,
    Color foreground,
    IconData icon,
    String message,
  ) => DecoratedBox(
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(AppDimensions.cardRadius),
    ),
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          Icon(icon, color: foreground),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(message, style: TextStyle(color: foreground)),
          ),
        ],
      ),
    ),
  );
}

Widget _pill(String text, Color background, Color foreground) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
  decoration: BoxDecoration(
    color: background,
    borderRadius: BorderRadius.circular(999),
  ),
  child: Text(
    text,
    style: TextStyle(
      fontSize: 12,
      color: foreground,
      fontWeight: FontWeight.w600,
    ),
  ),
);

Widget _sectionTitle(String value) => Padding(
  padding: const EdgeInsets.only(top: 16, bottom: 8),
  child: Text(
    value,
    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
  ),
);

class V3ComponentGallery extends StatefulWidget {
  const V3ComponentGallery({
    super.key,
    required this.family,
    this.appearance = CatalogAppearance.light,
    this.arabic = true,
    this.scale = 1,
    this.side = CatalogSide.proposed,
    this.primaryOverride,
  });
  final String family;
  final CatalogAppearance appearance;
  final bool arabic;
  final double scale;
  final CatalogSide side;
  final Color? primaryOverride;
  @override
  State<V3ComponentGallery> createState() => _V3ComponentGalleryState();
}

class _V3ComponentGalleryState extends State<V3ComponentGallery> {
  bool _checked = true, _switch = true, _radio = false, _selected = true;
  String _choice = 'Pickup';
  int _quantity = 2;
  double _sheetHandle = 32;

  @override
  Widget build(BuildContext context) {
    final sides = widget.side == CatalogSide.current
        ? const [CatalogSide.current]
        : const [CatalogSide.current, CatalogSide.proposed];
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.start,
        children: [
          for (final side in sides)
            _panel(
              CatalogTokens.forView(
                side,
                widget.appearance,
                primaryOverride: side == CatalogSide.proposed
                    ? widget.primaryOverride
                    : null,
              ),
            ),
        ],
      ),
    );
  }

  Widget _panel(CatalogTokens t) {
    if (t.side == CatalogSide.current) _setCurrentAppPalette(t);
    final width = widget.appearance == CatalogAppearance.dark ? 380.0 : 380.0;
    return SizedBox(
      width: width,
      child: Theme(
        data: t.materialTheme,
        child: MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(widget.scale)),
          child: Directionality(
            textDirection: widget.arabic
                ? TextDirection.rtl
                : TextDirection.ltr,
            child: Card(
              color: t.canvas,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            t.side == CatalogSide.current
                                ? 'CURRENT · ${t.appearance.name.toUpperCase()}'
                                : 'PROPOSED · ${t.appearance.name.toUpperCase()}',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: t.text,
                            ),
                          ),
                        ),
                        _swatch(t.primary),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Published #007C63 · Candidate #007E69 / #65D6BD',
                      style: TextStyle(fontSize: 11, color: t.textSecondary),
                    ),
                    const SizedBox(height: 12),
                    _familyContent(t),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _familyContent(CatalogTokens t) => switch (widget.family) {
    'Buttons and icon buttons' => _buttonStates(t),
    'Inputs, search and OTP' => _inputStates(t),
    'Checkbox, radio and switch' => _selectionStates(t),
    'Tabs, chips and badges' => _tabsChips(t),
    'Dropdown and selection' => _dropdown(t),
    'Navigation and app bars' => _navigation(t),
    'Product cards and quantity' => _productCard(t),
    'Dialogs and bottom sheets' => _dialogSheet(t),
    'Snackbars and notifications' => _notifications(t),
    'Loading, skeleton, empty and error' => _feedback(t),
    'Order tracking and status' => _orders(t),
    'Loyalty and subscriptions' => _loyalty(t),
    _ => const SizedBox.shrink(),
  };

  Widget _buttonStates(CatalogTokens t) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _rowLabel('Primary · default / ضغط / focus'),
      _action(
        t,
        widget.arabic ? 'متابعة الطلب' : 'Continue order',
        current: true,
      ),
      const SizedBox(height: 8),
      _action(t, widget.arabic ? 'جارٍ الإرسال' : 'Sending', loading: true),
      const SizedBox(height: 8),
      _action(t, widget.arabic ? 'غير متاح' : 'Disabled', disabled: true),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: [
          IconButton.filled(
            onPressed: () {},
            tooltip: 'Add to favorites · إضافة للمفضلة',
            icon: const Icon(Icons.favorite_border),
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
          ),
          IconButton(
            onPressed: null,
            tooltip: 'Disabled action',
            icon: const Icon(Icons.shopping_bag_outlined),
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
          ),
          OutlinedButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.arrow_back, size: 20),
            label: const Text('Back'),
          ),
        ],
      ),
      const SizedBox(height: 8),
      _tokenLine('Visual 52 / compact 44 · hit region ≥48 · radius 12'),
    ],
  );

  Widget _action(
    CatalogTokens t,
    String label, {
    bool loading = false,
    bool disabled = false,
    bool current = false,
  }) {
    final theme = Theme.of(context);
    if (t.side == CatalogSide.current && current) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: CustomBtn(
          text: label,
          height: 52,
          borderRadius: 12,
          isLoading: loading,
          enabled: !disabled,
          onPressed: disabled || loading ? null : () {},
        ),
      );
    }
    return SizedBox(
      height: 52,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: disabled ? t.disabled : t.primary,
          foregroundColor: disabled ? t.textSecondary : t.onPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        onPressed: disabled || loading ? null : () {},
        child: loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }

  Widget _inputStates(CatalogTokens t) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _rowLabel('Default · focused · disabled · error · success'),
      if (t.side == CatalogSide.current) ...[
        CustomTextFormField(
          hint: widget.arabic ? 'البريد الإلكتروني' : 'Email address',
          label: widget.arabic ? 'البريد الإلكتروني' : 'Email address',
          bottomPadding: 8,
        ),
        CustomTextFormField(
          hint: widget.arabic ? 'رمز التحقق' : 'Verification code',
          bottomPadding: 8,
          readOnly: true,
          helper: widget.arabic
              ? 'أُرسل الرمز إلى بريدك'
              : 'Code sent to your email',
        ),
      ] else ...[
        _v3Field(t, widget.arabic ? 'البريد الإلكتروني' : 'Email address'),
        const SizedBox(height: 8),
        _v3Field(
          t,
          widget.arabic ? 'قيمة غير صالحة' : 'Invalid value',
          error: true,
        ),
        const SizedBox(height: 8),
        _v3Field(t, widget.arabic ? 'تم التحقق' : 'Verified', success: true),
      ],
      const SizedBox(height: 4),
      _rowLabel(
        'Search · full-width single-field OTP · no adjacent hit targets',
      ),
      TextField(
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search, size: 24),
          hintText: widget.arabic ? 'ابحث عن قهوة' : 'Search coffee',
          filled: true,
          fillColor: t.surface,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(999)),
        ),
      ),
      const SizedBox(height: 10),
      _otpPreview(t),
      _tokenLine(
        'Field min 52 · radius 16 · one OTP TextField owns the full region',
      ),
    ],
  );

  Widget _v3Field(
    CatalogTokens t,
    String hint, {
    bool error = false,
    bool success = false,
  }) => SizedBox(
    height: null,
    child: TextField(
      style: TextStyle(fontSize: widget.scale >= 1.5 ? 18 : 16, color: t.text),
      decoration: InputDecoration(
        hintText: hint,
        helperText: error
            ? (widget.arabic
                  ? 'يرجى التحقق من القيمة'
                  : 'Please check this value')
            : success
            ? (widget.arabic ? 'تم التحقق' : 'Verified')
            : null,
        errorText: error
            ? (widget.arabic ? 'صيغة غير صحيحة' : 'Invalid format')
            : null,
        prefixIcon: const Icon(Icons.mail_outline, size: 24),
        filled: true,
        fillColor: t.surface,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: t.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: t.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xffB91C1C), width: 2),
        ),
      ),
    ),
  );

  Widget _otpPreview(CatalogTokens t) => LayoutBuilder(
    builder: (context, c) {
      final width = c.maxWidth.isFinite ? c.maxWidth : 340.0;
      return SizedBox(
        height: 56,
        width: width,
        child: Stack(
          children: [
            Row(
              children: [
                for (var i = 0; i < 6; i++)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsetsDirectional.only(end: i == 5 ? 0 : 8),
                      child: Container(
                        height: 56,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: t.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: t.border),
                        ),
                        child: Text(
                          i < 3 ? ['4', '8', '1'][i] : '',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: t.text,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Positioned.fill(
              child: TextField(
                key: const Key('v3-otp-single-field'),
                keyboardType: TextInputType.number,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  counterText: '',
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
                style: const TextStyle(
                  color: Colors.transparent,
                  height: 1,
                  fontSize: 1,
                ),
                cursorColor: t.primary,
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _selectionStates(CatalogTokens t) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      CheckboxListTile(
        value: _checked,
        onChanged: (v) => setState(() => _checked = v ?? false),
        title: Text(
          widget.arabic ? 'أوافق على الشروط' : 'I agree to the terms',
        ),
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
      ),
      RadioListTile<bool>(
        value: true,
        groupValue: _radio,
        onChanged: (v) => setState(() => _radio = v ?? false),
        title: Text(widget.arabic ? 'توصيل للمنزل' : 'Home delivery'),
        contentPadding: EdgeInsets.zero,
      ),
      RadioListTile<bool>(
        value: false,
        groupValue: _radio,
        onChanged: (v) => setState(() => _radio = v ?? false),
        title: Text(widget.arabic ? 'استلام من الفرع' : 'Pickup'),
        contentPadding: EdgeInsets.zero,
      ),
      SwitchListTile(
        value: _switch,
        onChanged: (v) => setState(() => _switch = v),
        title: Text(widget.arabic ? 'تذكير شهري' : 'Monthly reminder'),
        contentPadding: EdgeInsets.zero,
      ),
      const ListTile(
        enabled: false,
        leading: Icon(Icons.check_box_outline_blank),
        title: Text('Disabled selection state'),
      ),
      _tokenLine(
        'Each native control has a 48 px minimum target; state is not color-only.',
      ),
    ],
  );

  Widget _tabsChips(CatalogTokens t) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      DefaultTabController(
        length: 3,
        child: Column(
          children: [
            const TabBar(
              tabs: [
                Tab(text: 'Popular'),
                Tab(text: 'New'),
                Tab(text: 'Offers'),
              ],
            ),
            SizedBox(
              height: 48,
              child: TabBarView(
                children: [
                  for (final s in [
                    'Popular items',
                    'New arrivals',
                    'Special offers',
                  ])
                    Center(child: Text(s)),
                ],
              ),
            ),
          ],
        ),
      ),
      Wrap(
        spacing: 8,
        children: [
          FilterChip(
            label: const Text('Espresso'),
            selected: _selected,
            onSelected: (v) => setState(() => _selected = v),
          ),
          ActionChip(label: const Text('Milk'), onPressed: () {}),
          InputChip(
            label: const Text('Colombia'),
            avatar: const Icon(Icons.coffee, size: 16),
            onDeleted: () {},
          ),
          _pill('NEW · جديد', t.selected, t.selectedText),
          _pill('3', t.error, t.onStatus),
        ],
      ),
      _tokenLine(
        'Selected, pressed and disabled chip states retain text/icon labels.',
      ),
    ],
  );

  Widget _dropdown(CatalogTokens t) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      DropdownButtonFormField<String>(
        value: _choice,
        decoration: InputDecoration(
          labelText: widget.arabic ? 'طريقة الاستلام' : 'Fulfillment',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
        ),
        items: const [
          DropdownMenuItem(value: 'Pickup', child: Text('Pickup · استلام')),
          DropdownMenuItem(value: 'Delivery', child: Text('Delivery · توصيل')),
        ],
        onChanged: (v) => setState(() => _choice = v ?? 'Pickup'),
      ),
      const SizedBox(height: 12),
      SegmentedButton<String>(
        segments: const [
          ButtonSegment(value: 'Pickup', label: Text('Pickup')),
          ButtonSegment(value: 'Delivery', label: Text('Delivery')),
        ],
        selected: {_choice},
        onSelectionChanged: (v) => setState(() => _choice = v.first),
      ),
      const SizedBox(height: 12),
      ListTile(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: t.border),
        ),
        leading: const Icon(Icons.location_on_outlined),
        title: const Text('Olaya branch'),
        subtitle: const Text('Riyadh · open until 11 PM'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {},
      ),
      _tokenLine('Selection supports error/helper content and text scaling.'),
    ],
  );

  Widget _navigation(CatalogTokens t) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AppBar(
        title: const Text('Coffee shop'),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () {},
          icon: const Icon(Icons.arrow_back),
        ),
        actions: [
          IconButton(
            tooltip: 'Search',
            onPressed: () {},
            icon: const Icon(Icons.search),
          ),
        ],
      ),
      const SizedBox(height: 6),
      NavigationBar(
        selectedIndex: 0,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.search), label: 'Search'),
          NavigationDestination(
            icon: Icon(Icons.shopping_bag_outlined),
            label: 'Orders',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
        onDestinationSelected: (_) {},
      ),
      _tokenLine(
        'Source MainBottomBar is customer navigation; PrimaryBottomBar is checkout action.',
      ),
    ],
  );

  Widget _productCard(CatalogTokens t) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _sampleProduct(t, width: 300, arabic: widget.arabic),
      const SizedBox(height: 10),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton.filledTonal(
            onPressed: _quantity > 1 ? () => setState(() => _quantity--) : null,
            tooltip: 'Decrease quantity',
            icon: const Icon(Icons.remove),
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
          ),
          SizedBox(
            width: 42,
            child: Text(
              '$_quantity',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
            ),
          ),
          IconButton.filledTonal(
            onPressed: () => setState(() => _quantity++),
            tooltip: 'Increase quantity',
            icon: const Icon(Icons.add),
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
          ),
        ],
      ),
      _tokenLine(
        'Card radius16 · product title16/600 · price18/700 · image 1:1',
      ),
    ],
  );

  Widget _dialogSheet(CatalogTokens t) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Remove item? · إزالة المنتج؟',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 20),
              ),
              const SizedBox(height: 8),
              const Text('This product will be removed from your cart.'),
              const SizedBox(height: 16),
              Row(
                children: [
                  TextButton(onPressed: () {}, child: const Text('Cancel')),
                  const Spacer(),
                  FilledButton(onPressed: () {}, child: const Text('Remove')),
                ],
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      Card(
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          side: BorderSide(color: t.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Slider(
                value: _sheetHandle,
                min: 32,
                max: 40,
                divisions: 1,
                label: '${_sheetHandle.round()} px',
                onChanged: (v) => setState(() => _sheetHandle = v),
              ),
              Container(
                width: _sheetHandle,
                height: 4,
                decoration: BoxDecoration(
                  color: t.textSecondary.withValues(alpha: .45),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 10),
              const Text('Bottom sheet handle · drag preview'),
              const SizedBox(height: 8),
              const ListTile(
                leading: Icon(Icons.storefront_outlined),
                title: Text('Choose a branch'),
                trailing: Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
      ),
      _tokenLine('Handle candidates 32×4 or 40×4 · sheet top radius 24'),
    ],
  );

  Widget _notifications(CatalogTokens t) => Builder(
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: ListTile(
            leading: Icon(Icons.check_circle, color: t.success),
            title: const Text('Order confirmed'),
            subtitle: const Text('Your order is being prepared.'),
            trailing: IconButton(
              tooltip: 'Dismiss',
              onPressed: () {},
              icon: const Icon(Icons.close),
            ),
          ),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Saved · تم الحفظ'),
              action: SnackBarAction(label: 'Undo', onPressed: () {}),
            ),
          ),
          child: const Text('Show snackbar · إظهار إشعار'),
        ),
        _tokenLine(
          'Default, action, success and dismissible notification states.',
        ),
      ],
    ),
  );

  Widget _feedback(CatalogTokens t) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      LinearProgressIndicator(color: t.primary, minHeight: 4),
      const SizedBox(height: 8),
      Row(
        children: [
          for (var i = 0; i < 3; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Container(
                  height: 52,
                  decoration: BoxDecoration(
                    color: t.disabled,
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
        ],
      ),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Icon(Icons.inbox_outlined, size: 40, color: t.textSecondary),
              const Text('No orders yet · لا توجد طلبات'),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () {},
                child: const Text('Browse coffee'),
              ),
            ],
          ),
        ),
      ),
      Card(
        child: ListTile(
          leading: Icon(Icons.error_outline, color: t.error),
          title: const Text('Could not load offers'),
          subtitle: const Text('Check your connection and try again.'),
          trailing: TextButton(onPressed: () {}, child: const Text('Retry')),
        ),
      ),
      Card(
        child: ListTile(
          leading: Icon(Icons.check_circle_outline, color: t.success),
          title: const Text('Saved successfully · تم الحفظ'),
        ),
      ),
      _tokenLine('Loading · skeleton · empty · error · success'),
    ],
  );

  Widget _orders(CatalogTokens t) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Order #GS-4821 · Today 2:35 PM',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              for (final s in [
                'Confirmed · تم التأكيد',
                'Preparing · قيد التحضير',
                'On the way · في الطريق',
                'Delivered · تم التوصيل',
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle, color: t.success, size: 20),
                      const SizedBox(width: 8),
                      Expanded(child: Text(s)),
                      const Text('2:35 PM'),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      const Card(
        child: ListTile(
          leading: Icon(Icons.coffee),
          title: Text('Colombia · 250 g'),
          subtitle: Text('2 items · 56 SAR'),
          trailing: Text('Paid'),
        ),
      ),
      _tokenLine(
        'Status uses text + icon + color; populated tracking timeline.',
      ),
    ],
  );

  Widget _loyalty(CatalogTokens t) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Card(
        color: t.selected,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your balance · رصيدك',
                style: TextStyle(color: t.selectedText),
              ),
              Text(
                '2,450 pts',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: t.selectedText,
                ),
              ),
              const Text('550 points until your next reward'),
            ],
          ),
        ),
      ),
      for (final item in ['Free espresso · 500 pts', 'Free pastry · 1,200 pts'])
        Card(
          child: ListTile(
            leading: const Icon(Icons.card_giftcard),
            title: Text(item),
            trailing: FilledButton(
              onPressed: () {},
              child: const Text('Redeem'),
            ),
          ),
        ),
      const Card(
        child: ListTile(
          leading: Icon(Icons.autorenew),
          title: Text('Monthly coffee plan'),
          subtitle: Text('Active · next delivery 12 Dec'),
          trailing: Icon(Icons.chevron_right),
        ),
      ),
      _tokenLine('Balance, redeem action, active and paused states.'),
    ],
  );

  Widget _rowLabel(String value) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      value,
      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
    ),
  );
  Widget _tokenLine(String value) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Text(
      value,
      style: TextStyle(
        fontSize: 11,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
  Widget _swatch(Color value) => Container(
    width: 24,
    height: 24,
    decoration: BoxDecoration(
      color: value,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: Colors.black12),
    ),
  );
}

void _setCurrentAppPalette(CatalogTokens t) {
  // These globals are linked into the isolated catalog process only. The
  // production app is not running in this Widgetbook isolate.
  AppColor.isDarkMode = t.isDark;
  AppColor.primaryColor = const Color(0xff007C63);
  AppColor.secondryColor = const Color(0xff007B40);
  AppColor.background = t.canvas;
  AppColor.cardSurface = t.surface;
  AppColor.surfaceColor = t.surface;
  AppColor.textPrimary = t.text;
  AppColor.textSecondary = t.textSecondary;
  AppColor.borderColor = t.border;
}

Widget _sampleProduct(
  CatalogTokens t, {
  required double width,
  required bool arabic,
}) => SizedBox(
  width: width,
  child: Card(
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: t.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: Image.asset(
            'packages/new_coffee/assets/images/product.png',
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => ColoredBox(
              color: t.disabled,
              child: const Icon(AppIcons.coffee, size: 56),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                arabic ? 'قهوة كولومبية' : 'Colombia Huila',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: t.text,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                arabic ? '250 غ · تحميص متوسط' : '250 g · Medium roast',
                style: TextStyle(fontSize: 12, color: t.textSecondary),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      arabic ? '٢٨ ر.س' : 'SAR 28',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: t.text,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () {},
                    tooltip: 'Add to cart',
                    icon: Icon(Icons.add_shopping_cart, color: t.primary),
                    constraints: const BoxConstraints.tightFor(
                      width: 48,
                      height: 48,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  ),
);

class V3RouteComparison extends StatelessWidget {
  const V3RouteComparison({super.key, required this.route});
  final String route;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final side in CatalogSide.values)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${side == CatalogSide.current ? 'CURRENT · PUBLISHED' : 'PROPOSED · REVIEW ONLY'} · $route',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: 390,
                  height: 820,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: V3RoutePreview(
                      route: route,
                      side: side,
                      appearance: CatalogAppearance.light,
                      arabic: true,
                      scale: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

class V3RoutePreview extends StatelessWidget {
  const V3RoutePreview({
    super.key,
    required this.route,
    required this.side,
    required this.appearance,
    required this.arabic,
    required this.scale,
    this.primaryOverride,
  });
  final String route;
  final CatalogSide side;
  final CatalogAppearance appearance;
  final bool arabic;
  final double scale;
  final Color? primaryOverride;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final t = CatalogTokens.forView(
          side,
          appearance,
          primaryOverride: primaryOverride,
        );
        if (side == CatalogSide.current) _setCurrentAppPalette(t);
        return Theme(
          data: t.materialTheme,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              size: Size(width, 820),
              textScaler: TextScaler.linear(scale),
            ),
            child: Directionality(
              textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
              child: Material(
                color: t.canvas,
                child: SafeArea(child: _routeFrame(context, t, width)),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _routeFrame(BuildContext context, CatalogTokens t, double width) {
    final inset = width >= 840
        ? 32.0
        : width >= 600
        ? 24.0
        : 16.0;
    final body = _routeBody(context, t, width);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(inset, 10, inset, 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: 620,
          maxWidth: width > 1024 ? 1024 : double.infinity,
        ),
        child: body,
      ),
    );
  }

  Widget _routeBody(BuildContext context, CatalogTokens t, double width) {
    final title = _localized(route, arabic);
    final action = _button(t, arabic ? 'متابعة' : 'Continue');
    switch (route) {
      case 'Home':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _top(context, t, 'Ghem & Sohob', showBack: false),
            Text(
              arabic ? 'مساء الخير، أحمد' : 'Good evening, Ahmed',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: t.text,
              ),
            ),
            Text(
              arabic
                  ? 'ما القهوة التي ترغب بها اليوم؟'
                  : 'What would you like today?',
              style: TextStyle(color: t.textSecondary),
            ),
            const SizedBox(height: 12),
            _search(t),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Image.asset(
                  'packages/new_coffee/assets/images/banar.png',
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => ColoredBox(
                    color: t.primary,
                    child: const Center(
                      child: Text(
                        'Freshly roasted · تحميص طازج',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            _heading(arabic ? 'تسوق حسب الفئة' : 'Shop by category'),
            Wrap(
              spacing: 8,
              children: [
                for (final c in ['Espresso', 'Filter', 'Cold brew'])
                  Chip(
                    label: Text(arabic ? 'قهوة $c' : c),
                    avatar: const Icon(Icons.coffee, size: 16),
                  ),
              ],
            ),
            _heading(arabic ? 'الأكثر مبيعًا' : 'Best sellers'),
            _responsiveGrid(t, width, arabic, [0, 1, 2, 3]),
            _bottomNav(t, arabic),
          ],
        );
      case 'Product listing':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _top(context, t, title),
            _search(t),
            Wrap(
              spacing: 6,
              children: [
                for (final c in ['All', 'Beans', 'Drip', 'Offers'])
                  FilterChip(
                    label: Text(
                      arabic
                          ? ['الكل', 'حبوب', 'ترشيح', 'عروض'][[
                              'All',
                              'Beans',
                              'Drip',
                              'Offers',
                            ].indexOf(c)]
                          : c,
                    ),
                    selected: c == 'Beans',
                    onSelected: (_) {},
                  ),
              ],
            ),
            _heading(
              arabic ? 'حبوب القهوة · 24 منتجًا' : 'Coffee beans · 24 products',
            ),
            _responsiveGrid(t, width, arabic, [0, 1, 2, 3, 4, 5]),
            _bottomNav(t, arabic),
          ],
        );
      case 'Product details':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _top(context, t, title),
            AspectRatio(
              aspectRatio: 1,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.asset(
                  'packages/new_coffee/assets/images/product.png',
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => ColoredBox(
                    color: t.disabled,
                    child: const Icon(AppIcons.coffee, size: 80),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              arabic ? 'قهوة كولومبيا · هويلا' : 'Colombia Huila',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w600,
                color: t.text,
              ),
            ),
            Text(
              arabic ? '٢٤ ر.س' : 'SAR 24',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: t.text,
              ),
            ),
            Text(
              arabic
                  ? '250 غ · تحميص متوسط · شوكولاتة وكراميل'
                  : '250 g · Medium roast · Chocolate & caramel',
              style: TextStyle(color: t.textSecondary),
            ),
            const SizedBox(height: 12),
            _quantity(t, arabic),
            const SizedBox(height: 8),
            action,
          ],
        );
      case 'Cart':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _top(context, t, title),
            _cartLine(t, arabic, 2),
            _cartLine(t, arabic, 1),
            _heading(arabic ? 'ملخص الطلب' : 'Order summary'),
            _summary(t, arabic),
            const SizedBox(height: 12),
            action,
          ],
        );
      case 'Checkout':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _top(context, t, title),
            _heading(arabic ? 'عنوان التوصيل' : 'Delivery address'),
            _infoCard(
              t,
              Icons.location_on_outlined,
              'Olaya · Riyadh',
              'Ahmed Al Saud · +966 5X XXX XXXX',
            ),
            const SizedBox(height: 10),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'Delivery', label: Text('Delivery')),
                ButtonSegment(value: 'Pickup', label: Text('Pickup')),
              ],
              selected: const {'Delivery'},
              onSelectionChanged: (_) {},
            ),
            _heading(arabic ? 'طريقة الدفع' : 'Payment method'),
            _infoCard(
              t,
              Icons.credit_card,
              'mada ·· 4242',
              'Default payment method',
            ),
            _heading(arabic ? 'ملخص الطلب' : 'Order summary'),
            _summary(t, arabic),
            action,
          ],
        );
      case 'Login':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 12),
            Center(
              child: Image.asset(
                'packages/new_coffee/assets/images/logo.png',
                width: 74,
                height: 74,
                errorBuilder: (_, __, ___) =>
                    Icon(Icons.coffee, size: 64, color: t.primary),
              ),
            ),
            _heading(arabic ? 'مرحبًا بعودتك' : 'Welcome back'),
            Text(
              arabic
                  ? 'سجّل الدخول لمتابعة طلباتك'
                  : 'Sign in to manage your orders',
              style: TextStyle(color: t.textSecondary),
            ),
            const SizedBox(height: 20),
            _routeField(
              t,
              arabic ? 'البريد الإلكتروني' : 'Email address',
              Icons.mail_outline,
            ),
            _routeField(
              t,
              arabic ? 'كلمة المرور' : 'Password',
              Icons.lock_outline,
            ),
            action,
            Center(
              child: TextButton(
                onPressed: () {},
                child: Text(arabic ? 'إنشاء حساب جديد' : 'Create an account'),
              ),
            ),
          ],
        );
      case 'Profile':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _top(context, t, title),
            CircleAvatar(
              radius: 38,
              backgroundColor: t.selected,
              child: Text(
                'أ',
                style: TextStyle(fontSize: 30, color: t.selectedText),
              ),
            ),
            Center(
              child: Text(
                'Ahmed Al Saud',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: t.text,
                ),
              ),
            ),
            Center(
              child: Text(
                'ahmed@example.com',
                style: TextStyle(color: t.textSecondary),
              ),
            ),
            for (final row in [
              'Personal information',
              'Addresses',
              'Payment methods',
              'Notifications',
              'Language',
            ])
              _infoCard(
                t,
                Icons.person_outline,
                arabic ? _localized(row, true) : row,
                'Manage your account',
              ),
            _bottomNav(t, arabic),
          ],
        );
      case 'Orders':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _top(context, t, title),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'Active', label: Text('Active')),
                ButtonSegment(value: 'Past', label: Text('Past')),
              ],
              selected: const {'Active'},
              onSelectionChanged: (_) {},
            ),
            _heading(
              arabic ? 'الطلب الحالي · #GS-4821' : 'Active order · #GS-4821',
            ),
            _infoCard(
              t,
              Icons.delivery_dining,
              arabic ? 'في الطريق إليك' : 'On the way',
              'Expected today · 3:15 PM',
            ),
            for (final s in [
              'Confirmed · 2:35 PM',
              'Preparing · 2:48 PM',
              'On the way · 3:02 PM',
            ])
              ListTile(
                leading: Icon(Icons.check_circle, color: t.success),
                title: Text(arabic ? _localized(s, true) : s),
              ),
            _cartLine(t, arabic, 2),
            _bottomNav(t, arabic),
          ],
        );
      case 'Loyalty':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _top(context, t, title),
            Card(
              color: t.selected,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      arabic ? 'رصيدك الحالي' : 'Available points',
                      style: TextStyle(color: t.selectedText),
                    ),
                    Text(
                      '2,450 pts',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        color: t.selectedText,
                      ),
                    ),
                    const Text('550 points to next reward'),
                  ],
                ),
              ),
            ),
            _heading(arabic ? 'مكافآت لك' : 'Rewards for you'),
            for (final r in [
              'Free espresso · 500 pts',
              'Free pastry · 1,200 pts',
            ])
              _infoCard(
                t,
                Icons.card_giftcard,
                arabic ? _localized(r, true) : r,
                'Redeem when ready',
              ),
            _bottomNav(t, arabic),
          ],
        );
      case 'Subscriptions':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _top(context, t, title),
            _infoCard(
              t,
              Icons.autorenew,
              arabic ? 'خطة القهوة الشهرية' : 'Monthly coffee plan',
              arabic
                  ? 'نشطة · التوصيل التالي 12 ديسمبر'
                  : 'Active · next delivery 12 Dec',
            ),
            _heading(arabic ? 'تفاصيل خطتك' : 'Plan details'),
            _infoCard(
              t,
              Icons.coffee,
              'Colombia Huila · 250 g',
              'Every 2 weeks · 48 SAR',
            ),
            _infoCard(
              t,
              Icons.location_on_outlined,
              'Olaya · Riyadh',
              'Edit delivery address',
            ),
            OutlinedButton(
              onPressed: () {},
              child: Text(arabic ? 'إيقاف مؤقت' : 'Pause subscription'),
            ),
            action,
            _bottomNav(t, arabic),
          ],
        );
      default:
        return Column(
          children: [
            _top(context, t, title),
            _heading(
              arabic ? 'حالة واقعية تجريبية' : 'Populated synthetic state',
            ),
            _sampleProduct(t, width: 300, arabic: arabic),
          ],
        );
    }
  }

  Widget _top(
    BuildContext context,
    CatalogTokens t,
    String title, {
    bool showBack = true,
  }) => Row(
    children: [
      if (showBack)
        IconButton(
          onPressed: () {},
          tooltip: 'Back',
          icon: Icon(
            arabic ? Icons.arrow_forward : Icons.arrow_back,
            color: t.text,
          ),
        ),
      Expanded(
        child: Text(
          title,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: t.text,
          ),
        ),
      ),
      IconButton(
        onPressed: () {},
        tooltip: 'Notifications',
        icon: Icon(Icons.notifications_none, color: t.text),
      ),
    ],
  );

  Widget _search(CatalogTokens t) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: TextField(
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.search),
        hintText: arabic
            ? 'ابحث عن قهوتك المفضلة'
            : 'Search your favorite coffee',
        filled: true,
        fillColor: t.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide(color: t.border),
        ),
      ),
    ),
  );
  Widget _heading(String value) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Text(
      value,
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
    ),
  );
  Widget _button(CatalogTokens t, String label) =>
      SizedBox(height: 52, child: sideButton(t, label));
  Widget sideButton(CatalogTokens t, String label) {
    if (side == CatalogSide.current)
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: CustomBtn(
          text: label,
          height: 52,
          borderRadius: 12,
          onPressed: () {},
        ),
      );
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: t.primary,
        foregroundColor: t.onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: () {},
      child: Text(
        label,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _responsiveGrid(
    CatalogTokens t,
    double width,
    bool arabic,
    List<int> items,
  ) {
    final gutter = width < 600 ? 12.0 : 16.0;
    final cols = v3ProductColumnsForWidth(width);
    final tile = v3ProductTileWidthForWidth(width);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$cols columns · ${tile.round()} px tiles · gutter ${gutter.round()}',
          style: TextStyle(fontSize: 11, color: t.textSecondary),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: gutter,
          runSpacing: gutter,
          children: [
            for (final _ in items)
              SizedBox(
                width: tile,
                child: _sampleProduct(t, width: tile, arabic: arabic),
              ),
          ],
        ),
      ],
    );
  }

  Widget _quantity(CatalogTokens t, bool arabic) => Row(
    children: [
      IconButton.filledTonal(
        onPressed: () {},
        tooltip: 'Decrease',
        icon: const Icon(Icons.remove),
        constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      ),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12),
        child: Text(
          '2',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ),
      IconButton.filledTonal(
        onPressed: () {},
        tooltip: 'Increase',
        icon: const Icon(Icons.add),
        constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      ),
    ],
  );
  Widget _cartLine(CatalogTokens t, bool arabic, int qty) => Card(
    margin: const EdgeInsets.symmetric(vertical: 5),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset(
              'packages/new_coffee/assets/images/product.png',
              width: 72,
              height: 72,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                width: 72,
                height: 72,
                color: t.disabled,
                child: const Icon(Icons.coffee),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  arabic ? 'قهوة كولومبيا' : 'Colombia Huila',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const Text('250 g · Medium roast'),
                const Text(
                  'SAR 28',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          Text('×$qty'),
        ],
      ),
    ),
  );
  Widget _summary(CatalogTokens t, bool arabic) => Column(
    children: [
      for (final row in [
        ['Subtotal', '56 SAR'],
        ['Delivery', '8 SAR'],
        ['Total', '64 SAR'],
      ])
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              Expanded(child: Text(arabic ? _localized(row[0], true) : row[0])),
              Text(row[1], style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        ),
    ],
  );
  Widget _infoCard(
    CatalogTokens t,
    IconData icon,
    String title,
    String subtitle,
  ) => Card(
    margin: const EdgeInsets.symmetric(vertical: 5),
    child: ListTile(
      minLeadingWidth: 24,
      leading: Icon(icon, color: t.primary),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: Icon(arabic ? Icons.chevron_left : Icons.chevron_right),
      onTap: () {},
    ),
  );
  Widget _routeField(CatalogTokens t, String hint, IconData icon) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      decoration: InputDecoration(
        prefixIcon: Icon(icon),
        hintText: hint,
        filled: true,
        fillColor: t.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
  );
  Widget _bottomNav(CatalogTokens t, bool arabic) => Padding(
    padding: const EdgeInsets.only(top: 18),
    child: NavigationBar(
      height: side == CatalogSide.current ? 64 : math.max(64, 40 + 20 * scale),
      selectedIndex: 0,
      destinations: [
        NavigationDestination(
          icon: const Icon(Icons.home_outlined),
          label: arabic ? 'الرئيسية' : 'Home',
        ),
        NavigationDestination(
          icon: const Icon(Icons.search),
          label: arabic ? 'البحث' : 'Search',
        ),
        NavigationDestination(
          icon: const Icon(Icons.receipt_long_outlined),
          label: arabic ? 'الطلبات' : 'Orders',
        ),
        NavigationDestination(
          icon: const Icon(Icons.person_outline),
          label: arabic ? 'حسابي' : 'Profile',
        ),
      ],
      onDestinationSelected: (_) {},
    ),
  );
}

String _localized(String english, bool arabic) {
  if (!arabic) return english;
  return switch (english) {
    'Home' => 'الرئيسية',
    'Product listing' => 'المنتجات',
    'Product details' => 'تفاصيل المنتج',
    'Cart' => 'السلة',
    'Checkout' => 'إتمام الطلب',
    'Login' => 'تسجيل الدخول',
    'Profile' => 'حسابي',
    'Orders' => 'طلباتي',
    'Loyalty' => 'الولاء والمكافآت',
    'Subscriptions' => 'الاشتراكات',
    'Personal information' => 'المعلومات الشخصية',
    'Addresses' => 'العناوين',
    'Payment methods' => 'طرق الدفع',
    'Notifications' => 'الإشعارات',
    'Language' => 'اللغة',
    'Confirmed · 2:35 PM' => 'تم التأكيد · ٢:٣٥ م',
    'Preparing · 2:48 PM' => 'قيد التحضير · ٢:٤٨ م',
    'On the way · 3:02 PM' => 'في الطريق · ٣:٠٢ م',
    'Free espresso · 500 pts' => 'إسبريسو مجاني · ٥٠٠ نقطة',
    'Free pastry · 1,200 pts' => 'معجنات مجانية · ١٢٠٠ نقطة',
    _ => english,
  };
}
