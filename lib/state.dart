import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'theme.dart';

String twoDigits(int value) => value.toString().padLeft(2, '0');
String dayKey(DateTime date) => '${date.year}-${twoDigits(date.month)}-${twoDigits(date.day)}';

class AppState extends ChangeNotifier {
  late SharedPreferences prefs;
  late Api api;

  bool ready = false;
  bool busy = false;
  bool locked = true;
  bool setupDone = false;
  String? username;
  String? role;
  String? error;

  String day = dayKey(DateTime.now());
  Map<String, dynamic> diary = <String, dynamic>{};
  Map<String, dynamic> shopping = <String, dynamic>{};
  Map<String, dynamic> health = <String, dynamic>{};
  Map<String, dynamic> menu = <String, dynamic>{};
  Map<String, dynamic> breakfast = <String, dynamic>{};
  List<dynamic> foods = <dynamic>[];
  List<dynamic> recipes = <dynamic>[];
  bool offline = false;
  final List<Map<String, dynamic>> _pendingActions = <Map<String, dynamic>>[];

  int accentIndex = 0;
  int secondaryIndex = 0;
  bool autoSecondary = true;
  ThemeMode mode = ThemeMode.system;
  String baseUrl = '';

  Palette get palette => palettes[accentIndex];
  Palette get secondaryPalette => palettes[secondaryIndex];

  Map<String, dynamic> get water =>
      (health['water'] as Map<String, dynamic>?) ?? <String, dynamic>{};

  Map<String, dynamic> get target {
    final targetState = health['target'] as Map<String, dynamic>?;
    return (targetState?['active'] as Map<String, dynamic>?) ?? <String, dynamic>{};
  }

  Map<String, dynamic> get totals =>
      (diary['totals'] as Map<String, dynamic>?) ?? <String, dynamic>{};

  List<dynamic> get entries => (diary['entries'] as List<dynamic>?) ?? <dynamic>[];
  List<dynamic> get menuMeals => (menu['meals'] as List<dynamic>?) ?? <dynamic>[];
  List<dynamic> get breakfastItems => (breakfast['items'] as List<dynamic>?) ?? <dynamic>[];
  bool get breakfastActive => breakfast['active'] == true;
  List<dynamic> get shoppingItems => (shopping['items'] as List<dynamic>?) ?? <dynamic>[];
  Map<String, dynamic> get menuSettings =>
      (menu['settings'] as Map<String, dynamic>?) ?? <String, dynamic>{};

  int get lowCount => (shopping['counts']?['low'] as num?)?.toInt() ?? 0;
  int get pantryCount => foods.whereType<Map<String, dynamic>>().where((food) => (food['stock_g'] as num? ?? 0) > 0).length;
  bool get isToday => day == dayKey(DateTime.now());

  String get defaultBase => kIsWeb ? '' : 'http://192.168.1.108:3000';

  Future<void> boot() async {
    prefs = await SharedPreferences.getInstance();
    baseUrl = prefs.getString('baseUrl') ?? defaultBase;
    accentIndex = prefs.getInt('accent') ?? 0;
    secondaryIndex = prefs.getInt('secondary') ?? 0;
    autoSecondary = prefs.getBool('autoSecondary') ?? true;
    final savedMode = prefs.getInt('mode');
    mode = savedMode == null || savedMode < 0 || savedMode > 2
        ? ThemeMode.system
        : ThemeMode.values[savedMode];
    api = Api(baseUrl);
    api.access = prefs.getString('access');
    api.refresh = prefs.getString('refresh');
    api.onTokens = _saveTokens;
    await checkAuth();
  }

  Future<void> _saveTokens() async {
    await prefs.setString('access', api.access ?? '');
    await prefs.setString('refresh', api.refresh ?? '');
  }

  void handle(ApiException exception) {
    if (exception.status == 401) locked = true;
    error = exception.message;
  }

  Future<void> checkAuth() async {
    ready = false;
    error = null;
    notifyListeners();
    try {
      final state = await api.authState();
      setupDone = state['setup'] == true;
      locked = true;
      if (api.access != null) {
        try {
          final me = await api.me();
          final user = me['user'] as Map<String, dynamic>?;
          username = user?['username']?.toString();
          role = user?['role']?.toString();
          locked = false;
        } on ApiException {
          locked = true;
        }
      }
      ready = true;
      notifyListeners();
      if (!locked) await refresh();
    } on ApiException catch (exception) {
      ready = true;
      locked = true;
      handle(exception);
      notifyListeners();
    }
  }

