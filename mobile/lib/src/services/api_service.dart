import 'package:dio/dio.dart';

import '../models/alert_history_item.dart';
import '../models/auth_user.dart';
import '../models/contact.dart';
import '../models/guardian.dart';
import '../models/journey.dart';
import 'backend_settings_service.dart';

class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AuthSession {
  const AuthSession({required this.authToken, required this.user});

  final String authToken;
  final AuthUser user;
}

class ApiService {
  ApiService({required this.backendSettings, required this.tokenProvider}) {
    _dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 12),
        receiveTimeout: const Duration(seconds: 12),
      ),
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          options.baseUrl = backendSettings.currentUrl;
          final token = tokenProvider();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
      ),
    );
  }

  final BackendSettingsService backendSettings;
  final String? Function() tokenProvider;
  late final Dio _dio;

  Future<AuthSession> signup({
    required String name,
    required String email,
    String? phone,
    required String password,
  }) async {
    return _wrap(() async {
      final response = await _dio.post(
        '/api/auth/signup',
        data: {
          'name': name,
          'email': email,
          'phone': phone,
          'password': password,
        },
      );

      return _parseAuth(response.data as Map<String, dynamic>);
    });
  }

  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    return _wrap(() async {
      final response = await _dio.post(
        '/api/auth/login',
        data: {'email': email, 'password': password},
      );

      return _parseAuth(response.data as Map<String, dynamic>);
    });
  }

  Future<AuthUser> me() async {
    return _wrap(() async {
      final response = await _dio.get('/api/auth/me');
      return AuthUser.fromJson(response.data as Map<String, dynamic>);
    });
  }

  Future<List<Contact>> fetchContacts() async {
    return _wrap(() async {
      final response = await _dio.get('/api/contacts');
      final list = response.data as List<dynamic>;
      return list
          .map((item) => Contact.fromJson(item as Map<String, dynamic>))
          .toList();
    });
  }

  Future<Contact> createContact({
    required String name,
    required String email,
    String? phone,
    bool isPrimary = false,
  }) async {
    return _wrap(() async {
      final response = await _dio.post(
        '/api/contacts',
        data: {
          'name': name,
          'email': email,
          'phone': phone,
          'is_primary': isPrimary,
        },
      );
      return Contact.fromJson(response.data as Map<String, dynamic>);
    });
  }

  Future<Contact> updateContact({
    required int contactId,
    String? name,
    String? email,
    String? phone,
    bool? isPrimary,
  }) async {
    return _wrap(() async {
      final data = <String, dynamic>{};
      if (name != null) data['name'] = name;
      if (email != null) data['email'] = email;
      if (phone != null) data['phone'] = phone;
      if (isPrimary != null) data['is_primary'] = isPrimary;

      final response = await _dio.put('/api/contacts/$contactId', data: data);
      return Contact.fromJson(response.data as Map<String, dynamic>);
    });
  }

  Future<void> deleteContact(int contactId) async {
    return _wrap(() async {
      await _dio.delete('/api/contacts/$contactId');
    });
  }

  Future<List<Guardian>> fetchGuardians() async {
    return _wrap(() async {
      final response = await _dio.get('/api/guardians');
      final list = response.data as List<dynamic>;
      return list
          .map((item) => Guardian.fromJson(item as Map<String, dynamic>))
          .toList();
    });
  }

  Future<Guardian> addGuardian(String email) async {
    return _wrap(() async {
      final response = await _dio.post(
        '/api/guardians',
        data: {'email': email},
      );
      return Guardian.fromJson(response.data as Map<String, dynamic>);
    });
  }

  Future<void> removeGuardian(int guardianId) async {
    return _wrap(() async {
      await _dio.delete('/api/guardians/$guardianId');
    });
  }

  Future<Journey> startJourney({
    required double startLat,
    required double startLng,
    required double destinationLat,
    required double destinationLng,
    required int durationMinutes,
  }) async {
    return _wrap(() async {
      final response = await _dio.post(
        '/api/journeys/start',
        data: {
          'start_lat': startLat,
          'start_lng': startLng,
          'destination_lat': destinationLat,
          'destination_lng': destinationLng,
          'duration_minutes': durationMinutes,
        },
      );
      return Journey.fromJson(response.data as Map<String, dynamic>);
    });
  }

  Future<Journey?> fetchActiveJourney() async {
    return _wrap(() async {
      final response = await _dio.get('/api/journeys/active');
      final payload = response.data as Map<String, dynamic>;
      final dynamic journeyJson = payload['journey'];
      if (journeyJson == null) {
        return null;
      }
      return Journey.fromJson(journeyJson as Map<String, dynamic>);
    });
  }

  Future<Journey> endJourney() async {
    return _wrap(() async {
      final response = await _dio.post('/api/journeys/end');
      return Journey.fromJson(response.data as Map<String, dynamic>);
    });
  }

  Future<Journey> extendJourney(int extensionMinutes) async {
    return _wrap(() async {
      final response = await _dio.post(
        '/api/journeys/extend',
        data: {'extension_minutes': extensionMinutes},
      );
      return Journey.fromJson(response.data as Map<String, dynamic>);
    });
  }

  Future<(Journey, AlertHistoryItem?)> safetyCheckJourney({
    required bool isSafe,
    String? message,
    double? latitude,
    double? longitude,
  }) async {
    return _wrap(() async {
      final response = await _dio.post(
        '/api/journeys/safety-check',
        data: {
          'is_safe': isSafe,
          'message': message,
          'latitude': latitude,
          'longitude': longitude,
        },
      );

      final payload = response.data as Map<String, dynamic>;
      final journey = Journey.fromJson(
        payload['journey'] as Map<String, dynamic>,
      );
      final dynamic alertJson = payload['alert'];
      final alert = alertJson == null
          ? null
          : AlertHistoryItem.fromJson(alertJson as Map<String, dynamic>);
      return (journey, alert);
    });
  }

  Future<List<Journey>> fetchJourneyHistory() async {
    return _wrap(() async {
      final response = await _dio.get('/api/journeys/history');
      final list = response.data as List<dynamic>;
      return list
          .map((item) => Journey.fromJson(item as Map<String, dynamic>))
          .toList();
    });
  }

  Future<AlertHistoryItem> sendSosAlert({
    required String message,
    required double latitude,
    required double longitude,
    String source = 'manual',
  }) async {
    return _wrap(() async {
      final response = await _dio.post(
        '/api/sos/alert',
        data: {
          'message': message,
          'latitude': latitude,
          'longitude': longitude,
          'source': source,
        },
      );
      return AlertHistoryItem.fromJson(response.data as Map<String, dynamic>);
    });
  }

  Future<List<AlertHistoryItem>> fetchAlertHistory() async {
    return _wrap(() async {
      final response = await _dio.get('/api/alerts/history');
      final list = response.data as List<dynamic>;
      return list
          .map(
            (item) => AlertHistoryItem.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    });
  }

  AuthSession _parseAuth(Map<String, dynamic> payload) {
    return AuthSession(
      authToken: payload['auth_token'] as String,
      user: AuthUser.fromJson(payload['user'] as Map<String, dynamic>),
    );
  }

  Future<T> _wrap<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DioException catch (error) {
      throw ApiException(_friendlyError(error));
    }
  }

  String _friendlyError(DioException error) {
    final data = error.response?.data;
    if (data is Map<String, dynamic>) {
      final detail = data['detail'];
      if (detail is String && detail.trim().isNotEmpty) {
        return detail.trim();
      }
      final message = data['message'];
      if (message is String && message.trim().isNotEmpty) {
        return message.trim();
      }
    }

    switch (error.type) {
      case DioExceptionType.connectionError:
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return 'Cannot connect to backend. Check server URL and network.';
      default:
        return error.message ?? 'Request failed';
    }
  }
}
