import 'package:admin_app/features/visual_editor/presentation/manager/visual_editor_cubit.dart'
    show OutboundMessage;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/features/banners/di/banners_dependencies.dart';
import 'package:admin_app/features/visual_editor/domain/design_contract.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/visual_editor/domain/preview_protocol.dart';
import 'package:admin_app/features/visual_editor/domain/visual_editor_models.dart';
import 'package:admin_app/features/visual_editor/presentation/widgets/native_design_preview.dart';

import 'preview_panel_stub.dart'
    if (dart.library.js_interop) 'preview_panel_web.dart'
    if (dart.library.io) 'preview_panel_windows.dart'
    as preview_platform;

/// أحجام المعاينة: خمسة أجهزة، عرضها وارتفاعها المنطقي هو المرسوم، فما
/// يراه الموظف في المحرّر هو ما سيراه الزبون على جهاز مثله.
enum PreviewDevice {
  phoneSmall('موبايل صغير', AppIcons.smartPhone01, 13, 360, 740),
  phone('موبايل متوسط', AppIcons.smartPhone01, 16, 390, 844),
  phoneLarge('موبايل كبير', AppIcons.smartPhone01, 19, 430, 932),
  tabletPortrait('تابلت عمودي', Icons.tablet_outlined, 16, 768, 1024),
  tabletLandscape('تابلت أفقي', Icons.tablet, 16, 1024, 768);

  const PreviewDevice(
    this.label,
    this.icon,
    this.iconSize,
    this.width,
    this.height,
  );

  final String label;
  final IconData icon;

  /// حجم أيقونة الجهاز في القائمة — يكبر مع حجم الشاشة نفسه فتُقرأ
  /// درجات الحجم بنظرة.
  final double iconSize;
  final double width;
  final double height;
}

/// عنوان URL لـ Customer Flutter Web في وضع المعاينة.
///
/// الهدف يُقرأ من إعداد بيئة التشغيل (`--dart-define=PREVIEW_BASE_URL=...`)،
/// ومنه تُبنى معلمات الجلسة واللغة والمظهر. دالة مستقلة لأن إعادة تحميل
/// الإطار تحتاج نفس الرابط الذي يبدأ به، ولأن اختبار الرابط لا يحتاج بناء
/// الشجرة كلها.
String buildPreviewUrl(
  String? sessionId,
  String? parentOrigin, {
  PreviewLanguage language = PreviewLanguage.arabic,
  PreviewThemeMode themeMode = PreviewThemeMode.light,
}) {
  const configured = String.fromEnvironment('PREVIEW_BASE_URL');
  final baseUrl = configured.isEmpty
      ? preview_platform.defaultPreviewUrl()
      : configured;
  // قاعدة قد تنتهي بـ '/' (رابط صفحة GitHub Pages) لا تجوز أن تتضاعف:
  // `…/preview//?…` رابط مشوّه يُربك الجلسة.
  final trimmed = baseUrl.endsWith('/')
      ? baseUrl.substring(0, baseUrl.length - 1)
      : baseUrl;
  final params = {
    'mode': 'preview',
    'previewSafety': '1',
    'sessionId': ?sessionId,
    'parentOrigin': ?parentOrigin,
    // الإطار الجديد يقلع بالاختيار الحالي قبل وصول أول رسالة، فلا يومض
    // بلغة الزبون أو مظهره المحفوظ ثم يعود إلى ما اختاره الموظف.
    'language': language.value,
    'theme': themeMode.value,
  };
  return '$trimmed/?${Uri(queryParameters: params).query}';
}

/// حاوية المعاينة المركزية.
///
/// على Web تعرض Customer Flutter Web داخل HtmlElementView (iframe).
/// على غير Web تعرض لوحة توجيهية بدلًا منه.
///
/// الرسائل الصادرة تلتقط من الحالة: كل رسالة يُطلقها الـ Cubit تُرسل مرة
/// واحدة بمعرفّها، والرسائل الواردة تمر عبر منصة المعاينة.
class PreviewPanel extends StatefulWidget {
  static bool get liveSupported => preview_platform.supportsLiveWebview;
  final ValueChanged<bool>? onLocalChanged;

