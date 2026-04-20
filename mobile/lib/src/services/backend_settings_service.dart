import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BackendSettingsService {
  static const String _overrideUrlKey = 'backend_url_override';

  String? _overrideUrl;
  late final String _defaultUrl;

  String get defaultUrl => _defaultUrl;
  String get currentUrl => _overrideUrl ?? _defaultUrl;

  Future<void> init() async {
    _defaultUrl = _inferDefaultBackendUrl();
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_overrideUrlKey);
    if (stored != null && stored.trim().isNotEmpty) {
      _overrideUrl = normalizeUrl(stored);
    }
  }

  Future<void> setOverrideUrl(String value) async {
    final normalized = normalizeUrl(value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_overrideUrlKey, normalized);
    _overrideUrl = normalized;
  }

  Future<void> resetToDefault() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_overrideUrlKey);
    _overrideUrl = null;
  }

  Future<bool> testBackendUrl(String value) async {
    final normalized = normalizeUrl(value);
    final dio = Dio(
      BaseOptions(
        baseUrl: normalized,
        connectTimeout: const Duration(seconds: 5),
        receiveTimeout: const Duration(seconds: 5),
      ),
    );

    try {
      final response = await dio.get('/api/ping');
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  String normalizeUrl(String value) {
    var input = value.trim();
    if (input.isEmpty) {
      throw const FormatException('Backend URL is required');
    }

    if (!input.contains('://')) {
      input = 'http://$input';
    }

    final uri = Uri.tryParse(input);
    if (uri == null || uri.host.isEmpty) {
      throw const FormatException('Invalid backend URL');
    }
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      throw const FormatException('Only http and https URLs are supported');
    }

    final asString = uri.toString();
    return asString.endsWith('/')
        ? asString.substring(0, asString.length - 1)
        : asString;
  }

  String _inferDefaultBackendUrl() {
    const envUrl = String.fromEnvironment('EXPO_PUBLIC_BACKEND_URL');
    if (envUrl.isNotEmpty) {
      return normalizeUrl(envUrl);
    }

    if (kIsWeb) {
      final host = Uri.base.host.isEmpty ? '127.0.0.1' : Uri.base.host;
      return 'http://$host:8000';
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'http://10.0.2.2:8000';
      default:
        return 'http://127.0.0.1:8000';
    }
  }
}
