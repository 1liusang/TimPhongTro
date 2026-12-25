import 'package:flutter/foundation.dart';

import '../services/auth_repository.dart';

class AuthStore extends ChangeNotifier {
  AuthStore(this.api) {
    api.onUnauthorized = () {
      error = api.unauthorizedMessage;
      api.token = null;
      user = null;
      notifyListeners();
    };
  }
  final BackendApi api;
  AuthUser? user;
  bool busy = false;
  String? error;
  String? developmentCode;
  String? challenge;
  String? _challengePurpose;
  String? _challengePhone;
  DateTime? resendAt;

  bool get signedIn => user != null;

  Future<bool> _run(Future<void> Function() action) async {
    if (busy) return false;
    busy = true;
    error = null;
    notifyListeners();
    try {
      await action();
      return true;
    } catch (e) {
      error = e is ApiException
          ? e.message
          : 'Không thực hiện được. Vui lòng thử lại.';
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<bool> login(String phone, String password) => _run(() async {
    _accept(
      await api.request('POST', '/auth/login', {
        'phone': phone,
        'password': password,
      }),
    );
  });

  Future<bool> requestCode(String phone, String purpose) => _run(() async {
    final data = await api.request('POST', '/auth/code', {
      'phone': phone,
      'purpose': purpose,
    });
    challenge = data['challenge'] as String;
    _challengePhone = phone;
    _challengePurpose = purpose;
    developmentCode = data['developmentCode'] as String?;
    resendAt = DateTime.now().add(Duration(seconds: data['retryAfter'] as int));
  });

  bool hasChallenge(String phone, String purpose) =>
      challenge != null &&
      phone == _challengePhone &&
      purpose == _challengePurpose;

  Future<bool> register(
    String name,
    String phone,
    String password,
    String code,
  ) => _run(() async {
    _accept(
      await api.request('POST', '/auth/register', {
        'name': name,
        'phone': phone,
        'password': password,
        'challenge': challenge,
        'code': code,
      }),
    );
  });

  Future<bool> resetPassword(String phone, String password, String code) =>
      _run(() async {
        await api.request('POST', '/auth/reset', {
          'phone': phone,
          'password': password,
          'challenge': challenge,
          'code': code,
        });
        challenge = null;
        developmentCode = null;
      });

  void _accept(Map<String, dynamic> data) {
    api.token = data['token'] as String;
    user = AuthUser.fromJson(data['user'] as Map<String, dynamic>);
    challenge = null;
    developmentCode = null;
  }

  Future<bool> logout() => _run(() async {
    await api.request('POST', '/auth/logout');
    api.token = null;
    user = null;
  });

  Future<bool> reloadUser() => _run(() async {
    final data = await api.request('GET', '/auth/me');
    user = AuthUser.fromJson(Map<String, dynamic>.from(data['user'] as Map));
  });

  @override
  void dispose() {
    api.onUnauthorized = null;
    super.dispose();
  }
}
