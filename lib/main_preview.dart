import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/app.dart';
import 'package:new_coffee/core/constant/app_constant.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/preview/preview_bridge.dart';
import 'package:new_coffee/core/preview/preview_page_routes.dart';
import 'package:new_coffee/core/preview/preview_section.dart';
import 'package:new_coffee/core/navigation/root_navigator.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/core/startup/preview_theme.dart';
import 'package:new_coffee/core/theme/theme_mode_cubit.dart';
import 'package:new_coffee/features/design/data/design_preview_store.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/design/presentation/manager/design/design_cubit.dart';
import 'package:new_coffee/features/design/presentation/manager/design/design_state.dart';
import 'package:new_coffee/features/main/presentation/manager/main/main_cubit.dart';
import 'package:new_coffee/features/main/presentation/views/main_page.dart';
import 'package:new_coffee/features/home/presentation/views/see_all_products_page.dart';
import 'package:new_coffee/features/menu/data/repositories/product_repository.dart';
import 'package:new_coffee/features/menu/presentation/views/product_details_page.dart';

/// Preview mode entry point for the Customer App.
///
/// This runs inside an iframe in the Admin App's Visual Editor — the app
/// itself, not a copy of it. The editor drives it through [PreviewBridge]:
///
/// - PREVIEW_INITIALIZE / APPLY_DESIGN_CONFIG / UPDATE_PROPERTY / ADD /
///   REMOVE / REORDER: apply the document the editor sends through
///   [DesignPreviewStore], so the preview goes through the exact pipeline
///   the phone uses for a published design.
/// - LOAD_PAGE: opens the tab the editor asked for.
/// - SET_LANGUAGE / SET_THEME_MODE: change only this iframe's language and
///   light/dark mode; the customer's saved preferences are never written.
/// - SELECT_ELEMENT: highlights the section the editor pointed at.
/// - PREVIEW_READY / ELEMENT_SELECTED / PROPERTY_UPDATED / TREE_UPDATED:
///   flow back to the editor.
///
/// The design never persists from here: the store is memory-only, so closing
/// the preview leaves the published design as it is.
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Preview mode stays memory-only, including locale and theme preferences.
  SupabaseService.enterPreviewMode();
  // يعرض المحاكي الكتالوج الحقيقي، وتستخدم شاشة الدخول مصادقة العميل عبر Supabase.
  // بقية عمليات الكتابة تظل مغلقة بطبقات المعاينة. فشل الشبكة يترك
  // الكتالوج فارغًا ولا يعطل المعاينة.
  try {
    await SupabaseService.init();
  } catch (_) {
    // السبب محفوظ في SupabaseService.initialisationError؛ المعاينة تعمل
    // بلا كتالوج بدل أن تعلق على إقلاع معطّل.
  }
  // The editor owns the preview language. It lives in the iframe URL so the
  // choice survives a reload without ever touching the customer preference.
  _applyUrlLanguage();
  applyPreviewTheme();

  runApp(const PreviewApp());
}

/// Preview language from the editor's iframe URL.
void _applyUrlLanguage() {
  if (!kIsWeb) return;
  final language = Uri.base.queryParameters['language'];
  if (language == 'ar') {
    AppLocale.instance.setPreviewLanguage(AppLanguage.arabic);
  } else if (language == 'en') {
    AppLocale.instance.setPreviewLanguage(AppLanguage.english);
  }
}

/// Preview light/dark mode from the editor's iframe URL.
ThemeMode? _urlThemeMode() {
  if (!kIsWeb) return null;
  return switch (Uri.base.queryParameters['theme']) {
    'dark' => ThemeMode.dark,
    'light' => ThemeMode.light,
    _ => null,
  };
}

/// The preview root: wraps the real [MyApp] with nothing but preview wiring.
class PreviewApp extends StatefulWidget {
  const PreviewApp({super.key});

  @override
  State<PreviewApp> createState() => _PreviewAppState();
}

class _PreviewAppState extends State<PreviewApp> {
  final PreviewBridge _bridge = PreviewBridge();
  StreamSubscription<DesignState>? _designSubscription;

  /// رسالة مظهر وصلت قبل أن يبنى جذر التطبيق؛ تُطبَّق في أول إطار متاح.
  ThemeMode? _pendingPreviewTheme;