  const PreviewPanel({
    super.key,
    required this.pageId,
    required this.sessionId,
    required this.zoom,
    this.device = PreviewDevice.phone,
    required this.onElementSelected,
    required this.onPreviewReady,
    required this.onPreviewError,
    required this.onPropertyUpdated,
    required this.onTreeUpdated,
    this.outboundMessageType,
    this.outboundPayload,
    this.outboundMessageId,
    this.takePreviewMessages,
    this.components = const [],
    this.theme = DesignTheme.none,
    this.selectedComponentId,
    this.reloadToken = 0,
    this.previewLanguage = PreviewLanguage.arabic,
    this.previewThemeMode = PreviewThemeMode.light,
    this.onConnectionChanged,
    this.onLocalChanged,
    this.isDragSourceActive = false,
    this.isInteractiveMode = false,
  });

  final String pageId;
  final String? sessionId;
  final double zoom;

  /// الجهاز المعروض — يحكم عرض الإطار وارتفاعه لا رقم مخفي.
  final PreviewDevice device;
  final void Function(dynamic data) onElementSelected;
  final void Function(dynamic data) onPreviewReady;
  final void Function(dynamic data) onPreviewError;
  final void Function(dynamic data) onPropertyUpdated;
  final void Function(dynamic data) onTreeUpdated;

  /// آخر رسالة صادرة ترسلها الـ Cubit عبر الحالة.
  final VisualEditorMessageType? outboundMessageType;
  final Map<String, dynamic>? outboundPayload;
  final String? outboundMessageId;
  final List<OutboundMessage> Function()? takePreviewMessages;

  /// مكوّنات الصفحة الحالية لرسم المعاينة الأصلية على غير الويب.
  final List<EditableComponent> components;

  /// طبقة الشكل الحالية للمعاينة الأصلية.
  final DesignTheme theme;

  /// المكوّن المحدد — يُبرز في المعاينة الأصلية.
  final String? selectedComponentId;

  /// يرتفع بمقدار واحد عند طلب إعادة تحميل المعاينة (زر Reload أو ساعة
  /// الانقطاع) — التغيّر بينه وبين القديم هو الإشارة الوحيدة.
  final int reloadToken;

  /// لغة ووضع المعاينة. يُرسلان في الرابط عند كل تحميل، وفي الرسائل عند
  /// التبديل، وفي مستند التهيئة؛ ولا يُكتبان في تفضيلات تطبيق العميل.
  final PreviewLanguage previewLanguage;
  final PreviewThemeMode previewThemeMode;

  /// كل انتقال في حالة قناة المعاينة يُبلّغ به المالك (الـ Cubit) ليصل
  /// للمؤشر والرسالة التشخيصية.
  final void Function(PreviewConnection connection, String? reason)?
  onConnectionChanged;

  /// استبدل WebView/iframe مؤقتًا أثناء السحب حتى لا يحجب أحداث الإفلات.
  final bool isDragSourceActive;
  final bool isInteractiveMode;

  @override
  State<PreviewPanel> createState() => _PreviewPanelState();
}

class _PreviewPanelState extends State<PreviewPanel> {
  static int _nextFrame = 0;
  late final _iframeViewType = kIsWeb
      ? 'visual-editor-preview-${_nextFrame++}'
      : 'visual-editor-preview-iframe';

  /// origin لوحة الأدمن: الأب المتوقع للمعاينة في الاتجاهين.
  String? _parentOrigin;

  /// ساعة الانقطاع: بلا PREVIEW_READY خلال مهلة تعيد المحاولة تلقائيًا.
  Timer? _watchdog;
  int _autoReloads = 0;
  static const int _maxAutoReloads = 3;
  // أول إقلاع لتطبيق العميل في وضع debug يحمّل آلاف وحدات DDC وقد يتجاوز
  // الدقيقة — إقلاع أسرع من ذلك يُقتل بالساعة قبل أن يعلم جاهزيته. المحاولات
  // اللاحقة أقصر لأن الوحدات مخبّأة.
  static const Duration _firstWatchdog = Duration(seconds: 90);
  static const Duration _retryWatchdog = Duration(seconds: 30);

  /// حالة القناة للغطاء المرئي فوق الإطار، وآخر رسالة تشخيص.
  final ValueNotifier<PreviewConnection> _connection = ValueNotifier(
    PreviewConnection.connecting,
  );
  String? _statusMessage;
  bool _preferNative = false;
  bool _livePreviewUnavailable = false;
  List<String> _publishedBannerImages = const [];

  /// آخر رسالة صادرة مُرسلة فعليًا — إعادة البناء المتكرر للوحة لا يعني
  /// رسالة جديدة، والمعرّف نفسه يُرسل مرة واحدة لا في كل إطار.
  String? _lastSentMessageId;

