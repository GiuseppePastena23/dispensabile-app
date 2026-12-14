import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'theme.dart';

String twoDigits(int value) => value.toString().padLeft(2, '0');
String dayKey(DateTime date) => '${date.year}-${twoDigits(date.month)}-${twoDigits(date.day)}';

class AppState extends ChangeNotifier {
  late SharedPreferences prefs;
  final _secure = const FlutterSecureStorage();
  late Api api;

  /// Sblocco rapido all'apertura: impronta, volto o PIN del telefono.
  bool biometricUnlock = false;

  bool ready = false;
  bool busy = false;
  bool locked = true;
  bool setupDone = false;
  bool onboardingActive = false;
  String? username;
  String? role;
  String? error;

  String day = dayKey(DateTime.now());
  Map<String, dynamic> diary = <String, dynamic>{};
  Map<String, dynamic> shopping = <String, dynamic>{};
  Map<String, dynamic> health = <String, dynamic>{};
  Map<String, dynamic> menu = <String, dynamic>{};
  Map<String, dynamic> breakfast = <String, dynamic>{};
  Map<String, dynamic> budget = <String, dynamic>{};
  // Nomi già visti: aiutano a leggere gli scontrini nuovi.
  List<String> stores = <String>[];
  List<String> products = <String>[];
  /// Ultimo prezzo visto per ogni prodotto già comprato.
  Map<String, double> productPrices = <String, double>{};
  List<dynamic> foods = <dynamic>[];
  List<dynamic> recipes = <dynamic>[];
  bool offline = false;

  int themeIndex = 0;
  String font = 'system';
  double textScale = 1.0;
  String baseUrl = '';

  AppTheme get appTheme => appThemes[themeIndex.clamp(0, appThemes.length - 1)];

  Map<String, dynamic> get water =>
      (health['water'] as Map<String, dynamic>?) ?? <String, dynamic>{};

  Map<String, dynamic> get target {
    final targetState = health['target'] as Map<String, dynamic>?;
    return (targetState?['active'] as Map<String, dynamic>?) ?? <String, dynamic>{};
  }

  Map<String, dynamic> get profile {
    final targetState = health['target'] as Map<String, dynamic>?;
    return (targetState?['profile'] as Map<String, dynamic>?) ?? <String, dynamic>{};
  }

