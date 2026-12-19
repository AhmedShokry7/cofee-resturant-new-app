import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import 'package:admin_app/core/locale/app_locale.dart';

class AdminPlaceSuggestion {
  const AdminPlaceSuggestion({required this.label, required this.point});

  final String label;
  final LatLng point;
}

class AdminPlaceSearchException implements Exception {
  const AdminPlaceSearchException();
}

/// User-triggered, rate-limited place search for admin map pickers.
///
/// Search is called only after an explicit submit, never on every keystroke.
class AdminPlaceSearchService {
  AdminPlaceSearchService({http.Client? client})
    : _client = client ?? http.Client();

  static final instance = AdminPlaceSearchService();

  static const _host = 'https://nominatim.openstreetmap.org';
  static const _minimumRequestGap = Duration(milliseconds: 1100);
  static const _requestTimeout = Duration(seconds: 12);
  static const _maxResults = 5;
  static const _maxCacheEntries = 64;

  final http.Client _client;
  final Map<String, List<AdminPlaceSuggestion>> _searchCache = {};
  final Map<String, String?> _reverseCache = {};
  Future<void> _requestQueue = Future<void>.value();
  DateTime _lastRequestAt = DateTime.fromMillisecondsSinceEpoch(0);

  Future<List<AdminPlaceSuggestion>> search(String query) async {
    final normalizedQuery = query.trim();
    if (normalizedQuery.isEmpty) return const [];

    final language = AppLocale.instance.language.code;
    final cacheKey = '$language:${normalizedQuery.toLowerCase()}';
    final cached = _searchCache[cacheKey];
    if (cached != null) return cached;

    final payload = await _get('/search', {
      'q': normalizedQuery,
      'format': 'jsonv2',
      'addressdetails': '1',
      'limit': '$_maxResults',
      'accept-language': language,
    });
    if (payload is! List) return const [];

    final results = <AdminPlaceSuggestion>[];
    for (final item in payload) {
      if (item is! Map<String, dynamic>) continue;
      final latitude = double.tryParse('${item['lat'] ?? ''}');
      final longitude = double.tryParse('${item['lon'] ?? ''}');
      final label = (item['display_name'] as String?)?.trim() ?? '';
      if (latitude == null ||
          longitude == null ||
          latitude < -90 ||
          latitude > 90 ||
          longitude < -180 ||
          longitude > 180 ||
          label.isEmpty) {
        continue;
      }
      results.add(
        AdminPlaceSuggestion(label: label, point: LatLng(latitude, longitude)),
      );
    }

    _remember(cacheKey, List.unmodifiable(results));
    return results;
  }

  Future<String?> reverse(LatLng point) async {
    final language = AppLocale.instance.language.code;
    final cacheKey =
        '$language:${point.latitude.toStringAsFixed(5)},${point.longitude.toStringAsFixed(5)}';
    if (_reverseCache.containsKey(cacheKey)) return _reverseCache[cacheKey];

    final payload = await _get('/reverse', {
      'lat': '${point.latitude}',
      'lon': '${point.longitude}',
      'format': 'jsonv2',
      'addressdetails': '1',
      'zoom': '18',
      'accept-language': language,
    });
    final label = payload is Map<String, dynamic> && payload['error'] == null
        ? (payload['display_name'] as String?)?.trim()
        : null;
    final result = label == null || label.isEmpty ? null : label;
    if (_reverseCache.length >= _maxCacheEntries) {
      _reverseCache.remove(_reverseCache.keys.first);
    }
    _reverseCache[cacheKey] = result;
    return result;
  }

  Future<Object?> _get(String path, Map<String, String> parameters) async {
    await _waitForRequestTurn();
    final uri = Uri.parse('$_host$path').replace(queryParameters: parameters);
    final headers = <String, String>{
      'Accept-Language': parameters['accept-language']!,
    };
    if (!kIsWeb) headers['User-Agent'] = 'NewCoffeeAdmin/1.0';

    try {
      final response = await _client
          .get(uri, headers: headers)
          .timeout(_requestTimeout);
      if (response.statusCode != 200) {
        throw const AdminPlaceSearchException();
      }
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on AdminPlaceSearchException {
      rethrow;
    } catch (_) {
      throw const AdminPlaceSearchException();
    }
  }

  Future<void> _waitForRequestTurn() {
    final previous = _requestQueue;
    final release = Completer<void>();
    _requestQueue = release.future;
    return _dispatchAfter(previous).whenComplete(release.complete);
  }

  Future<void> _dispatchAfter(Future<void> previous) async {
    await previous;
    final earliest = _lastRequestAt.add(_minimumRequestGap);
    final wait = earliest.difference(DateTime.now());
    if (wait > Duration.zero) await Future<void>.delayed(wait);
    _lastRequestAt = DateTime.now();
  }

  void _remember(String key, List<AdminPlaceSuggestion> results) {
    if (_searchCache.length >= _maxCacheEntries) {
      _searchCache.remove(_searchCache.keys.first);
    }
    _searchCache[key] = results;
  }
}