  /// الصفحة التي يشاهدها الموظف في المحاكي الآن — شجرتها هي التي تُرسل
  /// راجعة إلى لوحة الطبقات. الافتتاحية دائمًا الرئيسية.
  String _currentPreviewPage = 'home';
  int _pageLoadId = 0;

  @override
  void initState() {
    super.initState();
    _initializeFromUrl();
  }

  @override
  void dispose() {
    _designSubscription?.cancel();
    _bridge.dispose();
    super.dispose();
  }

  void _initializeFromUrl() {
    if (!kIsWeb) return;
    final uri = Uri.base;
    // The runtime is launched only by the Studio's isolated preview frame.
    // A direct launch can still render the app, but it does not activate the
    // privileged editor bridge without the explicit safety marker.
    if (uri.queryParameters['previewSafety'] != '1') return;
    final sessionId = uri.queryParameters['sessionId'];
    if (sessionId == null || sessionId.isEmpty) return;
    _bridge.initialize(
      sessionId,
      parentOrigin: uri.queryParameters['parentOrigin'],
    );
    _setupMessageHandlers();
  }

  void _setupMessageHandlers() {
    _bridge
      ..onMessage(PreviewMessageType.previewInitialize, _applyDocument)
      ..onMessage(PreviewMessageType.applyDesignConfig, _applyDocument)
      ..onMessage(PreviewMessageType.updateProperty, _applyDocument)
      ..onMessage(PreviewMessageType.addComponent, _applyDocument)
      ..onMessage(PreviewMessageType.removeComponent, _applyDocument)
      ..onMessage(PreviewMessageType.reorderComponent, _applyDocument)
      ..onMessage(PreviewMessageType.loadPage, _handleLoadPage)
      ..onMessage(PreviewMessageType.selectElement, _handleSelectElement)
      ..onMessage(PreviewMessageType.previewRefresh, _handleRefresh)
      ..onMessage(PreviewMessageType.setLanguage, _handleSetLanguage)
      ..onMessage(PreviewMessageType.setThemeMode, _handleSetThemeMode)
      ..onMessage(
        PreviewMessageType.setInteractiveMode,
        _handleSetInteractiveMode,
      );
    _watchDesignForTreeUpdates();
  }

