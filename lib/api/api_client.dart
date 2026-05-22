import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../config.dart';

class Api {
  static const _storage = FlutterSecureStorage();
  static String get baseUrl => AppConfig.apiBaseUrl;

  static Future<void> saveToken(String token) async {
    await _storage.write(key: 'auth_token', value: token);
  }

  static Future<String?> getToken() async {
    return _storage.read(key: 'auth_token');
  }

  static Future<Map<String, dynamic>> _decodeJson(http.Response res) async {
    if (res.body.isEmpty) return <String, dynamic>{};
    final decoded = jsonDecode(res.body);
    if (decoded is Map<String, dynamic>) return decoded;
    return <String, dynamic>{'data': decoded};
  }

  static Future<Map<String, String>> _headers({required bool auth}) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
    };

    if (!auth) return headers;

    final token = await getToken();
    if (token == null || token.isEmpty) {
      throw Exception('Token is missing. Please login again.');
    }

    headers['Authorization'] = 'Bearer $token';
    return headers;
  }

  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/auth/login'),
      headers: await _headers(auth: false),
      body: jsonEncode({'email': email, 'password': password}),
    );

    final data = await _decodeJson(res);

    if (res.statusCode != 200) {
      throw Exception(data['message'] ?? 'Login failed');
    }

    final token = data['token'] as String?;
    if (token == null || token.isEmpty) {
      throw Exception('No token returned');
    }

    await saveToken(token);
    return data;
  }

  static Future<Map<String, dynamic>> createAppointment({
    required DateTime dateTime,
    required String psychologistId,
    required String format,
    List<String> issues = const [],
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/appointment'),
      headers: await _headers(auth: true),
      body: jsonEncode({
        'date_time': dateTime.toUtc().toIso8601String(),
        'psychologist_id': psychologistId,
        'format': format,
        'issues': issues,
      }),
    );

    final data = await _decodeJson(res);

    if (res.statusCode == 401) {
      final msg = data['message'] ?? 'Unauthorized';
      throw Exception('401 Unauthorized: $msg');
    }

    if (res.statusCode != 201 && res.statusCode != 200) {
      throw Exception(data['message'] ?? 'Create appointment failed');
    }

    return data;
  }
}
