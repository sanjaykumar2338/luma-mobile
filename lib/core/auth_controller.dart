import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'api_client.dart';
import 'models.dart';

class AuthController extends ChangeNotifier {
  AuthController(
      {ApiClient? api, FlutterSecureStorage? storage, this.beforeSignOut})
      : _storage = storage ??
            const FlutterSecureStorage(
                aOptions: AndroidOptions(resetOnError: true)),
        _api = api ?? ApiClient(storage: storage);
  final ApiClient _api;
  final FlutterSecureStorage _storage;
  final Future<void> Function()? beforeSignOut;
  User? user;
  bool loading = true;
  ApiException? error;

  bool get isAuthenticated => user != null;

  Future<void> restore() async {
    try {
      if (await _storage.read(key: 'luma_access_token') != null) {
        final response = await _api.request('/user', auth: true);
        user = User.fromJson(response['data'] as Map<String, dynamic>);
      }
    } on ApiException catch (exception) {
      error = exception;
      if (exception.statusCode == 401 || exception.statusCode == 403) {
        await _storage.delete(key: 'luma_access_token');
      }
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> signIn(String email, String password) => _authenticate(
      '/mobile/auth/login', {'email': email, 'password': password});

  Future<void> register(
          String name, String email, String password, String confirmation) =>
      _authenticate('/mobile/auth/register', {
        'name': name,
        'email': email,
        'password': password,
        'password_confirmation': confirmation,
      });

  Future<void> _authenticate(String path, Map<String, dynamic> body) async {
    error = null;
    final response = await _api
        .request(path,
            method: 'POST', body: {...body, 'device_name': 'luma-flutter'})
        .timeout(const Duration(seconds: 20), onTimeout: () {
      throw const ApiException(
          'The server could not be reached. Check your connection and try again.');
    });
    final token = response['token'];
    final data = response['data'];
    if (token is! String || token.isEmpty || data is! Map) {
      throw const ApiException(
          'The server returned an invalid sign-in response. Please try again.');
    }
    try {
      await _storage
          .write(key: 'luma_access_token', value: token)
          .timeout(const Duration(seconds: 10));
    } on TimeoutException {
      throw const ApiException(
          'Your sign-in could not be saved securely. Please try again.');
    }
    user = User.fromJson(data.cast<String, dynamic>());
    notifyListeners();
  }

  Future<void> forgotPassword(String email) async {
    await _api.request('/auth/forgot-password',
        method: 'POST', body: {'email': email});
  }

  Future<void> signOut() async {
    try {
      try {
        await beforeSignOut?.call();
      } catch (_) {
        // Token removal must not prevent the user from signing out locally.
      }
      await _api.request('/mobile/auth/logout', method: 'POST', auth: true);
    } finally {
      await _storage.delete(key: 'luma_access_token');
      user = null;
      notifyListeners();
    }
  }

  Future<void> updateProfile(String name, String email) async {
    final response = await _api.request('/user/profile',
        method: 'PATCH', auth: true, body: {'name': name, 'email': email});
    user = User.fromJson((response['data'] as Map).cast<String, dynamic>());
    notifyListeners();
  }

  Future<void> changePassword(
          String current, String next, String confirmation) =>
      _api.request('/user/password', method: 'PUT', auth: true, body: {
        'current_password': current,
        'password': next,
        'password_confirmation': confirmation
      });

  Future<void> deleteAccount() async {
    await _api.request('/user',
        method: 'DELETE', auth: true, body: const {'confirmation': 'DELETE'});
    await _storage.delete(key: 'luma_access_token');
    user = null;
    notifyListeners();
  }
}