  Future<void> refresh() async {
    try {
      final results = await Future.wait([
        api.diary(day),
        api.foods(),
        api.shopping(),
        api.health(day),
        api.menu(day),
        api.breakfast(),
        api.recipes(),
      ]);
      diary = results[0] as Map<String, dynamic>;
      foods = results[1] as List<dynamic>;
      shopping = results[2] as Map<String, dynamic>;
      health = results[3] as Map<String, dynamic>;
      menu = results[4] as Map<String, dynamic>;
      breakfast = results[5] as Map<String, dynamic>;
      recipes = results[6] as List<dynamic>;
      error = null;
      offline = false;
      // Cache data for offline use.
      await _cacheData();
      // Replay pending actions.
      await _syncPending();
    } on ApiException catch (exception) {
      offline = true;
      handle(exception);
      await _loadCache();
    }
    notifyListeners();
  }

  Future<void> _cacheData() async {
    try {
      await prefs.setString('cache_diary', jsonEncode(diary));
      await prefs.setString('cache_foods', jsonEncode(foods));
      await prefs.setString('cache_shopping', jsonEncode(shopping));
      await prefs.setString('cache_health', jsonEncode(health));
      await prefs.setString('cache_menu', jsonEncode(menu));
      await prefs.setString('cache_breakfast', jsonEncode(breakfast));
      await prefs.setString('cache_recipes', jsonEncode(recipes));
      await prefs.setString('cache_day', day);
    } catch (_) {}
  }

  Future<void> _loadCache() async {
    try {
      final cachedDay = prefs.getString('cache_day');
      if (cachedDay != null) day = cachedDay;
      final d = prefs.getString('cache_diary');
      if (d != null) diary = jsonDecode(d) as Map<String, dynamic>;
      final f = prefs.getString('cache_foods');
      if (f != null) foods = jsonDecode(f) as List<dynamic>;
      final s = prefs.getString('cache_shopping');
      if (s != null) shopping = jsonDecode(s) as Map<String, dynamic>;
      final h = prefs.getString('cache_health');
      if (h != null) health = jsonDecode(h) as Map<String, dynamic>;
      final m = prefs.getString('cache_menu');
      if (m != null) menu = jsonDecode(m) as Map<String, dynamic>;
      final b = prefs.getString('cache_breakfast');
      if (b != null) breakfast = jsonDecode(b) as Map<String, dynamic>;
      final r = prefs.getString('cache_recipes');
      if (r != null) recipes = jsonDecode(r) as List<dynamic>;
    } catch (_) {}
  }

  Future<void> _syncPending() async {
    if (_pendingActions.isEmpty) return;
    final toSync = List<Map<String, dynamic>>.from(_pendingActions);
    _pendingActions.clear();
    for (final action in toSync) {
      try {
        // Replay is best-effort; ignore failures.
        await _replayAction(action);
      } catch (_) {
        _pendingActions.add(action);
      }
    }
  }

  Future<void> _replayAction(Map<String, dynamic> action) async {
    final run = action['run'];
    if (run is Future<void> Function()) {
      await run();
      return;
    }
    final type = action['type'] as String?;
    switch (type) {
      case 'addWater':
        await api.addWater(action['day'] as String, action['ml'] as num);
        break;
      case 'addShoppingItem':
        await api.addShoppingItem(action['name'] as String);
        break;
      default:
        break;
    }
  }

