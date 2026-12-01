import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api.dart';

class AuthProvider extends ChangeNotifier {
  static const _storage = FlutterSecureStorage();

  Map<String, dynamic>? user;
  bool get isLoggedIn => user != null;
  String get role => user?['role'] ?? '';
  bool get isAdmin => role == 'admin';
  bool get isManager => role == 'manager';
  bool get canManage => isAdmin || isManager; // admin + gérant

  /// Au démarrage : recharge l'URL du serveur et la session sauvegardée.
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    Api.baseUrl = prefs.getString('api_url') ?? Api.baseUrl;
    Api.onUnauthorized = logout;
    final token = await _storage.read(key: 'token');
    if (token != null) {
      Api.token = token;
      try {
        user = Map<String, dynamic>.from(await Api.get('/auth/me'));
      } catch (_) {
        Api.token = null;
        await _storage.delete(key: 'token');
      }
    }
  }

  Future<void> setServerUrl(String url) async {
    var clean = url.trim();
    while (clean.endsWith('/')) {
      clean = clean.substring(0, clean.length - 1);
    }
    Api.baseUrl = clean;
    (await SharedPreferences.getInstance()).setString('api_url', clean);
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    final res = await Api.post('/auth/login', {'email': email.trim(), 'password': password});
    Api.token = res['token'];
    await _storage.write(key: 'token', value: res['token']);
    user = Map<String, dynamic>.from(res['user']);
    notifyListeners();
  }

  Future<void> logout() async {
    Api.token = null;
    user = null;
    await _storage.delete(key: 'token');
    notifyListeners();
  }
}