  String _previewUrl() => buildPreviewUrl(
    widget.sessionId,
    _parentOrigin,
    language: widget.previewLanguage,
    themeMode: widget.previewThemeMode,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onLocalChanged?.call(!preview_platform.supportsLiveWebview);
      _deliverOutbound();
    });
    _loadPublishedBannerImages();
    if (preview_platform.supportsLiveWebview) {
      if (kIsWeb) {
        _parentOrigin = Uri.base.origin;
      } else {
        // داخل WebView2 لا يوجد أب حقيقي: origin العميل نفسه هو مصدر
        // الرسائل في الاتجاهين، فنمرّه ليتحقق جسر العميل منه كما على الويب.
        _parentOrigin = previewOriginOf(
          buildPreviewUrl(widget.sessionId, null),
        );
      }
      _registerIframeView();
      _armWatchdog(first: true);
    } else {
      // المعاينة الأصلية ترسم من الحالة مباشرة — القناة حيّة بلا إطار.
      widget.onConnectionChanged?.call(PreviewConnection.connected, null);
    }
  }

  Future<void> _loadPublishedBannerImages() async {
    try {
      final now = DateTime.now().toUtc();
      final banners = await BannersDependencies.repository.loadBanners();
      if (!mounted) return;
      setState(() {
        _publishedBannerImages = [
          for (final banner in banners)
            if (banner.isPublished &&
                (banner.startsAt == null ||
                    !now.isBefore(banner.startsAt!.toUtc())) &&
                (banner.endsAt == null || !now.isAfter(banner.endsAt!.toUtc())))
              banner.imageUrl,
        ];
      });
    } catch (_) {
      // The native preview remains available if the banner query is offline.
    }
  }

  void _armWatchdog({bool first = false}) {
    if (!preview_platform.supportsLiveWebview) return;
    _watchdog?.cancel();
    _watchdog = Timer(
      first ? _firstWatchdog : _retryWatchdog,
      _onWatchdogExpired,
    );
  }

  /// بلا جاهزية خلال المهلة: محاولتان تلقائيّتان بإعادة تحميل الإطار ثم
  /// حالة Error برسالة مفهومة — بدل شاشة بيضاء صامتة.
  void _onWatchdogExpired() {
    if (!mounted || !preview_platform.supportsLiveWebview) return;
    if (_autoReloads >= _maxAutoReloads) {
      _watchdog?.cancel();
      _statusMessage =
          'المعاينة الحية غير متاحة؛ يعرض المحرر معاينة محلية قابلة للتحديث.';
      _connection.value = PreviewConnection.error;
      widget.onConnectionChanged?.call(PreviewConnection.error, _statusMessage);
      if (mounted) {
        setState(() => _livePreviewUnavailable = true);
        widget.onLocalChanged?.call(true);
      }
      return;
    }
    _autoReloads++;
    widget.onConnectionChanged?.call(
      PreviewConnection.connecting,
      'المعاينة لم تستجب — إعادة اتصال تلقائية ($_autoReloads/$_maxAutoReloads)',
    );
    preview_platform.reloadPreviewView(
      viewType: _iframeViewType,
      url: _previewUrl(),
    );
    _armWatchdog();
  }

  void _registerIframeView() {
    preview_platform.registerPreviewView(
      viewType: _iframeViewType,
      url: _previewUrl(),
      sessionId: widget.sessionId,
      parentOrigin: _parentOrigin,
      onElementSelected: (data) {
        if (mounted && !_preferNative && !_livePreviewUnavailable) {
          widget.onElementSelected(data);
        }
      },
      onPreviewReady: (data) {
        if (!mounted || _preferNative) return;
        widget.onPreviewReady(data);
        _sendInteractiveMode();
      },
      onPreviewError: (data) {
        if (mounted && !_preferNative && !_livePreviewUnavailable) {
          widget.onPreviewError(data);
        }
      },
      onPropertyUpdated: (data) {
        if (mounted && !_preferNative && !_livePreviewUnavailable) {
          widget.onPropertyUpdated(data);
        }
      },
      onTreeUpdated: (data) {
        if (mounted && !_preferNative && !_livePreviewUnavailable) {
          widget.onTreeUpdated(data);
        }
      },
      onConnectionState: (connection, reason) {
        // الغطاء والمؤشر يقرآن نفس الحالة: تحديث موحّد بلا مسارين.
        if (!mounted || _preferNative) return;
        if (_connection.value != connection) {
          _statusMessage = reason;
          _connection.value = connection;
        } else if (reason != null) {
          _statusMessage = reason;
          _connection.value = connection;
        }
        if (connection == PreviewConnection.connected) {
          // وصلت إشارة حياة: الساعة تُفصل والمحاولات تعود صفر.
          _watchdog?.cancel();
          _autoReloads = 0;
          if (_livePreviewUnavailable && mounted) {
            setState(() => _livePreviewUnavailable = false);
            widget.onLocalChanged?.call(_preferNative);
          }
        }
        widget.onConnectionChanged?.call(connection, reason);
      },
    );
  }

  @override
  void didUpdateWidget(PreviewPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.reloadToken != oldWidget.reloadToken &&
        preview_platform.supportsLiveWebview) {
      _autoReloads = 0;
      _reloadManually();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onLocalChanged?.call(false);
      });
    }
    if (widget.isInteractiveMode != oldWidget.isInteractiveMode) {
      _sendInteractiveMode();
    }
    // Language and theme changes arrive here as outbound SET_LANGUAGE /
    // SET_THEME_MODE messages. Deliver them to the live preview in place;
    // changing display settings must not reload the emulator.
    _deliverOutbound();
  }

  /// العودة لمحاولة المعاينة الحية بعد تشغيل تطبيق العميل.
  void _retryLivePreview() {
    setState(_reloadManually);
    widget.onLocalChanged?.call(false);
  }

  /// إعادة التحميل بيد الموظف (زر Reload) — الطابور يُحفظ فآخر مستند
  /// يعود أول ما تعلن المعاينة الجديدة جاهزيتها.
  void _reloadManually() {
    _preferNative = false;
    _livePreviewUnavailable = false;
    _statusMessage = 'إعادة تحميل المعاينة…';
    _connection.value = PreviewConnection.connecting;
    preview_platform.reloadPreviewView(
      viewType: _iframeViewType,
      url: _previewUrl(),
    );
    _armWatchdog();
  }

  @override
  void dispose() {
    _watchdog?.cancel();
    preview_platform.disposePreviewView(_iframeViewType);
    _connection.dispose();
    super.dispose();
  }

  /// رسالة صادرة واحدة لكل معرّف: اللقطة نفسها قد تُبني عدة مرات دون أن
  /// تعني إرسالًا جديدًا.
  /// الإطار مع غطاء الحالة: أثناء الاتصال أو عند الخطأ يظهر تفسير مفهوم
  /// فوق الإطار بدل شاشة بيضاء صامتة، ويختفي أول ما تصل المعاينة.
  Widget _buildWebPreviewWithStatus(bool dark) {
    return Stack(
      fit: StackFit.expand,
      children: [
        preview_platform.buildPreviewView(viewType: _iframeViewType),
        ValueListenableBuilder<PreviewConnection>(
          valueListenable: _connection,
          builder: (context, connection, _) {
            if (connection == PreviewConnection.connected) {
              return const SizedBox.shrink();
            }
            return _PreviewStatusOverlay(
              connection: connection,
              message: _statusMessage,
              dark: dark,
              onRetry: _retryLivePreview,
              onSwitchToNative: () {
                _watchdog?.cancel();
                setState(() => _preferNative = true);
                widget.onLocalChanged?.call(true);
              },
            );
          },
        ),
      ],
    );
  }

  void _deliverOutbound() {
    final takeMessages = widget.takePreviewMessages;
    if (takeMessages != null) {
      for (final message in takeMessages()) {
        _sendOutbound(message.messageId, message.type, message.payload);
      }
      return;
    }
    final messageId = widget.outboundMessageId;
    final type = widget.outboundMessageType;
    final payload = widget.outboundPayload;
    if (messageId == null || type == null || payload == null) return;
    if (messageId == _lastSentMessageId) return;
    _lastSentMessageId = messageId;
    _sendOutbound(messageId, type, payload);
  }

  void _sendOutbound(
    String messageId,
    VisualEditorMessageType type,
    Map<String, dynamic> payload,
  ) {
    if (!preview_platform.supportsLiveWebview ||
        _preferNative ||
        _livePreviewUnavailable) {
      return;
    }
    preview_platform.sendOutboundMessage(
      viewType: _iframeViewType,
      type: type,
      payload: payload,
      sessionId: widget.sessionId ?? '',
      messageId: messageId,
      parentOrigin: _parentOrigin,
    );
  }

  void _sendInteractiveMode() {
    _sendOutbound(
      DateTime.now().microsecondsSinceEpoch.toString(),
      VisualEditorMessageType.setInteractiveMode,
      <String, dynamic>{'enabled': widget.isInteractiveMode},
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final showNative =
        _preferNative ||
        _livePreviewUnavailable ||
        !preview_platform.supportsLiveWebview;
    return Stack(
      children: [
        Positioned.fill(
          child: _PreviewFrame(
            zoom: widget.zoom,
            device: widget.device,
            // على الويب iframe لا يستجيب للتحويل الهندسي، فالتحجيم يُطبّق
            // على عنصر الإطار نفسه عبر CSS؛ وعلى المنصات الأخرى التحويل
            // الهندسي كافٍ (WebView2 يُرسم عبر Texture).
            cssScaled: kIsWeb && !showNative,
            onScale: (scale, width, height) =>
                preview_platform.applyPreviewScale(
                  viewType: _iframeViewType,
                  scale: scale,
                  width: width,
                  height: height,
                ),
            child: widget.isDragSourceActive
                ? Container(
                    color: dark ? AppColor.darkSurface : AppColor.whiteColor,
                  )
                : showNative
                ? _buildNativePreview()
                : _buildWebPreviewWithStatus(dark),
          ),
        ),
      ],
    );
  }

  /// على غير الويب لا يوجد iframe: يرسم المحرّر مستند التصميم نفسه بمكوّنات
  /// Flutter — نفس التسلسل والخصائص وطبقة الشكل، والنقر يحدد العنصر.
  Widget _buildNativePreview() {
    return Directionality(
      textDirection: widget.previewLanguage.isArabic
          ? TextDirection.rtl
          : TextDirection.ltr,
      child: NativeDesignPreview(
        components: widget.components,
        theme: widget.theme,
        screenSize: Size(widget.device.width, widget.device.height),
        selectedComponentId: widget.selectedComponentId,
        previewLanguage: widget.previewLanguage,
        previewThemeMode: widget.previewThemeMode,
        publishedBannerImages: _publishedBannerImages,
        onElementSelected: (componentId) =>
            widget.onElementSelected({'componentId': componentId}),
      ),
    );
  }
}