  Future<bool> run(Future<void> Function() action) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      await action();
      await refresh();
      busy = false;
      notifyListeners();
      return true;
    } on ApiException catch (exception) {
      busy = false;
      handle(exception);
      notifyListeners();
      return false;
    }
  }

  Future<bool> renewSession() async {
    try {
      final ok = await api.renew();
      if (!ok) return false;
      final me = await api.me();
      final user = me['user'] as Map<String, dynamic>?;
      username = user?['username']?.toString();
      role = user?['role']?.toString();
      locked = false;
      error = null;
      notifyListeners();
      await refresh();
      return true;
    } on ApiException {
      return false;
    }
  }

  Future<void> login(String name, String password) async {
    final data = await api.login(name, password);
    final user = data['user'] as Map<String, dynamic>?;
    username = user?['username']?.toString();
    role = user?['role']?.toString();
    locked = false;
    error = null;
    notifyListeners();
    await refresh();
  }

  Future<void> setupAdmin(String name, String password) async {
    final data = await api.setupAdmin(name, password);
    final user = data['user'] as Map<String, dynamic>?;
    username = user?['username']?.toString();
    role = user?['role']?.toString();
    setupDone = true;
    locked = false;
    error = null;
    notifyListeners();
    await refresh();
  }

  Future<void> lockNow() async {
    await api.logout();
    locked = true;
    notifyListeners();
  }

  Future<void> setDay(String value) async {
    day = value;
    notifyListeners();
    await refresh();
  }

  void clearError() {
    error = null;
    notifyListeners();
  }

  Future<void> addWater(num ml) async {
    Future<void> action() async {
      health['water'] = await api.addWater(day, ml);
    }
    if (offline) {
      _pendingActions.add(<String, dynamic>{'type': 'addWater', 'run': action});
      return;
    }
    try {
      await action();
      notifyListeners();
    } on ApiException {
      offline = true;
      _pendingActions.add(<String, dynamic>{'type': 'addWater', 'run': action});
      notifyListeners();
    }
  }

  Future<void> removeWater(int id) async {
    Future<void> action() async {
      health['water'] = await api.removeWater(id);
    }
    if (offline) {
      _pendingActions.add(<String, dynamic>{'type': 'removeWater', 'run': action});
      return;
    }
    try {
      await action();
      notifyListeners();
    } on ApiException {
      offline = true;
      _pendingActions.add(<String, dynamic>{'type': 'removeWater', 'run': action});
      notifyListeners();
    }
  }

  Future<void> saveWaterSettings(num goal, num glass, num bottle, [List<num> custom = const []]) async {
    health['water'] = await api.saveWaterSettings({
      'goalMl': goal,
      'glassMl': glass,
      'bottleMl': bottle,
      'customMl': custom,
    });
    notifyListeners();
  }

  Future<bool> setTarget(num kcal, num protein, num carbs, num fat) => run(() async {
        await api.saveTarget({
          'mode': 'manual',
          'manual': {'kcal': kcal, 'protein': protein, 'carbs': carbs, 'fat': fat},
        });
        health = await api.health(day);
      });

  Future<bool> addFood(Map<String, dynamic> payload) async {
    Future<void> action() async {
      await api.addFood(payload);
    }
    if (offline) {
      _pendingActions.add(<String, dynamic>{'type': 'addFood', 'run': action});
      return true;
    }
    final ok = await run(action);
    if (!ok && offline) {
      _pendingActions.add(<String, dynamic>{'type': 'addFood', 'run': action});
      return true;
    }
    return ok;
  }

  Future<bool> setStock(int id, num grams) async {
    Future<void> action() async {
      await api.updateStock(id, grams);
    }
    if (offline) {
      _pendingActions.add(<String, dynamic>{'type': 'setStock', 'run': action});
      return true;
    }
    final ok = await run(action);
    if (!ok && offline) {
      _pendingActions.add(<String, dynamic>{'type': 'setStock', 'run': action});
      return true;
    }
    return ok;
  }

  Future<bool> addStock(int foodId, Map<String, dynamic> payload) async {
    Future<void> action() async {
      await api.addStock(foodId, payload);
    }
    if (offline) {
      _pendingActions.add(<String, dynamic>{'type': 'addStock', 'run': action});
      return true;
    }
    final ok = await run(action);
    if (!ok && offline) {
      _pendingActions.add(<String, dynamic>{'type': 'addStock', 'run': action});
      return true;
    }
    return ok;
  }

  Future<bool> deleteFood(int id) async {
    Future<void> action() async {
      await api.deleteFood(id);
    }
    if (offline) {
      _pendingActions.add(<String, dynamic>{'type': 'deleteFood', 'run': action});
      return true;
    }
    final ok = await run(action);
    if (!ok && offline) {
      _pendingActions.add(<String, dynamic>{'type': 'deleteFood', 'run': action});
      return true;
    }
    return ok;
  }

  Future<bool> addMeal({required String meal, int? foodId, int? recipeId, required num grams}) async {
    Future<void> action() async {
      diary = await api.addDiary({
        'day': day,
        'meal': meal,
        'foodId': ?foodId,
        'recipeId': ?recipeId,
        'grams': grams,
      });
    }
    if (offline) {
      _pendingActions.add(<String, dynamic>{'type': 'addMeal', 'run': action});
      return true;
    }
    final ok = await run(action);
    if (!ok && offline) {
      _pendingActions.add(<String, dynamic>{'type': 'addMeal', 'run': action});
      return true;
    }
    return ok;
  }

  Future<bool> removeMeal(int id) async {
    Future<void> action() async {
      diary = await api.deleteDiary(id);
    }
    if (offline) {
      _pendingActions.add(<String, dynamic>{'type': 'removeMeal', 'run': action});
      return true;
    }
    final ok = await run(action);
    if (!ok && offline) {
      _pendingActions.add(<String, dynamic>{'type': 'removeMeal', 'run': action});
      return true;
    }
    return ok;
  }

  Future<bool> setFoodTags(int id, List<String> tags) => run(() async {
        await api.updateTags(id, tags);
      });

  Future<bool> generateMenu(String meal) => run(() async {
        menu = await api.generateMenu(day, meal);
      });

  Future<bool> applyMenu(String meal) async {
    Future<void> action() async {
      diary = await api.applyMenu(day, meal);
    }
    if (offline) {
      _pendingActions.add(<String, dynamic>{'type': 'applyMenu', 'run': action});
      return true;
    }
    final ok = await run(action);
    if (!ok && offline) {
      _pendingActions.add(<String, dynamic>{'type': 'applyMenu', 'run': action});
      return true;
    }
    return ok;
  }

  Future<bool> saveMenuSettings(Map<String, dynamic> payload) => run(() async {
        await api.saveMenuSettings(payload);
        menu = await api.menu(day);
      });

  Future<bool> setBreakfastActive(bool active) async {
    Future<void> action() async {
      breakfast = await api.setBreakfastActive(active);
    }
    if (offline) {
      _pendingActions.add(<String, dynamic>{'type': 'setBreakfastActive', 'run': action});
      return true;
    }
    final ok = await run(action);
    if (!ok && offline) {
      _pendingActions.add(<String, dynamic>{'type': 'setBreakfastActive', 'run': action});
      return true;
    }
    return ok;
  }

  Future<bool> addBreakfastItem({int? foodId, int? recipeId, required num grams}) async {
    Future<void> action() async {
      breakfast = await api.addBreakfastItem(foodId: foodId, recipeId: recipeId, grams: grams);
    }
    if (offline) {
      _pendingActions.add(<String, dynamic>{'type': 'addBreakfastItem', 'run': action});
      return true;
    }
    final ok = await run(action);
    if (!ok && offline) {
      _pendingActions.add(<String, dynamic>{'type': 'addBreakfastItem', 'run': action});
      return true;
    }
    return ok;
  }

  Future<bool> removeBreakfastItem(int id) async {
    Future<void> action() async {
      breakfast = await api.removeBreakfastItem(id);
    }
    if (offline) {
      _pendingActions.add(<String, dynamic>{'type': 'removeBreakfastItem', 'run': action});
      return true;
    }
    final ok = await run(action);
    if (!ok && offline) {
      _pendingActions.add(<String, dynamic>{'type': 'removeBreakfastItem', 'run': action});
      return true;
    }
    return ok;
  }

  Future<bool> addShoppingItem(String name) async {
    Future<void> action() async {
      shopping = await api.addShoppingItem(name);
    }
    if (offline) {
      _pendingActions.add(<String, dynamic>{'type': 'addShoppingItem', 'run': action});
      return true;
    }
    final ok = await run(action);
    if (!ok && offline) {
      _pendingActions.add(<String, dynamic>{'type': 'addShoppingItem', 'run': action});
      return true;
    }
    return ok;
  }

  Future<bool> addShoppingFood(int foodId) async {
    Future<void> action() async {
      shopping = await api.addShoppingFood(foodId);
    }
    if (offline) {
      _pendingActions.add(<String, dynamic>{'type': 'addShoppingFood', 'run': action});
      return true;
    }
    final ok = await run(action);
    if (!ok && offline) {
      _pendingActions.add(<String, dynamic>{'type': 'addShoppingFood', 'run': action});
      return true;
    }
    return ok;
  }

  Future<bool> removeShoppingItem(int id) async {
    Future<void> action() async {
      shopping = await api.removeShoppingItem(id);
    }
    if (offline) {
      _pendingActions.add(<String, dynamic>{'type': 'removeShoppingItem', 'run': action});
      return true;
    }
    final ok = await run(action);
    if (!ok && offline) {
      _pendingActions.add(<String, dynamic>{'type': 'removeShoppingItem', 'run': action});
      return true;
    }
    return ok;
  }

  Future<bool> buyShoppingItem(int id, num grams) async {
    Future<void> action() async {
      shopping = await api.buyShoppingItem(id, grams);
    }
    if (offline) {
      _pendingActions.add(<String, dynamic>{'type': 'buyShoppingItem', 'run': action});
      return true;
    }
    final ok = await run(action);
    if (!ok && offline) {
      _pendingActions.add(<String, dynamic>{'type': 'buyShoppingItem', 'run': action});
      return true;
    }
    return ok;
  }

  Future<void> saveBaseUrl(String value) async {
    baseUrl = value.trim();
    await prefs.setString('baseUrl', baseUrl);
    api = Api(baseUrl);
    api.access = prefs.getString('access');
    api.refresh = prefs.getString('refresh');
    api.onTokens = _saveTokens;
    notifyListeners();
    await checkAuth();
  }

  Future<void> setAccent(int index) async {
    accentIndex = index;
    await prefs.setInt('accent', index);
    notifyListeners();
  }

  Future<void> setSecondary(int index) async {
    secondaryIndex = index;
    await prefs.setInt('secondary', index);
    notifyListeners();
  }

  Future<void> setAutoSecondary(bool value) async {
    autoSecondary = value;
    await prefs.setBool('autoSecondary', value);
    notifyListeners();
  }

  Future<void> setMode(ThemeMode value) async {
    mode = value;
    await prefs.setInt('mode', value.index);
    notifyListeners();
  }
}
