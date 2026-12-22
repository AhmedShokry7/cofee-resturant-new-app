import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/shared/widgets/db_image_network.dart';

/// The web network picture uses a browser `<img>` element so hosts without
/// CORS headers can still render their pictures.
///
/// A single parameterized platform-view factory creates each mounted image.
/// Registering a factory per URL retained every image element and URL for the
/// whole browser session because Flutter does not expose factory removal.
///
/// صورة الشبكة على الويب تستخدم عنصر `<img>` من المتصفح لتظهر الصور حتى من
/// الاستضافات التي لا ترسل ترويسة CORS. المصنع الواحد ينشئ عنصرًا لكل صورة
/// مركّبة ويتجنب الاحتفاظ بعناصر وروابط كل الصور طوال الجلسة.
class DbNetworkImageImpl extends DbNetworkImage {
  const DbNetworkImageImpl({
    super.key,
    required super.url,
    required super.fit,
    required super.alignment,
    super.width,
    super.height,
    super.memCacheWidth,
    super.memCacheHeight,
    super.cacheKey,
    required super.iconSize,
    super.fallbackBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: ColoredBox(
        color: AppColor.surfaceColor,
        child: _RegisteredDomImage(
          url: url,
          fit: fit,
          alignment: alignment,
          fallbackBuilder: fallbackBuilder,
        ),
      ),
    );
  }
}

class _RegisteredDomImage extends StatefulWidget {
  const _RegisteredDomImage({
    required this.url,
    required this.fit,
    required this.alignment,
    required this.fallbackBuilder,
  });

  final String url;
  final BoxFit fit;
  final Alignment alignment;
  final WidgetBuilder? fallbackBuilder;

  @override
  State<_RegisteredDomImage> createState() => _RegisteredDomImageState();
}

class _RegisteredDomImageState extends State<_RegisteredDomImage> {
  static const String _viewType = 'db-network-image';
  static bool _factoryRegistered = false;
  bool _failed = false;

  @override
  void didUpdateWidget(covariant _RegisteredDomImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) _failed = false;
  }

  @override
  void initState() {
    super.initState();
    _registerFactory();
  }

  static void _registerFactory() {
    if (_factoryRegistered) return;
    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      _createImageElement,
    );
    _factoryRegistered = true;
  }

  static web.Element _createImageElement(int viewId, {Object? params}) {
    final configuration = params! as Map<Object?, Object?>;
    final image = web.HTMLImageElement()
      ..id = 'db-network-image-$viewId'
      ..src = configuration['url']! as String
      ..loading = 'eager'
      ..decoding = 'async';
    final style = image.style
      ..width = '100%'
      ..height = '100%'
      ..objectFit = configuration['objectFit']! as String
      ..objectPosition = configuration['objectPosition']! as String
      ..display = 'block';
    image.onerror = ((JSObject? _) {
      style.display = 'none';
      image.setAttribute('data-load-failed', 'true');
    }).toJS;
    return image;
  }

  void _onPlatformViewCreated(int viewId) {
    final image = web.document.getElementById('db-network-image-$viewId');
    if (image == null) return;
    if (image.getAttribute('data-load-failed') == 'true') {
      if (mounted && widget.fallbackBuilder != null) {
        setState(() => _failed = true);
      }
      return;
    }
    image.addEventListener(
      'error',
      ((web.Event _) {
        if (mounted && widget.fallbackBuilder != null) {
          setState(() => _failed = true);
        }
      }).toJS,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return widget.fallbackBuilder!(context);
    return HtmlElementView(
      viewType: _viewType,
      onPlatformViewCreated: _onPlatformViewCreated,
      creationParams: <String, Object?>{
        'url': widget.url,
        'objectFit': _cssObjectFit(widget.fit),
        'objectPosition': _cssObjectPosition(widget.alignment),
      },
    );
  }
}

String _cssObjectFit(BoxFit fit) => switch (fit) {
  BoxFit.contain => 'contain',
  BoxFit.fill => 'fill',
  BoxFit.none => 'none',
  BoxFit.scaleDown => 'scale-down',
  // Cover and crop variants share the same CSS value.
  _ => 'cover',
};

String _cssObjectPosition(Alignment alignment) {
  final left = ((alignment.x + 1) / 2 * 100).clamp(0.0, 100.0);
  final top = ((alignment.y + 1) / 2 * 100).clamp(0.0, 100.0);
  return '${left.toStringAsFixed(1)}% ${top.toStringAsFixed(1)}%';
}
