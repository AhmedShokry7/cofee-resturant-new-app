import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/config/app_config.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/shared/widgets/db_image_network.dart';
import 'package:new_coffee/shared/widgets/db_image_network_cached_impl.dart';

/// Single renderer for every image that comes from the database.
///
/// - `http(s)` URL  -> [CachedNetworkImage] (cached, with loader + fallback).
/// - bundled asset  -> [Image.asset] (offline catalogue rows use these).
/// - null / empty  -> neutral unavailable placeholder, never a crash.
///
/// All DB-backed pictures in the app must go through this widget so caching
/// and failure behaviour stay identical on every screen.
class DbImage extends StatelessWidget {
  const DbImage({
    super.key,
    required this.image,
    BoxFit fit = BoxFit.fill,
    this.alignment = Alignment.center,
    this.width,
    this.height,
    this.memCacheWidth,
    this.memCacheHeight,
    this.cacheKey,
    this.borderRadius,
    this.iconSize = 24,
    this.respectFit = true,
    this.fallbackBuilder,
  }) : fit = respectFit ? fit : BoxFit.fill;

  /// Honors the caller's [fit]. Set to false only for legacy callers that
  /// intentionally require the app-wide fill behavior.
  final bool respectFit;

  /// Raw value from the database column. May be a URL, an asset path, or
  /// null/empty when the row carries no picture.
  final String? image;
  final BoxFit fit;

  /// Where the picture sits in its space, as the dashboard set it.
  final Alignment alignment;
  final double? width;
  final double? height;

  /// Decode dimensions for native/network image caches. These are kept
  /// separate from layout dimensions so callers can size the bitmap without
  /// changing the widget's constraints. Web's HTML image path ignores them.
  final int? memCacheWidth;
  final int? memCacheHeight;

  /// Optional stable identity when the transport URL changes, such as a
  /// signed URL for an immutable private Storage object. The cached network
  /// implementation uses it; direct browser `<img>` rendering ignores it.
  final String? cacheKey;
  final BorderRadiusGeometry? borderRadius;
  final double iconSize;
  final WidgetBuilder? fallbackBuilder;

  /// Resolves persisted image presentation names and falls back safely.
  static BoxFit fitFromName(String? name) => switch (name?.trim()) {
    'fill' => BoxFit.fill,
    'contain' => BoxFit.contain,
    'cover' => BoxFit.cover,
    'fitWidth' => BoxFit.fitWidth,
    'fitHeight' => BoxFit.fitHeight,
    'none' => BoxFit.none,
    'scaleDown' => BoxFit.scaleDown,
    _ => BoxFit.fill,
  };

  /// The places a picture can sit in its space, with the names the database
  /// uses.
  static Alignment alignmentFromName(String? name) {
    const places = <String, Alignment>{
      'center': Alignment.center,
      'topCenter': Alignment.topCenter,
      'topLeft': Alignment.topLeft,
      'topRight': Alignment.topRight,
      'centerLeft': Alignment.centerLeft,
      'centerRight': Alignment.centerRight,
      'bottomLeft': Alignment.bottomLeft,
      'bottomCenter': Alignment.bottomCenter,
      'bottomRight': Alignment.bottomRight,
    };
    return places[name] ?? Alignment.center;
  }

  bool get _isNetwork {
    final url = image?.trim() ?? '';
    return url.startsWith('http://') || url.startsWith('https://');
  }

  /// Whether the picture's host sends the CORS header the web renderer
  /// needs. Our own storage does (`Access-Control-Allow-Origin: *`), so its
  /// pictures keep the cached, shimmered path on the web; every other host
  /// goes through the picture element instead.
  bool _isCorsFriendly(String url) =>
      hasSameHttpOrigin(url, AppConfig.supabaseUrl) ||
      (AppConfig.supabaseReadUrl.isNotEmpty &&
          hasSameHttpOrigin(url, AppConfig.supabaseReadUrl));

  /// Checks the browser security origin rather than a textual URL prefix.
  /// A hostname suffix such as `project.supabase.co.attacker.example` must not
  /// be treated as the configured Supabase image host.
  @visibleForTesting
  static bool hasSameHttpOrigin(String candidateUrl, String configuredUrl) {
    final candidate = Uri.tryParse(candidateUrl.trim());
    final configured = Uri.tryParse(configuredUrl.trim());
    if (candidate == null || configured == null) return false;

    bool isHttpOrigin(Uri uri) =>
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.hasAuthority &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty;

    if (!isHttpOrigin(candidate) || !isHttpOrigin(configured)) return false;
    return candidate.origin.toLowerCase() == configured.origin.toLowerCase();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final ratio = MediaQuery.devicePixelRatioOf(context);
      int? decodePixels(double logicalPixels) {
        if (!logicalPixels.isFinite || logicalPixels <= 0) return null;
        // Cap unusual desktop/window constraints so one oversized widget
        // cannot create a huge decoded bitmap or cache entry.
        return (logicalPixels * ratio).ceil().clamp(1, 4096).toInt();
      }

      final targetWidth = width != null && width!.isFinite
          ? width!
          : constraints.maxWidth;
      final targetHeight = height != null && height!.isFinite
          ? height!
          : constraints.maxHeight;
      final decodeWidth = memCacheWidth ?? decodePixels(targetWidth);
      final decodeHeight = memCacheHeight ?? decodePixels(targetHeight);
      final url = image?.trim() ?? '';
      final displayFit = fit;
      Widget content;
      if (url.isEmpty) {
        content =
            fallbackBuilder?.call(context) ??
            _UnavailableDbImage(iconSize: iconSize);
      } else if (_isNetwork) {
        // The platform decides how the bytes are fetched: the device caches
        // them on disk; the web build composites an `<img>` element for hosts
        // that send no CORS headers (the browser renderer refuses their bytes
        // otherwise). Our own storage sends `*`, so it keeps the richer cached
        // path - which also survives masks and continuous scrollers like the
        // home marquee, where platform views on the web cannot be trusted.
        content = _isCorsFriendly(url)
            ? DbCachedNetworkImage(
                url: url,
                fit: displayFit,
                alignment: alignment,
                width: width,
                height: height,
                memCacheWidth: decodeWidth,
                memCacheHeight: decodeHeight,
                cacheKey: cacheKey,
                iconSize: iconSize,
                fallbackBuilder: fallbackBuilder,
              )
            : DbNetworkImageImpl(
                url: url,
                fit: displayFit,
                alignment: alignment,
                width: width,
                height: height,
                memCacheWidth: decodeWidth,
                memCacheHeight: decodeHeight,
                cacheKey: cacheKey,
                iconSize: iconSize,
                fallbackBuilder: fallbackBuilder,
              );
      } else {
        content = Image.asset(
          url,
          fit: displayFit,
          width: width,
          height: height,
          cacheWidth: decodeWidth,
          cacheHeight: decodeHeight,
          errorBuilder: (context, error, stackTrace) =>
              fallbackBuilder?.call(context) ??
              _UnavailableDbImage(iconSize: iconSize),
        );
      }
      final radius = borderRadius;
      if (radius == null) return content;
      return ClipRRect(borderRadius: radius, child: content);
    },
  );
}

class _UnavailableDbImage extends StatelessWidget {
  const _UnavailableDbImage({required this.iconSize});

  final double iconSize;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColor.surfaceColor,
    child: Center(
      child: Icon(
        AppIcons.imageMissing,
        color: AppColor.greyColor,
        size: iconSize,
      ),
    ),
  );
}
