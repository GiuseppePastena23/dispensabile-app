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

class Api {
  Api(this.baseUrl);

  String baseUrl;

  // Accesso breve (15 minuti) e refresh lungo (30 giorni).
  String? access;
  String? refresh;
  void Function()? onTokens;

  final http.Client _client = makeClient();
  bool _renewing = false;

  Uri _uri(String path, {Map<String, String>? query}) {
    final base = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.parse('$base$path');
    return query == null ? uri : uri.replace(queryParameters: {...uri.queryParameters, ...query});
  }

  Future<dynamic> _request(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
    bool retry = true,
  }) async {
    final request = http.Request(method, _uri(path, query: query));
    if (access != null) request.headers['Authorization'] = 'Bearer $access';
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

    final text = response.body;
    dynamic data;
    try {
      data = text.isEmpty ? null : jsonDecode(text);
    } catch (_) {
      data = null;
    }

    if (response.statusCode == 401) {
      // L'access token dura 15 minuti: provo a rinnovarlo e ripeto la richiesta.
      if (retry && refresh != null && !path.startsWith('/api/auth/')) {
        if (await renew()) return _request(method, path, body: body, query: query, retry: false);
      }
      // Su login e setup la 401 è la password sbagliata, non la sessione scaduta.
      final messaggio = data is Map && data['error'] != null
          ? data['error'].toString()
          : 'Accesso scaduto: entra di nuovo';
      throw ApiException(messaggio, status: 401);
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

  // Accesso: utente, password e gettoni.
  void _saveTokens(dynamic data) {
    if (data is Map) {
      access = data['access']?.toString();
      refresh = data['refresh']?.toString();
      onTokens?.call();
    }
  }

  Future<Map<String, dynamic>> authState() => getMap('/api/auth/state');

  Future<Map<String, dynamic>> login(String username, String password) async {
    final data = await postMap('/api/auth/login', {'username': username, 'password': password});
    _saveTokens(data);
    return data;
  }

  Future<Map<String, dynamic>> setupAdmin(String username, String password) async {
    final data = await postMap('/api/auth/setup', {'username': username, 'password': password});
    _saveTokens(data);
    return data;
  }

  Future<bool> renew() async {
    if (_renewing || refresh == null) return false;
    _renewing = true;
    try {
      final data = await _request('POST', '/api/auth/refresh', body: {'refresh': refresh}, retry: false);
      _saveTokens(data);
      return true;
    } on ApiException {
      return false;
    } finally {
      _renewing = false;
    }
  }

  Future<Map<String, dynamic>> me() => getMap('/api/auth/me');

  Future<void> logout() async {
    try {
      await postMap('/api/auth/logout', {'refresh': refresh});
    } on ApiException {
      // Anche se il server non risponde, l'app si chiude.
    }
    access = null;
    refresh = null;
    onTokens?.call();
  }

  // Amministrazione: utenti e sessioni. Solo dal sito in casa.
  Future<List<dynamic>> adminUsers() async {
    final data = await getMap('/api/admin/users');
    return (data['users'] as List<dynamic>?) ?? <dynamic>[];
  }

  Future<Map<String, dynamic>> createUser(String username, String password) =>
      postMap('/api/admin/users', {'username': username, 'password': password});

  Future<List<dynamic>> updateUser(int id, Map<String, dynamic> payload) async {
    final data = await patchMap('/api/admin/users/$id', payload);
    return (data['users'] as List<dynamic>?) ?? <dynamic>[];
  }

  Future<void> deleteUser(int id) => delete('/api/admin/users/$id');

  Future<List<dynamic>> adminSessions() async {
    final data = await getMap('/api/admin/sessions');
    return (data['sessions'] as List<dynamic>?) ?? <dynamic>[];
  }

  Future<void> revokeSession(String token) => delete('/api/admin/sessions/$token');

  // Dispensa.
  Future<List<dynamic>> foods() => getList('/api/foods');

  // Backup: scarica il database.
  Future<List<int>> backup() async {
    final request = http.Request('GET', _uri('/api/backup'));
    if (access != null) request.headers['Authorization'] = 'Bearer $access';
    final response = await http.Response.fromStream(
      await _client.send(request).timeout(const Duration(seconds: 60)),
    );
    if (response.statusCode >= 400) throw ApiException('Errore ${response.statusCode}');
    return response.bodyBytes;
  }

  // Ricette.
  Future<List<dynamic>> recipes() => getList('/api/recipes');
  Future<Map<String, dynamic>> recipe(int id) => getMap('/api/recipes/$id');
  Future<Map<String, dynamic>> createRecipe(Map<String, dynamic> payload) => postMap('/api/recipes', payload);
  Future<Map<String, dynamic>> updateRecipe(int id, Map<String, dynamic> payload) => patchMap('/api/recipes/$id', payload);
  Future<void> deleteRecipe(int id) => delete('/api/recipes/$id');
  Future<Map<String, dynamic>> cookRecipe(int id, {num? grams}) => postMap('/api/recipes/$id/cook', grams == null ? null : {'grams': grams});

  // Statistiche settimanali.
  Future<Map<String, dynamic>> weekStats(String? to) => getMap('/api/stats/week', query: to == null ? null : {'to': to});
  Future<Map<String, dynamic>> saveWeight(num kg) => postMap('/api/weight', {'kg': kg});
  Future<Map<String, dynamic>> addFood(Map<String, dynamic> payload) => postMap('/api/foods', payload);
  Future<Map<String, dynamic>> updateStock(int id, num grams) =>
      patchMap('/api/foods/$id/stock', {'grams': grams});

  Future<Map<String, dynamic>> addStock(int foodId, Map<String, dynamic> payload) =>
      postMap('/api/stock', {'foodId': foodId, ...payload});
  Future<Map<String, dynamic>> barcode(String code) => getMap('/api/barcode/$code');
  Future<Map<String, dynamic>> offSearch(String query) => getMap('/api/off/search', query: {'q': query});
  Future<Map<String, dynamic>> deleteFood(int id) async {
    await delete('/api/foods/$id');
    return <String, dynamic>{};
  }

  Future<Map<String, dynamic>> updateTags(int id, List<String> tags) =>
      patchMap('/api/foods/$id', {'tags': tags});

  Future<Map<String, dynamic>> updateFood(int id, Map<String, dynamic> payload) =>
      patchMap('/api/foods/$id', payload);

  // Menu del giorno e colazione automatica.
  Future<Map<String, dynamic>> menu(String day) => getMap('/api/menu/$day');
  Future<Map<String, dynamic>> generateMenu(String day, String meal) =>
      postMap('/api/menu/$day/generate', {'meal': meal});
  Future<Map<String, dynamic>> applyMenu(String day, String meal) =>
      postMap('/api/menu/$day/apply', {'meal': meal});
  Future<Map<String, dynamic>> saveMenuSettings(Map<String, dynamic> payload) =>
      patchMap('/api/menu-settings', payload);

  Future<Map<String, dynamic>> breakfast() => getMap('/api/breakfast');
  Future<Map<String, dynamic>> setBreakfastActive(bool active) =>
      patchMap('/api/breakfast', {'active': active});
  Future<Map<String, dynamic>> addBreakfastItem({int? foodId, int? recipeId, required num grams}) =>
      postMap('/api/breakfast/items', {'foodId': ?foodId, 'recipeId': ?recipeId, 'grams': grams});
  Future<Map<String, dynamic>> removeBreakfastItem(int id) async {
    await delete('/api/breakfast/items/$id');
    return breakfast();
  }

  Future<Map<String, dynamic>> applyBreakfast(String day) =>
      postMap('/api/breakfast/apply', {'day': day});

  Future<List<dynamic>> templates() => getList('/api/templates');
  Future<Map<String, dynamic>> template(String meal) => getMap('/api/templates/$meal');
  Future<Map<String, dynamic>> setTemplateActive(String meal, bool active) =>
      patchMap('/api/templates/$meal', {'active': active});
  Future<Map<String, dynamic>> addTemplateItem(String meal, {int? foodId, int? recipeId, required num grams}) =>
      postMap('/api/templates/$meal/items', {'foodId': ?foodId, 'recipeId': ?recipeId, 'grams': grams});
  Future<void> removeTemplateItem(int id) async {
    await delete('/api/templates/items/$id');
  }
  Future<Map<String, dynamic>> applyTemplates() => postMap('/api/templates/apply', {});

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
  Future<Map<String, dynamic>> addShoppingFood(int foodId) =>
      postMap('/api/shopping/food', {'foodId': foodId});
  Future<Map<String, dynamic>> removeShoppingItem(int id) async {
    final data = await _request('DELETE', '/api/shopping/$id');
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> buyShoppingItem(int id, num grams) =>
      postMap('/api/shopping/$id/buy', {'grams': grams});

  // Budget della spesa.
  Future<Map<String, dynamic>> budgetMonth(String month) => getMap('/api/budget/$month');
  Future<Map<String, dynamic>> saveBudget(String month, Map<String, dynamic> payload) =>
      patchMap('/api/budget/$month', payload);
  Future<Map<String, dynamic>> addExpense(Map<String, dynamic> payload) => postMap('/api/expenses', payload);
  Future<Map<String, dynamic>> updateExpense(int id, Map<String, dynamic> payload) =>
      patchMap('/api/expenses/$id', payload);
  Future<void> deleteExpense(int id) => delete('/api/expenses/$id');

  /// Giorno in cui riparte il budget (1–28).
  Future<Map<String, dynamic>> saveBudgetSettings(int startDay) =>
      patchMap('/api/budget-settings', {'startDay': startDay});

  /// Categoria stimata dal server: la mostro nel form del nuovo prodotto,
  /// così vedi subito se è giusta.
  Future<String?> guessCategory(String name, {num? kcal, num? protein, num? carbs, num? fat}) async {
    final data = await getMap('/api/category/guess', query: {
      'name': name,
      if (kcal != null) 'kcal': '$kcal',
      if (protein != null) 'protein': '$protein',
      if (carbs != null) 'carbs': '$carbs',
      if (fat != null) 'fat': '$fat',
    });
    final key = data['category'];
    return key is String ? key : null;
  }

  /// Nomi già visti negli scontrini vecchi.
  Future<List<dynamic>> knownStores() async {
    final data = await _request('GET', '/api/stores');
    return data is List ? data : <dynamic>[];
  }

  Future<List<dynamic>> knownProducts() async {
    final data = await _request('GET', '/api/products');
    return data is List ? data : <dynamic>[];
  }
}