/// الإطار المرئي حول المعاينة: جهاز بحواف مستديرة وظل، مثبّت في المنتصف.
///
/// القاعدتان اللتان يحكمانه:
/// - **التوسيط الدائم**: مهما تغيّر الجهاز أو التكبير يبقى الإطار في منتصف
///   مسرحه بالضبط، وما زاد عن المساحة يُقص من المنتصف لا أن يهرب لزاوية.
/// - **التحجيم الصادق**: نحسب نسبة الملاءمة من أبعاد الجهاز مقابل المساحة
///   الفعلية ثم نضربها في تكبير الموظف؛ كل جهاز يظهر بحجمه كما يراه
///   الزبون على جهاز مثله.
///
/// على الويب لا يعمل التحويل الهندسي مع عناصر iframe، فالحجم يُطبّق على
/// عنصر iframe نفسه عبر CSS ([onScale]) والفطيمة تُرسم بحجمها النهائي؛
/// وعلى المنصات الأصلية التحويل الهندسي كافٍ (WebView2 يُرسم عبر Texture).
class _PreviewFrame extends StatelessWidget {
  const _PreviewFrame({
    required this.zoom,
    required this.device,
    required this.child,
    this.cssScaled = false,
    this.onScale,
  });

  final double zoom;
  final PreviewDevice device;
  final Widget child;

