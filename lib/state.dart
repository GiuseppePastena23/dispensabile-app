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
  int get pantryCount => foods.length;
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
      ]);
      diary = results[0] as Map<String, dynamic>;
      foods = results[1] as List<dynamic>;
      shopping = results[2] as Map<String, dynamic>;
      health = results[3] as Map<String, dynamic>;
      menu = results[4] as Map<String, dynamic>;
      breakfast = results[5] as Map<String, dynamic>;
      error = null;
    } on ApiException catch (exception) {
      handle(exception);
    }
    notifyListeners();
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
    health['water'] = await api.addWater(day, ml);
    notifyListeners();
  }

  Future<void> removeWater(int id) async {
    health['water'] = await api.removeWater(id);
    notifyListeners();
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

  Future<bool> addFood(Map<String, dynamic> payload) => run(() async {
        await api.addFood(payload);
      });

  Future<bool> setStock(int id, num grams) => run(() async {
        await api.updateStock(id, grams);
      });

  Future<bool> deleteFood(int id) => run(() async {
        await api.deleteFood(id);
      });

  Future<bool> addMeal({required String meal, required int foodId, required num grams}) =>
      run(() async {
        diary = await api.addDiary({
          'day': day,
          'meal': meal,
          'foodId': foodId,
          'grams': grams,
        });
      });

  Future<bool> removeMeal(int id) => run(() async {
        diary = await api.deleteDiary(id);
      });

  Future<bool> setFoodTags(int id, List<String> tags) => run(() async {
        await api.updateTags(id, tags);
      });

  Future<bool> generateMenu(String meal) => run(() async {
        menu = await api.generateMenu(day, meal);
      });

  Future<bool> applyMenu(String meal) => run(() async {
        diary = await api.applyMenu(day, meal);
      });

  Future<bool> saveMenuSettings(Map<String, dynamic> payload) => run(() async {
        await api.saveMenuSettings(payload);
        menu = await api.menu(day);
      });

  Future<bool> setBreakfastActive(bool active) => run(() async {
        breakfast = await api.setBreakfastActive(active);
      });

  Future<bool> addBreakfastItem(int foodId, num grams) => run(() async {
        breakfast = await api.addBreakfastItem(foodId, grams);
      });

  Future<bool> removeBreakfastItem(int id) => run(() async {
        breakfast = await api.removeBreakfastItem(id);
      });

  Future<bool> addShoppingItem(String name) => run(() async {
        shopping = await api.addShoppingItem(name);
      });

  Future<bool> addShoppingFood(int foodId) => run(() async {
        shopping = await api.addShoppingFood(foodId);
      });

  Future<bool> removeShoppingItem(int id) => run(() async {
        shopping = await api.removeShoppingItem(id);
      });

  Future<bool> buyShoppingItem(int id, num grams) => run(() async {
        shopping = await api.buyShoppingItem(id, grams);
      });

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
