import 'dart:convert';

import 'package:http/http.dart' as http;

import 'http_client_stub.dart'
    if (dart.library.html) 'http_client_web.dart'
    if (dart.library.io) 'http_client_io.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.status});
  final String message;
  final int? status;

  @override
  String toString() => message;
}

const cookieName = 'spesa-blocco';

class Api {
  Api(this.baseUrl);

  String baseUrl;
  String? token;
  final http.Client _client = makeClient();

  Uri _uri(String path, {Map<String, String>? query}) {
    final base = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.parse('$base$path');
    return query == null ? uri : uri.replace(queryParameters: {...uri.queryParameters, ...query});
  }

  Future<dynamic> _request(String method, String path, {Object? body, Map<String, String>? query}) async {
    final request = http.Request(method, _uri(path, query: query));
    if (token != null) request.headers['Cookie'] = '$cookieName=$token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    http.Response response;
    try {
      response = await http.Response.fromStream(
        await _client.send(request).timeout(const Duration(seconds: 25)),
      );
    } catch (error) {
      throw ApiException('Server non raggiungibile. Controlla l\'indirizzo nelle impostazioni.');
    }

    final setCookie = response.headers['set-cookie'];
    if (setCookie != null) {
      for (final part in setCookie.split(',')) {
        final first = part.split(';').first.trim();
        final eq = first.indexOf('=');
        if (eq > 0 && first.substring(0, eq) == cookieName) {
          token = first.substring(eq + 1);
        }
      }
    }

    final text = response.body;
    dynamic data;
    try {
      data = text.isEmpty ? null : jsonDecode(text);
    } catch (_) {
      data = null;
    }

    if (response.statusCode == 401) {
      throw ApiException('App bloccata: inserisci il PIN', status: 401);
    }
    if (response.statusCode >= 400) {
      final message = data is Map && data['error'] != null
          ? data['error'].toString()
          : 'Errore ${response.statusCode}';
      throw ApiException(message, status: response.statusCode);
    }
    return data;
  }

  Future<Map<String, dynamic>> getMap(String path, {Map<String, String>? query}) async {
    final data = await _request('GET', path, query: query);
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }

  Future<List<dynamic>> getList(String path) async {
    final data = await _request('GET', path);
    return data is List ? data : <dynamic>[];
  }

  Future<Map<String, dynamic>> postMap(String path, Object? body) async {
    final data = await _request('POST', path, body: body ?? <String, dynamic>{});
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> patchMap(String path, Object? body) async {
    final data = await _request('PATCH', path, body: body ?? <String, dynamic>{});
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }

  Future<void> delete(String path) async {
    await _request('DELETE', path);
  }

  // Blocco e sessione.
  Future<Map<String, dynamic>> lockState() => getMap('/api/lock');
  Future<Map<String, dynamic>> login(String pin) => postMap('/api/lock/login', {'pin': pin});
  Future<Map<String, dynamic>> setupPin(String pin) => postMap('/api/lock/setup', {'pin': pin});
  Future<Map<String, dynamic>> logout() => postMap('/api/lock/logout', null);

  // Dispensa.
  Future<List<dynamic>> foods() => getList('/api/foods');
  Future<Map<String, dynamic>> addFood(Map<String, dynamic> payload) => postMap('/api/foods', payload);
  Future<Map<String, dynamic>> updateStock(int id, num grams) =>
      patchMap('/api/foods/$id/stock', {'grams': grams});
  Future<Map<String, dynamic>> barcode(String code) => getMap('/api/barcode/$code');
  Future<Map<String, dynamic>> deleteFood(int id) async {
    await delete('/api/foods/$id');
    return <String, dynamic>{};
  }

  Future<Map<String, dynamic>> updateTags(int id, List<String> tags) =>
      patchMap('/api/foods/$id', {'tags': tags});

  // Menu del giorno e colazione automatica.
  Future<Map<String, dynamic>> menu(String day) => getMap('/api/menu/$day');
  Future<Map<String, dynamic>> generateMenu(String day, String meal) =>
      postMap('/api/menu/$day/generate', {'meal': meal});
  Future<Map<String, dynamic>> applyMenu(String day, String meal) =>
      postMap('/api/menu/$day/apply', {'meal': meal});

  Future<Map<String, dynamic>> breakfast() => getMap('/api/breakfast');
  Future<Map<String, dynamic>> setBreakfastActive(bool active) =>
      patchMap('/api/breakfast', {'active': active});
  Future<Map<String, dynamic>> addBreakfastItem(int foodId, num grams) =>
      postMap('/api/breakfast/items', {'foodId': foodId, 'grams': grams});
  Future<Map<String, dynamic>> removeBreakfastItem(int id) async {
    await delete('/api/breakfast/items/$id');
    return breakfast();
  }

  Future<Map<String, dynamic>> applyBreakfast(String day) =>
      postMap('/api/breakfast/apply', {'day': day});

  // Diario.
  Future<Map<String, dynamic>> diary(String day) => getMap('/api/diary/$day');
  Future<Map<String, dynamic>> addDiary(Map<String, dynamic> payload) => postMap('/api/diary', payload);
  Future<Map<String, dynamic>> deleteDiary(int id) async {
    final data = await _request('DELETE', '/api/diary/$id');
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }

  // Acqua e obiettivi.
  Future<Map<String, dynamic>> health(String day) => getMap('/api/health/day/$day');
  Future<Map<String, dynamic>> addWater(String day, num ml) => postMap('/api/water', {'day': day, 'ml': ml});
  Future<Map<String, dynamic>> removeWater(int id) async {
    final data = await _request('DELETE', '/api/water/$id');
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> saveWaterSettings(Map<String, dynamic> payload) =>
      patchMap('/api/water/settings', payload);

  Future<Map<String, dynamic>> saveTarget(Map<String, dynamic> payload) =>
      patchMap('/api/target', payload);

  // Spesa.
  Future<Map<String, dynamic>> shopping() => getMap('/api/shopping');
  Future<Map<String, dynamic>> addShoppingItem(String name) => postMap('/api/shopping', {'name': name});
  Future<Map<String, dynamic>> removeShoppingItem(int id) async {
    final data = await _request('DELETE', '/api/shopping/$id');
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> buyShoppingItem(int id, num grams) =>
      postMap('/api/shopping/$id/buy', {'grams': grams});
}