  /// كل تغيّر في مستند المعاينة يُبلّغ به المحرّر (COMPONENT_TREE_UPDATED)
  /// حتى تظل لوحة الطبقات متزامنة مع ما يرسمه الهاتف.
  void _watchDesignForTreeUpdates() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = rootNavigatorKey.currentContext;
      if (context == null || !mounted) return;
      _designSubscription = context.read<DesignCubit>().stream.listen(
        (_) => _sendTreeUpdate(),
      );
    });
  }

  void _sendTreeUpdate() {
    if (!_bridge.isActive) return;
    final document = DesignPreviewStore.instance.document;
    if (document == null) return;
    final design = PublishedDesign.fromJson(document);
    if (design == null) return;
    // الشجرة تُرسل للصفحة التي يشاهدها الموظف في المحاكي، لا الرئيسية دائمًا:
    // لوحة الطبقات تتزامن مع ما يرسم الهاتف فعليًا لكل صفحة على حدة.
    final pageId = _currentPreviewPage;
    final root = design.toDocument()['pages'] as List?;
    if (root is! List || root.isEmpty) return;
    final page = root.firstWhere(
      (entry) => entry is Map && entry['page'] == pageId,
      orElse: () => null,
    );
    if (page is! Map) return;
    final children = page['root'] is Map
        ? (page['root'] as Map)['children']
        : null;
    if (children is! List) return;
    _bridge.sendTreeUpdated(
      pageId: pageId,
      nodes: [
        for (final node in children)
          if (node is Map)
            Map<String, dynamic>.from(node)
          else
            <String, dynamic>{},
      ],
    );
  }

  /// إعدادات العرض التي يرسلها المحرّر مع كل مستند: لغة ووضع فاتح/داكن
  /// للمعاينة فقط. القيم التالفة تُتجاهل، فلا يرتدّ الإطار إلى لغة عشوائية.
  void _applyPreviewSettings(Map<String, dynamic> payload) {
    final language = payload['previewLanguage'] ?? payload['language'];
    if (language == 'ar') {
      AppLocale.instance.setPreviewLanguage(AppLanguage.arabic);
    } else if (language == 'en') {
      AppLocale.instance.setPreviewLanguage(AppLanguage.english);
    }
    final mode = payload['previewThemeMode'] ?? payload['mode'];
    final themeMode = switch (mode) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => null,
    };
    if (themeMode == null) return;
    _applyPreviewThemeMode(themeMode);
  }

  /// الوضع قد يصل في نفس لحظة إقلاع الإطار، قبل أن يصبح جذر التطبيق جاهزًا.
  /// لا نضيع الاختيار ولا نلمس تفضيل الزبون المحفوظ: نؤجّله لإطار واحد.
  void _applyPreviewThemeMode(ThemeMode mode) {
    final context = rootNavigatorKey.currentContext;
    if (context != null) {
      context.read<ThemeModeCubit>().setPreviewMode(mode);
      return;
    }
    _pendingPreviewTheme = mode;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final context = rootNavigatorKey.currentContext;
      if (context == null) return;
      final pending = _pendingPreviewTheme;
      _pendingPreviewTheme = null;
      if (pending != null) {
        context.read<ThemeModeCubit>().setPreviewMode(pending);
      }
    });
  }

  /// أي رسالة تحرير تحمل `designDocument` في حمولتها تطبّق كاملة: المحرّر
  /// يملك حالة الوثيقة، والهاتف يرسم ما أُرسل لا ما خمّنه.
  Future<void> _applyDocument(PreviewMessage message) async {
    _applyPreviewSettings(message.payload);
    final raw = message.payload['designDocument'];
    final context = rootNavigatorKey.currentContext;
    if (raw is! Map || context == null) {
      _ack(message, error: 'design_preview_unavailable');
      return;
    }
    try {
      final document = Map<String, dynamic>.from(raw);
      if (PublishedDesign.fromJson(document) == null) {
        _ack(message, error: 'design_document_invalid');
        return;
      }
      DesignPreviewStore.instance.setDocument(document);
      final designLoad = context.read<DesignCubit>().load(forceRefresh: true);
      if (message.type == PreviewMessageType.previewInitialize &&
          message.payload['pageId'] is String) {
        await _handleLoadPage(message);
      }
      await designLoad;
      await WidgetsBinding.instance.endOfFrame;
      if (mounted) _ack(message);
    } catch (_) {
      if (mounted) _ack(message, error: 'design_document_apply_failed');
    }
  }

  void _ack(PreviewMessage message, {String? error}) {
    _bridge.sendPropertyUpdated(
      componentId: message.payload['componentId'] as String? ?? '',
      propertyKey: message.payload['propertyKey'] as String? ?? '',
      value: message.payload['value'],
      requestId: message.messageId,
      success: error == null,
      error: error,
    );
  }

  Future<void> _handleLoadPage(PreviewMessage message) async {
    final pageId = message.payload['pageId'];
    if (pageId is! String) return;
    // الصفحة المعروضة الآن هي التي تُبلّغ شجرتها الراجعة إلى المحرّر.
    _currentPreviewPage = pageId;
    final loadId = ++_pageLoadId;
    final navigator = rootNavigatorKey.currentState;
    if (navigator == null) return;
    if (pageId == 'see_all_products') {
      final context = rootNavigatorKey.currentContext;
      if (context == null) return;
      try {
        final products = await context.read<CatalogRepository>().getProducts(
          limit: 100,
        );
        if (!mounted || loadId != _pageLoadId) return;
        navigator.pushNamedAndRemoveUntil(
          SeeAllProductsPage.routeName,
          (route) => route.isFirst,
          arguments: SeeAllProductsArgs(
            title: S.allProducts,
            products: products,
          ),
        );
      } catch (_) {
        if (!mounted || loadId != _pageLoadId) return;
        _bridge.sendPreviewError('تعذر تحميل المنتجات لعرضها في المعاينة.');
      }
      return;
    }
    // التبويبات الخمسة تُفتح بإعادة فتح MainPage بتبويبها — نفس ما يستدعي
    // التطبيق نفسه، وinitialTab يقرأه MainPage الجديد عند إنشائه.
    if (pageId == 'product_details') {
      final context = rootNavigatorKey.currentContext;
      if (context == null) return;
      try {
        final products = await context.read<CatalogRepository>().getProducts(
          limit: 1,
        );
        if (!mounted || loadId != _pageLoadId) return;
        if (products.isEmpty) {
          _bridge.sendPreviewError(
            'لا يوجد منتج متاح لفتح صفحة تفاصيل المنتج في المعاينة.',
          );
          return;
        }
        navigator.pushNamedAndRemoveUntil(
          ProductDetailsPage.routeName,
          (route) => route.isFirst,
          arguments: products.first,
        );
      } catch (_) {
        if (!mounted || loadId != _pageLoadId) return;
        _bridge.sendPreviewError('تعذر تحميل منتج لعرض تفاصيله في المعاينة.');
      }
      return;
    }
    switch (pageId) {
      case 'home':
        MainCubit.initialTab = 0;
      case 'categories':
        MainCubit.initialTab = 1;
      case 'cart':
        MainCubit.initialTab = 2;
      case 'favourites':
        MainCubit.initialTab = 3;
      case 'settings':
        MainCubit.initialTab = 4;
      default:
        // كل شاشة أخرى لها مسار ثابت بلا وسيطات — يُفتح من جديد فوق
        // الجذر، فلا تتراكم رصة من معاينة إلى أخرى، وتبقى زر الرجوع
        // يصل للجذر لا لشاشة سابقة في المعاينة.
        final routeName = previewPageRoutes[pageId];
        if (routeName == null) return;
        navigator.pushNamedAndRemoveUntil(routeName, (route) => route.isFirst);
        return;
    }
    // MainCubit الجديد يقرأ initialTab عند الإنشاء، لذا إعادة فتح الصفحة
    // الرئيسية مع إبقاء الجذر هي الانتقال الحقيقي بين التبويبات.
    navigator.pushNamedAndRemoveUntil(
      MainPage.routeName,
      (route) => route.isFirst,
    );
  }

  void _handleSelectElement(PreviewMessage message) {
    final componentId = message.payload['componentId'];
    if (componentId is String) previewSelectedSectionId.value = componentId;
  }

  void _handleRefresh(PreviewMessage message) {
    // الرجوع إلى المنشور الحقيقي: مسح المستند المُدفع، ثم القراءة من القاعدة.
    DesignPreviewStore.instance.setDocument(null);
    BlocProvider.of<DesignCubit>(rootNavigatorKey.currentContext!)
        .load(forceRefresh: true);
  }

  void _handleSetLanguage(PreviewMessage message) {
    final language = message.payload['language'];
    if (language == 'ar') {
      AppLocale.instance.setPreviewLanguage(AppLanguage.arabic);
    } else if (language == 'en') {
      AppLocale.instance.setPreviewLanguage(AppLanguage.english);
    } else {
      return;
    }
    _ack(message);
  }

  void _handleSetThemeMode(PreviewMessage message) {
    final mode = message.payload['mode'];
    final themeMode = switch (mode) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => null,
    };
    if (themeMode == null) return;
    _applyPreviewThemeMode(themeMode);
    _ack(message);
  }

  void _handleSetInteractiveMode(PreviewMessage message) {
    previewInteractiveMode.value = message.payload['enabled'] == true;
    _ack(message);
  }

  @override
  Widget build(BuildContext context) {
    // يقرأ المنشور عند الإقلاع — بلا currentRoute ولا onboarding، لأن إطار
    // المعاينة يبدأ من الشاشة الرئيسية دائمًا. التوجيه نفسه في الكود الحقيقي:
    // الزائر المجهول يُوجّه لتسجيل الدخول، أما المعاينة فتجتاز ذلك بمسار
    // الرئيسية صراحة — نفس MyApp ونفس MainPage، بلا شاشة دخول داخل الإطار.
    return AbsorbPointer(
      absorbing: false,
      child: MyApp(
        currentRoute: AppConstant.homeRoute,
        onboardingDone: true,
        initialThemeMode: _urlThemeMode() ?? ThemeMode.light,
        previewMode: true,
      ),
    );
  }
}