  /// هل يُطبّق التحجيم على عنصر iframe نفسه عبر CSS بدل تحويل Flutter؟
  final bool cssScaled;

  /// يُبلّغ بالمقياس النهائي ليطبّقه اتصال المعاينة على عنصر iframe.
  final void Function(double scale, double width, double height)? onScale;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // المساحة المتاحة مباشرة للمحاكي دون إطار خارجي حوله.
        final available = Size(
          constraints.maxWidth.clamp(1.0, 100000.0),
          constraints.maxHeight.clamp(1.0, 100000.0),
        );
        // نسبة الملاءمة: أصغر عامل يجعل الإطار كاملًا داخل المساحة.
        final fitScale = math.min(
          available.width / device.width,
          available.height / device.height,
        );
        final scale = math.max(fitScale * zoom, 0.05);
        final frameWidth = device.width * scale;
        final frameHeight = device.height * scale;
        if (cssScaled) {
          final report = onScale;
          if (report != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              report(
                scale,
                device.width - 2 * AppSpacing.sm,
                device.height - 2 * AppSpacing.sm,
              );
            });
          }
        }
        // حجم الإطار الظاهر: كاملًا إن سع، ومقصوصًا من المنتصف إن زاد
        // عن المساحة (تكبير فوق الملاءمة) — بلا قفزات أو انحياز.
        final visibleWidth = math.min(frameWidth, available.width);
        final visibleHeight = math.min(frameHeight, available.height);
        // هيكل المحاكي يطوّق الشاشة، والخلفية المحيطة شفافة.
        final double chromeScale = cssScaled ? scale : 1;
        final chrome = Container(
          width: cssScaled ? frameWidth : device.width,
          height: cssScaled ? frameHeight : device.height,
          decoration: BoxDecoration(
            color: AppColor.deviceChrome,
            borderRadius: BorderRadius.circular(
              AppRadius.phoneBody * chromeScale,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColor.black20,
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Padding(
            padding: EdgeInsets.all(AppSpacing.sm * chromeScale),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(
                AppRadius.phoneScreen * chromeScale,
              ),
              child: child,
            ),
          ),
        );
        Widget frame = SizedBox(
          width: visibleWidth,
          height: visibleHeight,
          child: OverflowBox(
            alignment: Alignment.center,
            minWidth: 0,
            minHeight: 0,
            maxWidth: cssScaled ? double.infinity : device.width,
            maxHeight: cssScaled ? double.infinity : device.height,
            child: cssScaled
                ? chrome
                : Transform.scale(
                    scale: scale,
                    alignment: Alignment.center,
                    child: chrome,
                  ),
          ),
        );
        return Center(child: ClipRect(child: frame));
      },
    );
  }
}

