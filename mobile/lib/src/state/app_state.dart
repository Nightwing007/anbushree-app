import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/alert_history_item.dart';
import '../models/auth_user.dart';
import '../services/api_service.dart';
import '../services/backend_settings_service.dart';
import '../services/location_service.dart';

class AppState extends ChangeNotifier {
  AppState()
    : backendSettings = BackendSettingsService(),
      _locationService = LocationService();

  static const String _authTokenKey = 'auth_token';
  static const String _userKey = 'auth_user';

  final BackendSettingsService backendSettings;
  final LocationService _locationService;

  late final ApiService api = ApiService(
    backendSettings: backendSettings,
    tokenProvider: () => _authToken,
  );

  bool _isInitializing = true;
  String? _authToken;
  AuthUser? _user;
  Position? _latestPosition;

  bool get isInitializing => _isInitializing;
  bool get isAuthenticated => _authToken != null && _user != null;
  String? get authToken => _authToken;
  AuthUser? get user => _user;
  Position? get latestPosition => _latestPosition;

  Future<void> initialize() async {
    await backendSettings.init();
    await _restoreSession();
    _isInitializing = false;
    notifyListeners();
  }

  Future<void> signup({
    required String name,
    required String email,
    String? phone,
    required String password,
  }) async {
    final session = await api.signup(
      name: name,
      email: email,
      phone: phone,
      password: password,
    );
    _authToken = session.authToken;
    _user = session.user;
    await _persistSession();
    notifyListeners();
  }

  Future<void> login({required String email, required String password}) async {
    final session = await api.login(email: email, password: password);
    _authToken = session.authToken;
    _user = session.user;
    await _persistSession();
    notifyListeners();
  }

  Future<void> logout() async {
    _authToken = null;
    _user = null;

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_authTokenKey);
    await prefs.remove(_userKey);
    notifyListeners();
  }

  Future<bool> testBackendUrl(String url) async {
    return backendSettings.testBackendUrl(url);
  }

  Future<void> saveBackendUrl(String url) async {
    await backendSettings.setOverrideUrl(url);
    notifyListeners();
  }

  Future<void> resetBackendUrl() async {
    await backendSettings.resetToDefault();
    notifyListeners();
  }

  Future<AlertHistoryItem> sendSosFromCurrentLocation({
    required String message,
    String source = 'manual',
  }) async {
    if (!isAuthenticated) {
      throw const ApiException('Login required before sending SOS');
    }

    final allowed = await _locationService.ensurePermissionAndService();
    if (!allowed) {
      throw const ApiException(
        'Location permission and services are required before sending SOS',
      );
    }

    final position = await _locationService.getCurrentOrLastKnownPosition();
    if (position == null) {
      throw const ApiException('Unable to read current location');
    }

    _latestPosition = position;
    return api.sendSosAlert(
      message: message,
      latitude: position.latitude,
      longitude: position.longitude,
      source: source,
    );
  }

  Future<bool> ensureLocationReady() =>
      _locationService.ensurePermissionAndService();

  Stream<Position> watchPosition() => _locationService.watchPosition();

  Future<Position?> getCurrentOrLastKnownPosition() {
    return _locationService.getCurrentOrLastKnownPosition();
  }

  void setLatestPosition(Position value) {
    _latestPosition = value;
    notifyListeners();
  }

  Future<void> _restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_authTokenKey);
    final userRaw = prefs.getString(_userKey);

    if (token == null || token.isEmpty || userRaw == null || userRaw.isEmpty) {
      return;
    }

    try {
      final userJson = jsonDecode(userRaw) as Map<String, dynamic>;
      _authToken = token;
      _user = AuthUser.fromJson(userJson);

      final freshUser = await api.me();
      _user = freshUser;
      await _persistSession();
    } catch (_) {
      _authToken = null;
      _user = null;
      await prefs.remove(_authTokenKey);
      await prefs.remove(_userKey);
    }
  }

  Future<void> _persistSession() async {
    final token = _authToken;
    final user = _user;
    if (token == null || user == null) {
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_authTokenKey, token);
    await prefs.setString(_userKey, jsonEncode(user.toJson()));
  }
}
