import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}

/// Client HTTP unique pour toute l'application (gère URL, token JWT et erreurs).
class Api {
  static String baseUrl = 'http://10.0.2.2:3000/api'; // 10.0.2.2 = PC hôte depuis l'émulateur Android
  static String? token;
  static void Function()? onUnauthorized;

  static Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  static Uri _uri(String path, [Map<String, dynamic>? query]) {
    final params = <String, String>{};
    query?.forEach((k, v) {
      if (v != null && v.toString().isNotEmpty) params[k] = v.toString();
    });
    return Uri.parse('$baseUrl$path').replace(queryParameters: params.isEmpty ? null : params);
  }

  static Future<http.Response> _send(Future<http.Response> Function() request) async {
    try {
      return await request().timeout(const Duration(seconds: 15));
    } catch (_) {
      throw ApiException('Impossible de joindre le serveur. Vérifiez l\'adresse et votre connexion.');
    }
  }

  static http.Response _check(http.Response r) {
    if (r.statusCode == 401 && token != null) onUnauthorized?.call();
    if (r.statusCode >= 200 && r.statusCode < 300) return r;
    var message = 'Erreur ${r.statusCode}';
    try {
      final body = jsonDecode(utf8.decode(r.bodyBytes));
      if (body is Map && body['error'] != null) message = body['error'].toString();
    } catch (_) {}
    throw ApiException(message);
  }

  static dynamic _decode(http.Response r) =>
      r.body.isEmpty ? null : jsonDecode(utf8.decode(r.bodyBytes));

  static Future<dynamic> get(String path, {Map<String, dynamic>? query}) async =>
      _decode(_check(await _send(() => http.get(_uri(path, query), headers: _headers))));

  static Future<dynamic> post(String path, Map<String, dynamic> body) async =>
      _decode(_check(await _send(() => http.post(_uri(path), headers: _headers, body: jsonEncode(body)))));

  static Future<dynamic> put(String path, Map<String, dynamic> body) async =>
      _decode(_check(await _send(() => http.put(_uri(path), headers: _headers, body: jsonEncode(body)))));

  static Future<void> delete(String path) async {
    _check(await _send(() => http.delete(_uri(path), headers: _headers)));
  }

  /// Télécharge un fichier (PDF) avec authentification.
  static Future<Uint8List> getBytes(String path, {Map<String, dynamic>? query}) async =>
      _check(await _send(() => http.get(_uri(path, query), headers: _headers))).bodyBytes;
}