/// غطاء حالة المعاينة فوق الإطار: جارٍ الاتصال/انقطاع/خطأ برسالة مفهومة
/// وزر إعادة — لا شاشة بيضاء صامتة مهما كان العطل.
class _PreviewStatusOverlay extends StatelessWidget {
  const _PreviewStatusOverlay({
    required this.connection,
    required this.message,
    required this.dark,
    required this.onRetry,
    this.onSwitchToNative,
  });

  final PreviewConnection connection;
  final String? message;
  final bool dark;
  final VoidCallback onRetry;
  final VoidCallback? onSwitchToNative;

  @override
  Widget build(BuildContext context) {
    final muted = dark ? AppColor.darkTextSecondary : AppColor.adminMuted;
    final accent = dark ? AppColor.secondaryColor : AppColor.adminAccent;
    final (icon, title) = switch (connection) {
      PreviewConnection.connecting => (
        Icons.hourglass_top,
        'جارٍ تحميل تطبيق العميل…',
      ),
      PreviewConnection.disconnected => (
        Icons.cloud_off,
        'انقطع الاتصال بالمعاينة',
      ),
      PreviewConnection.error => (
        Icons.error_outline,
        'تعذر إكمال الاتصال بالمعاينة',
      ),
      PreviewConnection.connected => (Icons.check_circle, ''),
    };
    return Container(
      color: dark
          ? AppColor.darkBackground.withAlpha(230)
          : AppColor.whiteColor.withAlpha(240),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (connection == PreviewConnection.connecting)
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            )
          else
            Icon(icon, size: 40, color: muted),
          const SizedBox(height: AppSpacing.md),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: AppFontSizes.size13,
              fontWeight: AppFontWeights.semiBold,
              color: dark ? AppColor.darkText : AppColor.adminBody,
            ),
          ),
          if (message != null && message!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: AppFontSizes.size11,
                height: AppTextHeights.line1_5,
                color: muted,
              ),
            ),
          ],
          if (connection != PreviewConnection.connecting) ...[
            const SizedBox(height: AppSpacing.lg),
            TextButton.icon(
              onPressed: onRetry,
              icon: Icon(Icons.refresh, size: 16, color: accent),
              label: Text(
                'إعادة تحميل المعاينة',
                style: TextStyle(fontSize: AppFontSizes.size12, color: accent),
              ),
            ),
          ],
          if (onSwitchToNative != null) ...[
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: onSwitchToNative,
              icon: const Icon(Icons.flash_on, size: 15),
              label: const Text('المعاينة المباشرة الفورية'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF5A6A3A),
                side: const BorderSide(color: Color(0xFF5A6A3A)),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
