import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pages/diary_page.dart';
import 'pages/home_page.dart';
import 'pages/lock_page.dart';
import 'pages/recipes_page.dart';
import 'pages/stats_page.dart';
import 'pages/weekly_menu_page.dart';
import 'pages/pantry_page.dart';
import 'pages/settings_page.dart';
import 'pages/shopping_page.dart';
import 'notifications.dart';
import 'state.dart';
import 'theme.dart';

void main() => runApp(const SpesaApp());

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

class SpesaApp extends StatefulWidget {
  const SpesaApp({super.key});

  @override
  State<SpesaApp> createState() => _SpesaAppState();
}

class _SpesaAppState extends State<SpesaApp> {
  final state = AppState();

  @override
  void initState() {
    super.initState();
    state.boot();
  }

  @override
  void dispose() {
    state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: ListenableBuilder(
        listenable: state,
        builder: (context, _) => MaterialApp(
          title: 'Spesa',
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(
            dark: false,
            palette: state.palette,
            autoSecondary: state.autoSecondary,
          ),
          darkTheme: buildAppTheme(
            dark: true,
            palette: state.palette,
            autoSecondary: state.autoSecondary,
          ),
          themeMode: state.mode,
          home: state.ready ? (state.locked ? const LockPage() : const Shell()) : const SplashPage(),
        ),
      ),
    );
  }
}

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkNotifications());
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final prefs = await SharedPreferences.getInstance();
      await AppNotifications.scheduleReminders(
        summaryHour: prefs.getInt('reminderSummaryHour') ?? AppNotifications.defaultSummaryHour,
        summaryMinute: prefs.getInt('reminderSummaryMinute') ?? AppNotifications.defaultSummaryMinute,
        waterHour: prefs.getInt('reminderWaterHour') ?? AppNotifications.defaultWaterHour,
        waterMinute: prefs.getInt('reminderWaterMinute') ?? AppNotifications.defaultWaterMinute,
      );
    });
  }

  Future<void> _checkNotifications() async {
    final state = AppScope.of(context);
    final prefs = await SharedPreferences.getInstance();
    final today = DateTime.now().toIso8601String().substring(0, 10);
    if (prefs.getString('lastNotify') == today) return;
    final expiring = state.foods.whereType<Map<String, dynamic>>().where((f) {
      final d = f['nearest_expiry']?.toString();
      if (d == null) return false;
      try {
        return DateTime.parse(d).difference(DateTime.now()).inDays <= 3;
      } catch (_) {
        return false;
      }
    }).length;
    final low = state.foods.whereType<Map<String, dynamic>>().where((f) {
      final stock = (f['stock_g'] as num?) ?? 0;
      final minStock = (f['min_stock'] as num?) ?? 0;
      return minStock > 0 && stock <= minStock;
    }).length;
    if (expiring == 0 && low == 0) return;
    await AppNotifications.show(
      'Spesa',
      'Hai $expiring prodotti in scadenza e $low con scorta bassa.',
    );
    await prefs.setString('lastNotify', today);
  }

  static const titles = ['Oggi', 'Dispensa', 'Diario', 'Spesa'];

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[index]),
        actions: [
          IconButton(
            tooltip: 'Impostazioni',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsPage()),
            ),
            icon: const Icon(Icons.settings_outlined),
          ),
          if (state.busy)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          if (state.offline)
            Material(
              color: Colors.orange,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  children: [
                    const Icon(Icons.cloud_off, color: Colors.white, size: 20),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text('Offline: dati in cache. Le modifiche non vengono salvate.', style: TextStyle(color: Colors.white, fontSize: 13)),
                    ),
                  ],
                ),
              ),
            ),
          if (state.error != null) ErrorBar(message: state.error!, onClose: state.clearError),
          Expanded(
            child: Center(
              // Sul web la finestra è larga: il contenuto resta in colonna.
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: SizedBox.expand(
                  child: IndexedStack(
                    index: index,
                    children: [
                      HomePage(onNavigate: (value) => setState(() => index = value)),
                      const PantryPage(),
                      const DiaryPage(),
                      const ShoppingPage(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (value) => setState(() => index = value),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Oggi'),
          NavigationDestination(icon: Icon(Icons.kitchen_outlined), selectedIcon: Icon(Icons.kitchen), label: 'Dispensa'),
          NavigationDestination(icon: Icon(Icons.today_outlined), selectedIcon: Icon(Icons.today), label: 'Diario'),
          NavigationDestination(icon: Icon(Icons.shopping_cart_outlined), selectedIcon: Icon(Icons.shopping_cart), label: 'Spesa'),
        ],
      ),
    );
  }
}

class ErrorBar extends StatelessWidget {
  const ErrorBar({super.key, required this.message, required this.onClose});

  final String message;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: scheme.onErrorContainer, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(message, style: TextStyle(color: scheme.onErrorContainer)),
            ),
            IconButton(
              onPressed: onClose,
              icon: Icon(Icons.close, color: scheme.onErrorContainer, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}
