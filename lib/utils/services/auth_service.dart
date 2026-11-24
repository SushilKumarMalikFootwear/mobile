import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../config/constants/app_constants.dart';

/// Result of a login attempt.
class AuthResult {
  final bool loggedIn;
  final bool codeSent; // a 6-digit code was emailed and must be entered next
  final String? message; // error or info for the user
  AuthResult({this.loggedIn = false, this.codeSent = false, this.message});
}

/// Admin login. The token is kept in the phone's secure storage and sent with
/// every request by ApiClient. Only emails listed in the backend's
/// ADMIN_EMAILS setting can log in here.
abstract class AuthService {
  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'admin_token';
  static const _emailKey = 'admin_email';

  static String? token;
  static String? email;

  /// Used to send the user back to the login screen from anywhere.
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  static final Dio _dio = Dio(BaseOptions(
    headers: {'Accept': 'application/json'},
    validateStatus: (_) => true,
  ));

  static Future<void> load() async {
    token = await _storage.read(key: _tokenKey);
    email = await _storage.read(key: _emailKey);
  }

  static bool get isLoggedIn => token != null && token!.isNotEmpty;

  static Future<void> _save(Map data) async {
    final user = data['user'] as Map? ?? {};
    if (user['is_admin'] != true) {
      throw Exception('This account is not an admin account.');
    }
    token = data['token'] as String;
    email = user['email'] as String?;
    await _storage.write(key: _tokenKey, value: token);
    await _storage.write(key: _emailKey, value: email);
  }

  static Future<void> logout({String? reason}) async {
    token = null;
    await _storage.delete(key: _tokenKey);
    final nav = navigatorKey.currentState;
    if (nav != null) {
      nav.pushNamedAndRemoveUntil(RouteConstants.login, (_) => false, arguments: reason);
    }
  }

  static Future<Map> _post(String path, Map body) async {
    try {
      final res = await _dio.post('${ApiUrls.baseUrl}$path', data: body);
      final data = res.data is Map ? res.data as Map : {};
      return {...data, '_status': res.statusCode};
    } on DioError {
      return {'_status': 0, 'message': "Can't reach the server. Check your internet."};
    }
  }

  static String _msg(Map data) => (data['message'] ?? 'Something went wrong. Try again.').toString();

  /// Step 1: email + password. Admins always get a code by email next.
  static Future<AuthResult> login(String email, String password) async {
    final data = await _post('/auth/login', {'email': email, 'password': password});
    final status = data['_status'];
    if (status == 200 && data['otp_required'] == true) {
      return AuthResult(codeSent: true, message: _msg(data));
    }
    if (status == 200 && data['token'] != null) {
      // A customer account (not in ADMIN_EMAILS) gets a token without a code.
      return AuthResult(message: 'This account is not an admin account.');
    }
    if (status == 403 && data['needs_verification'] == true) {
      return AuthResult(codeSent: true, message: 'Verify your email first. We sent you a code.');
    }
    return AuthResult(message: _msg(data));
  }

  /// Step 2 after login: the code from the email.
  static Future<AuthResult> verifyLoginCode(String email, String code, {bool firstTime = false}) async {
    final path = firstTime ? '/auth/verify-email' : '/auth/admin/verify-login';
    final data = await _post(path, {'email': email, 'code': code});
    if (data['_status'] == 200 && data['token'] != null) {
      try {
        await _save(data);
        return AuthResult(loggedIn: true);
      } catch (e) {
        return AuthResult(message: e.toString().replaceFirst('Exception: ', ''));
      }
    }
    return AuthResult(message: _msg(data));
  }

  /// First-time setup: create the admin account (email must be in ADMIN_EMAILS).
  static Future<AuthResult> signup(String email, String password) async {
    final data = await _post('/auth/signup', {'email': email, 'password': password});
    if (data['_status'] == 201) return AuthResult(codeSent: true, message: _msg(data));
    return AuthResult(message: _msg(data));
  }

  static Future<AuthResult> resendCode(String email, String purpose) async {
    final data = await _post('/auth/resend-otp', {'email': email, 'purpose': purpose});
    return AuthResult(message: _msg(data));
  }

  static Future<AuthResult> forgotPassword(String email) async {
    final data = await _post('/auth/forgot-password', {'email': email});
    return AuthResult(codeSent: data['_status'] == 200, message: _msg(data));
  }

  static Future<AuthResult> resetPassword(String email, String code, String password) async {
    final data = await _post('/auth/reset-password', {'email': email, 'code': code, 'password': password});
    return AuthResult(loggedIn: false, codeSent: false, message: _msg(data));
  }
}
