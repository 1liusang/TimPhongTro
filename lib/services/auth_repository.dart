import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    required this.phone,
    this.role = 'user',
    this.avatar = '',
  });
  final String id, name, phone;
  final String role;
  final String avatar;
  bool get isAdmin => role == 'admin';

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
    id: json['id'] as String,
    name: json['name'] as String,
    phone: json['phone'] as String,
    role: json['role'] as String? ?? 'user',
    avatar: json['avatar'] as String? ?? '',
  );
}

class ApiException implements Exception {
  const ApiException(this.message, [this.status = 0]);
  final String message;
  final int status;
  @override
  String toString() => message;
}

/// The development server is forwarded to Android with adb reverse tcp:8765.
class BackendApi {
  BackendApi({
    http.Client? client,
    this.baseUrl = const String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'http://127.0.0.1:8765',
    ),
  }) : _client = client ?? http.Client();
  final http.Client _client;
  final String baseUrl;
  String? token;
  String? unauthorizedMessage;
  void Function()? onUnauthorized;

  Future<Map<String, dynamic>> request(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    try {
      final requestToken = token;
      final request = http.Request(method, Uri.parse('$baseUrl$path'));
      request.headers['Content-Type'] = 'application/json';
      if (requestToken != null) {
        request.headers['Authorization'] = 'Bearer $requestToken';
      }
      if (body != null) request.body = jsonEncode(body);
      final response = await http.Response.fromStream(
        await _client.send(request).timeout(const Duration(seconds: 15)),
      ).timeout(const Duration(seconds: 15));
      final data =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      if (response.statusCode >= 400) {
        if (response.statusCode == 401 &&
            requestToken != null &&
            token == requestToken) {
          unauthorizedMessage =
              data['error'] as String? ?? 'Phiên đăng nhập đã hết hạn.';
          onUnauthorized?.call();
        }
        throw ApiException(
          data['error'] as String? ?? 'Yêu cầu thất bại.',
          response.statusCode,
        );
      }
      return data;
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException('Không kết nối được máy chủ. Vui lòng thử lại.');
    }
  }

  void close() => _client.close();
}