  bool get needsOnboarding {
    final p = profile;
    final profileEmpty = p['age'] == null && p['heightCm'] == null && p['weightKg'] == null;
    final targetKcal = (target['kcal'] as num?) ?? 0;
    return profileEmpty || targetKcal <= 0;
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
  String get month => dayKey(DateTime.now()).substring(0, 7);

  String get defaultBase => kIsWeb ? '' : 'https://api.greenbottle.online';

  Future<void> boot() async {
    prefs = await SharedPreferences.getInstance();
    baseUrl = prefs.getString('baseUrl') ?? defaultBase;
    // Migrazione: il vecchio IP del Raspberry non esiste più.
    if (baseUrl == 'http://192.168.1.108:3000') {
      baseUrl = defaultBase;
      await prefs.setString('baseUrl', baseUrl);
    }
    biometricUnlock = prefs.getBool('biometricUnlock') ?? false;
    themeIndex = prefs.getInt('themeIndex') ?? 0;
    font = prefs.getString('font') ?? 'system';
    textScale = prefs.getDouble('textScale') ?? 1.0;
    api = Api(baseUrl);
    api.access = await _secure.read(key: 'access');
    api.refresh = await _secure.read(key: 'refresh');
    // Migrazione da SharedPreferences in chiaro.
    final oldAccess = prefs.getString('access');
    final oldRefresh = prefs.getString('refresh');
    if (oldAccess != null && oldAccess.isNotEmpty && api.access == null) {
      api.access = oldAccess;
      await _secure.write(key: 'access', value: oldAccess);
    }
    if (oldRefresh != null && oldRefresh.isNotEmpty && api.refresh == null) {
      api.refresh = oldRefresh;
      await _secure.write(key: 'refresh', value: oldRefresh);
    }
    await prefs.remove('access');
    await prefs.remove('refresh');
    api.onTokens = _saveTokens;
    await checkAuth();
  }

  Future<void> _saveTokens() async {
    if (api.access == null || api.access!.isEmpty) {
      await _secure.delete(key: 'access');
    } else {
      await _secure.write(key: 'access', value: api.access!);
    }
    if (api.refresh == null || api.refresh!.isEmpty) {
      await _secure.delete(key: 'refresh');
    } else {
      await _secure.write(key: 'refresh', value: api.refresh!);
    }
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
          // Con lo sblocco rapido acceso chiedo sempre impronta o PIN, anche
          // se l'accesso è ancora valido.
          locked = biometricUnlock;
        } on ApiException {
          locked = true;
        }
      }
      ready = true;
      notifyListeners();
      if (!locked) await refresh();
    } on ApiException catch (exception) {
      ready = true;
      handle(exception);
      // Server irraggiungibile ma c'è una sessione salvata: apro la cache.
      if (exception.status == null && api.access != null) {
        offline = true;
        setupDone = true;
        locked = false;
        await _loadCache();
      } else {
        locked = true;
      }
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
      await _loadBudget();
    } on ApiException catch (exception) {
      if (exception.status != 401) offline = true;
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
      await prefs.setString('cache_budget', jsonEncode(budget));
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
      await _loadCachedBudget();
    } catch (_) {}
  }

  /// Il budget si carica a parte: un server vecchio non ferma il resto dell'app.
  Future<void> _loadBudget() async {
    try {
      budget = await api.budgetMonth(month);
      await prefs.setString('cache_budget', jsonEncode(budget));
      // I negozi del mese valgono anche se il server è vecchio.
      final byStore = budget['byStore'];
      if (byStore is List) {
        stores = [
          for (final row in byStore)
            if (row is Map && row['store'] is String) row['store'] as String,
        ];
      }
      await _loadNames();
    } on ApiException {
      if (budget.isEmpty) await _loadCachedBudget();
    }
  }

  /// Nomi dei negozi e dei prodotti già comprati. Se il server è vecchio,
  /// resto senza: la lettura dello scontrino funziona lo stesso.
  Future<void> _loadNames() async {
    try {
      final storeRows = await api.knownStores();
      final productRows = await api.knownProducts();
      final known = {
        ...stores,
        for (final row in storeRows)
          if (row is Map && row['store'] is String) row['store'] as String,
      };
      stores = known.toList();
      products = [
        for (final row in productRows)
          if (row is Map && row['name'] is String) row['name'] as String,
      ];
      productPrices = {
        for (final row in productRows)
          if (row is Map && row['name'] is String && row['price'] is num)
            row['name'] as String: (row['price'] as num).toDouble(),
      };
    } on ApiException {
      // Senza nomi vecchi si legge lo stesso.
    }
  }

  Future<void> _loadCachedBudget() async {
    try {
      final cached = prefs.getString('cache_budget');
      if (cached != null) budget = jsonDecode(cached) as Map<String, dynamic>;
    } catch (_) {}
  }


  Future<bool> run(Future<void> Function() action) async {
    if (offline) {
      error = 'Nessuna connessione. Modifica non salvata.';
      notifyListeners();
      return false;
    }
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
      if (exception.status != 401) offline = true;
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
    await run(() async {
      await api.addWater(day, ml);
    });
  }

  Future<List<Map<String, dynamic>>> waterHistory(int days) async {
    final now = DateTime.now();
    final results = await Future.wait(List.generate(days, (i) {
      final d = dayKey(now.subtract(Duration(days: days - 1 - i)));
      return api.health(d).then((h) {
        final w = h['water'] as Map<String, dynamic>? ?? <String, dynamic>{};
        return <String, dynamic>{
          'day': d,
          'total_ml': (w['total_ml'] as num?) ?? 0,
          'goal_ml': (w['goal_ml'] as num?) ?? 2000,
        };
      }).catchError((_) => <String, dynamic>{
            'day': d,
            'total_ml': 0,
            'goal_ml': 2000,
          });
    }));
    return results;
  }

  Future<void> removeWater(int id) async {
    await run(() async {
      await api.removeWater(id);
    });
  }

  Future<void> saveWaterSettings(num goal, num glass, num bottle, [List<num> custom = const []]) async {
    await run(() async {
      await api.saveWaterSettings({
        'goalMl': goal,
        'glassMl': glass,
        'bottleMl': bottle,
        'customMl': custom,
      });
    });
  }

  Future<bool> setTarget(num kcal, num protein, num carbs, num fat) => run(() async {
        await api.saveTarget({
          'mode': 'manual',
          'manual': {'kcal': kcal, 'protein': protein, 'carbs': carbs, 'fat': fat},
        });
        health = await api.health(day);
      });

  Future<bool> saveProfile({
    required String sex,
    required num age,
    required num heightCm,
    required num weightKg,
    required String activity,
    required String goal,
  }) =>
      run(() async {
        await api.saveTarget({
          'sex': sex,
          'age': age,
          'heightCm': heightCm,
          'weightKg': weightKg,
          'activity': activity,
          'goal': goal,
          'mode': 'auto',
        });
        try {
          await api.saveWeight(weightKg);
        } catch (_) {
          // Il peso non blocca il calcolo del fabbisogno.
        }
        health = await api.health(day);
      });

  Future<bool> addFood(Map<String, dynamic> payload) => run(() async {
        await api.addFood(payload);
      });

  Future<bool> setStock(int id, num grams) => run(() async {
        await api.updateStock(id, grams);
      });

  Future<bool> addStock(int foodId, Map<String, dynamic> payload) => run(() async {
        await api.addStock(foodId, payload);
      });

  Future<bool> deleteFood(int id) => run(() async {
        await api.deleteFood(id);
      });

  Future<bool> addMeal({required String meal, int? foodId, int? recipeId, required num grams}) => run(() async {
        await api.addDiary({
          'day': day,
          'meal': meal,
          'foodId': ?foodId,
          'recipeId': ?recipeId,
          'grams': grams,
        });
      });

  Future<bool> removeMeal(int id) => run(() async {
        await api.deleteDiary(id);
      });

  Future<bool> setFoodTags(int id, List<String> tags) => run(() async {
        await api.updateTags(id, tags);
      });

  Future<bool> generateMenu(String meal) => run(() async {
        menu = await api.generateMenu(day, meal);
      });

  Future<bool> applyMenu(String meal) => run(() async {
        await api.applyMenu(day, meal);
      });

  Future<bool> saveMenuSettings(Map<String, dynamic> payload) => run(() async {
        await api.saveMenuSettings(payload);
        menu = await api.menu(day);
      });

  Future<bool> setBreakfastActive(bool active) => run(() async {
        await api.setBreakfastActive(active);
      });

  Future<bool> addBreakfastItem({int? foodId, int? recipeId, required num grams}) => run(() async {
        await api.addBreakfastItem(foodId: foodId, recipeId: recipeId, grams: grams);
      });

  Future<bool> removeBreakfastItem(int id) => run(() async {
        await api.removeBreakfastItem(id);
      });

  Future<bool> addShoppingItem(String name) => run(() async {
        await api.addShoppingItem(name);
      });

  Future<bool> addShoppingFood(int foodId) => run(() async {
        await api.addShoppingFood(foodId);
      });

  Future<bool> removeShoppingItem(int id) => run(() async {
        await api.removeShoppingItem(id);
      });

  Future<bool> buyShoppingItem(int id, num grams) => run(() async {
        await api.buyShoppingItem(id, grams);
      });

  Future<bool> setBudget(num amount, num startSpent) => run(() async {
        // Se il periodo è iniziato il mese prima, salvo sul mese del periodo.
        final key = '${budget['month'] ?? month}';
        budget = await api.saveBudget(key, {'amount': amount, 'startSpent': startSpent});
      });

  Future<bool> setBudgetStartDay(int day) => run(() async {
        await api.saveBudgetSettings(day);
      });

  Future<bool> addExpense(Map<String, dynamic> payload) => run(() async {
        await api.addExpense(payload);
      });

  Future<bool> updateExpense(int id, Map<String, dynamic> payload) => run(() async {
        await api.updateExpense(id, payload);
      });

  Future<bool> removeExpense(int id) => run(() async {
        await api.deleteExpense(id);
      });

  Future<void> saveBaseUrl(String value) async {
    baseUrl = value.trim();
    await prefs.setString('baseUrl', baseUrl);
    api = Api(baseUrl);
    api.access = await _secure.read(key: 'access');
    api.refresh = await _secure.read(key: 'refresh');
    api.onTokens = _saveTokens;
    notifyListeners();
    await checkAuth();
  }

  Future<void> setTheme(int index) async {
    themeIndex = index;
    await prefs.setInt('themeIndex', index);
    notifyListeners();
  }

  Future<void> setBiometricUnlock(bool value) async {
    biometricUnlock = value;
    await prefs.setBool('biometricUnlock', value);
    notifyListeners();
  }



  Future<void> setFont(String value) async {
    font = value;
    await prefs.setString('font', value);
    notifyListeners();
  }

  Future<void> setTextScale(double value) async {
    textScale = value;
    await prefs.setDouble('textScale', value);
    notifyListeners();
  }
}
