import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:footwear/config/constants/app_constants.dart';
import 'auth_service.dart';

/// All calls to the backend go through here so the admin login token is
/// always attached. If the backend says the login is no longer valid (401),
/// the app returns to the login screen.
abstract class ApiClient {
  static final Dio _dio = Dio();

  static Map<String, dynamic> _headers([Map<String, dynamic>? extra]) {
    final headers = <String, dynamic>{...Constants.basicHeaders, ...?extra};
    if (AuthService.isLoggedIn) {
      headers['Authorization'] = 'Bearer ${AuthService.token}';
    }
    return headers;
  }

  static void _checkAuth(Response response) {
    if (response.statusCode == 401) {
      AuthService.logout(reason: 'Your login has expired. Please log in again.');
    }
  }

  static get(
    String url, {
    ResponseType responseType = ResponseType.json,
  }) async {
    try {
      Response response = await _dio.get(url,
          options: Options(
              headers: _headers(),
              validateStatus: (status) {
                return true;
              },
              responseType: responseType));
      _checkAuth(response);
      return response.data;
    } catch (err) {}
  }

  static post(String url, dynamic data,
      {ResponseType responseType = ResponseType.json,
      Map<String, dynamic>? headers}) async {
    try {
      Response response = await _dio.post(url,
          data: json.encode(data),
          options: Options(
              headers: _headers(headers),
              contentType: Headers.jsonContentType,
              responseType: responseType,
              validateStatus: (status) {
                return true;
              }));
      _checkAuth(response);
      return response.data;
    } on DioError catch (err) {
      err;
    }
  }
}
