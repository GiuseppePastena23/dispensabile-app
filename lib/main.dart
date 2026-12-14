import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pages/diary_page.dart';
import 'pages/home_page.dart';
import 'pages/lock_page.dart';
import 'pages/recipes_page.dart';
import 'pages/stats_page.dart';
import 'pages/weekly_menu_page.dart';
import 'pages/pantry_page.dart';
import 'pages/onboarding_page.dart';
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
            theme: state.appTheme,
            font: state.font,
          ),
          darkTheme: buildAppTheme(
            theme: state.appTheme,
            font: state.font,
          ),
          themeMode: state.appTheme.scheme.brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(state.textScale.clamp(0.85, 1.3)),
            ),
            child: child!,
          ),
          home: state.ready ? (state.locked ? const LockPage() : ((state.needsOnboarding || state.onboardingActive) ? const OnboardingPage() : const Shell())) : const SplashPage(),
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
