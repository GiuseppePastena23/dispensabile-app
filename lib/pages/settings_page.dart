import 'package:flutter/material.dart';

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:path_provider/path_provider.dart';

import '../format.dart';
import '../main.dart';
import '../notifications.dart';
import '../state.dart';
import '../theme.dart';
import 'stats_page.dart';
import 'recurring_meals_page.dart';
import 'budget_page.dart';
import 'onboarding_page.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final server = TextEditingController();
  final kcal = TextEditingController();
  final protein = TextEditingController();
  final carbs = TextEditingController();
  final fat = TextEditingController();
  bool filled = false;
  int summaryHour = AppNotifications.defaultSummaryHour;
  int summaryMinute = AppNotifications.defaultSummaryMinute;
  int waterHour = AppNotifications.defaultWaterHour;
  int waterMinute = AppNotifications.defaultWaterMinute;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!filled) {
      final state = AppScope.of(context);
      final prefs = state.prefs;
      summaryHour = prefs.getInt('reminderSummaryHour') ?? AppNotifications.defaultSummaryHour;
      summaryMinute = prefs.getInt('reminderSummaryMinute') ?? AppNotifications.defaultSummaryMinute;
      waterHour = prefs.getInt('reminderWaterHour') ?? AppNotifications.defaultWaterHour;
      waterMinute = prefs.getInt('reminderWaterMinute') ?? AppNotifications.defaultWaterMinute;
      final target = state.target;
      server.text = state.baseUrl;
      kcal.text = target['kcal'] == null ? '' : amountText(target['kcal'] as num);
      protein.text = target['protein'] == null ? '' : amountText(target['protein'] as num);
      carbs.text = target['carbs'] == null ? '' : amountText(target['carbs'] as num);
      fat.text = target['fat'] == null ? '' : amountText(target['fat'] as num);
      filled = true;
    }
  }

  @override
  void dispose() {
    server.dispose();
    kcal.dispose();
    protein.dispose();
    carbs.dispose();
    fat.dispose();
    super.dispose();
  }

  Future<void> _exportData(BuildContext context) async {
    final state = AppScope.of(context);
    try {
      final bytes = await state.api.backup();
      if (kIsWeb) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Backup scaricato.')),
          );
        }
        return;
      }
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/spesa-backup.db');
      await file.writeAsBytes(bytes);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup salvato in: ${file.path}')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Errore export: $e')),
        );
      }
    }
  }

  /// Obiettivo della giornata: serve al menu e alle barre di riepilogo.
  /// Accendo o spengo lo sblocco rapido. Prima controllo che il telefono
  /// abbia impronta o PIN, altrimenti non funziona.
  Future<void> _toggleBiometric(bool value) async {
    final state = AppScope.of(context);

    void tell(String message) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }

    if (!value) {
      await state.setBiometricUnlock(false);
      tell('Sblocco rapido spento.');
      return;
    }
    if (kIsWeb) {
      tell('Sblocco rapido solo sul telefono.');
      return;
    }

    var supported = false;
    try {
      supported = await LocalAuthentication().isDeviceSupported();
    } catch (_) {
      supported = false;
    }
    if (!supported) {
      tell('Questo telefono non ha impronta o PIN impostati.');
      return;
    }
    if (state.api.refresh == null) {
      tell('Entra prima con nome utente e password.');
      return;
    }

    await state.setBiometricUnlock(true);
    tell('Sblocco rapido acceso. Alla prossima apertura ti chiedo impronta o PIN.');
  }

  Future<void> _saveTarget() async {
    final state = AppScope.of(context);
    num read(TextEditingController controller) =>
        double.tryParse(controller.text.replaceAll(',', '.')) ?? 0;

    if (read(kcal) <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Scrivi le calorie del giorno.')),
      );
      return;
    }

    final ok = await state.setTarget(read(kcal), read(protein), read(carbs), read(fat));
    if (ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Obiettivo salvato.')));
    }
  }

  /// Sceglie l'ora di un promemoria e riprogramma le notifiche.
  Future<void> _pickReminder(bool water) async {
    final state = AppScope.of(context);
    final initial = TimeOfDay(
      hour: water ? waterHour : summaryHour,
      minute: water ? waterMinute : summaryMinute,
    );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    if (water) {
      waterHour = picked.hour;
      waterMinute = picked.minute;
    } else {
      summaryHour = picked.hour;
      summaryMinute = picked.minute;
    }
    await state.prefs.setInt('reminderSummaryHour', summaryHour);
    await state.prefs.setInt('reminderSummaryMinute', summaryMinute);
    await state.prefs.setInt('reminderWaterHour', waterHour);
    await state.prefs.setInt('reminderWaterMinute', waterMinute);
    await AppNotifications.scheduleReminders(
      summaryHour: summaryHour,
      summaryMinute: summaryMinute,
      waterHour: waterHour,
      waterMinute: waterMinute,
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Impostazioni')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text('Tema', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: _ThemePicker(state: state),
            ),
          ),
          const SizedBox(height: 16),
          Text('Font', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: state.font,
            decoration: const InputDecoration(border: OutlineInputBorder()),
            items: [
              for (final f in appFonts)
                DropdownMenuItem(value: f, child: Text(f == 'system' ? 'Predefinito' : f)),
            ],
            onChanged: (value) {
              if (value != null) state.setFont(value);
            },
          ),
          const SizedBox(height: 16),
          Text('Dimensione testo', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<double>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 0.9, label: Text('Piccolo')),
              ButtonSegment(value: 1.0, label: Text('Normale')),
              ButtonSegment(value: 1.15, label: Text('Grande')),
            ],
            selected: {state.textScale},
            onSelectionChanged: (value) => state.setTextScale(value.first),
          ),
          const SizedBox(height: 20),
          Text('Server', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          TextField(
            controller: server,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Indirizzo del server',
              hintText: 'https://api.greenbottle.online',
              helperText: 'Sul web puoi lasciare vuoto: usa la stessa pagina.',
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () async {
              await state.saveBaseUrl(server.text);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Indirizzo salvato.')),
                );
              }
            },
            child: const Text('Salva indirizzo'),
          ),
          const SizedBox(height: 16),
          Text('Obiettivo giornaliero', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Serve al menu generato e alle barre della giornata.',
                    style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: kcal,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'kcal'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: protein,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Proteine (g)'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: carbs,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Carboidrati (g)'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: fat,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Grassi (g)'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _saveTarget, child: const Text('Salva obiettivo')),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const OnboardingPage()),
                    ),
                    child: const Text('Ricalcola fabbisogno'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Accesso', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: SwitchListTile(
              title: const Text('Entra con impronta o PIN'),
              subtitle: const Text(
                "All'apertura sblocchi con l'impronta, il volto o il PIN del telefono. "
                'Serve una sessione già aperta.',
              ),
              value: state.biometricUnlock,
              onChanged: _toggleBiometric,
            ),
          ),
          const SizedBox(height: 16),
          Text('Promemoria', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.alarm_outlined),
                  title: const Text('Riepilogo scorte'),
                  subtitle: const Text('Controlla scorte e scadenze'),
                  trailing: Text(
                    '${summaryHour.toString().padLeft(2, '0')}:${summaryMinute.toString().padLeft(2, '0')}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  onTap: () => _pickReminder(false),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.water_drop_outlined),
                  title: const Text('Promemoria acqua'),
                  subtitle: const Text('Ricordati di bere'),
                  trailing: Text(
                    '${waterHour.toString().padLeft(2, '0')}:${waterMinute.toString().padLeft(2, '0')}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  onTap: () => _pickReminder(true),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text('Dati', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.account_balance_wallet_outlined),
                  title: const Text('Budget spesa'),
                  subtitle: const Text('Quanto spendi ogni mese'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const BudgetPage()),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.bar_chart_outlined),
                  title: const Text('Statistiche'),
                  subtitle: const Text('Grafici settimanali'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const StatsPage()),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.repeat),
                  title: const Text('Pasti ricorrenti'),
                  subtitle: const Text('Alimenti che si aggiungono da soli ogni giorno'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const RecurringMealsPage()),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.download_outlined),
                  title: const Text('Esporta backup'),
                  subtitle: const Text('Scarica il database'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _exportData(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text('Sicurezza', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (state.username != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('Sei entrato come ${state.username}.'),
            ),
          OutlinedButton.icon(
            onPressed: () async {
              await state.lockNow();
              if (context.mounted) Navigator.of(context).popUntil((route) => route.isFirst);
            },
            icon: const Icon(Icons.lock_outline),
            label: const Text('Blocca ora'),
          ),
          const SizedBox(height: 24),
          Text(
            'Spesa · app personale per dispensa, pasti, spesa e acqua.',
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _ThemePicker extends StatefulWidget {
  const _ThemePicker({required this.state});
  final AppState state;

  @override
  State<_ThemePicker> createState() => _ThemePickerState();
}

class _ThemePickerState extends State<_ThemePicker> with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    final isDark = widget.state.appTheme.scheme.brightness == Brightness.dark;
    _tabs = TabController(length: 2, vsync: this, initialIndex: isDark ? 1 : 0);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lightThemes = <int>[];
    final darkThemes = <int>[];
    for (var i = 0; i < appThemes.length; i++) {
      if (appThemes[i].scheme.brightness == Brightness.light) {
        lightThemes.add(i);
      } else {
        darkThemes.add(i);
      }
    }

    return Column(
      children: [
        TabBar(
          controller: _tabs,
          tabs: const [Tab(text: 'Chiaro'), Tab(text: 'Scuro')],
        ),
        SizedBox(
          height: 260,
          child: TabBarView(
            controller: _tabs,
            children: [
              _ThemeGrid(indices: lightThemes, state: widget.state),
              _ThemeGrid(indices: darkThemes, state: widget.state),
            ],
          ),
        ),
      ],
    );
  }
}

class _ThemeGrid extends StatelessWidget {
  const _ThemeGrid({required this.indices, required this.state});
  final List<int> indices;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.only(top: 12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.85,
      ),
      itemCount: indices.length,
      itemBuilder: (context, i) {
        final idx = indices[i];
        final theme = appThemes[idx];
        final scheme = theme.scheme;
        final selected = state.themeIndex == idx;
        return InkWell(
          onTap: () => state.setTheme(idx),
          borderRadius: BorderRadius.circular(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: scheme.surface,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? scheme.primary : scheme.outlineVariant,
                    width: selected ? 3 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: scheme.secondary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                theme.name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  color: selected ? scheme.primary : Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
