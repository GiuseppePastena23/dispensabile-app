import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../main.dart';
import '../theme.dart';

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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!filled) {
      final state = AppScope.of(context);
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

  /// Obiettivo della giornata: serve al menu e alle barre di riepilogo.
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

  /// Primo PIN: senza questo, una dispensa nuova resta sempre aperta.
  Future<void> _createPin() async {
    final state = AppScope.of(context);
    final pin = TextEditingController();
    final confirm = TextEditingController();
    String? error;

    final done = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Imposta un PIN'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: pin,
                obscureText: true,
                keyboardType: TextInputType.number,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'PIN'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: confirm,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Ripeti il PIN'),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    error!,
                    style: TextStyle(color: Theme.of(dialogContext).colorScheme.error),
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: () async {
                final value = pin.text.trim();
                if (value.length < 4) {
                  setDialogState(() => error = 'Il PIN ha almeno 4 caratteri.');
                  return;
                }
                if (value != confirm.text.trim()) {
                  setDialogState(() => error = 'I due PIN non sono uguali.');
                  return;
                }
                try {
                  await state.setupPin(value);
                  if (dialogContext.mounted) Navigator.of(dialogContext).pop(true);
                } on ApiException catch (exception) {
                  setDialogState(() => error = exception.message);
                }
              },
              child: const Text('Crea il PIN'),
            ),
          ],
        ),
      ),
    );

    pin.dispose();
    confirm.dispose();
    if (done == true && mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN impostato.')));
    }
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
          Text('Colori', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Colore principale'),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (var index = 0; index < palettes.length; index += 1)
                        _ColorDot(
                          color: palettes[index].accent,
                          selected: state.accentIndex == index,
                          onTap: () => state.setAccent(index),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Colore secondario automatico'),
                    subtitle: const Text('Lo calcolo dal colore principale'),
                    value: state.autoSecondary,
                    onChanged: state.setAutoSecondary,
                  ),
                  if (!state.autoSecondary)
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (var index = 0; index < palettes.length; index += 1)
                          _ColorDot(
                            color: palettes[index].secondary,
                            selected: state.secondaryIndex == index,
                            onTap: () => state.setSecondary(index),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Aspetto', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: ThemeMode.light, label: Text('Chiaro')),
              ButtonSegment(value: ThemeMode.dark, label: Text('Scuro')),
              ButtonSegment(value: ThemeMode.system, label: Text('Automatico')),
            ],
            selected: {state.mode},
            onSelectionChanged: (value) => state.setMode(value.first),
          ),
          const SizedBox(height: 20),
          Text('Server', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          TextField(
            controller: server,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Indirizzo del server',
              hintText: 'http://192.168.1.108:3000',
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
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Sicurezza', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (state.pinSet)
            OutlinedButton.icon(
              onPressed: () async {
                await state.lockNow();
                if (context.mounted) Navigator.of(context).popUntil((route) => route.isFirst);
              },
              icon: const Icon(Icons.lock_outline),
              label: const Text('Blocca ora'),
            )
          else
            OutlinedButton.icon(
              onPressed: _createPin,
              icon: const Icon(Icons.lock_outline),
              label: const Text('Imposta PIN'),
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

class _ColorDot extends StatelessWidget {
  const _ColorDot({required this.color, required this.selected, required this.onTap});

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? Theme.of(context).colorScheme.onSurface : Colors.transparent,
            width: 3,
          ),
        ),
        child: selected
            ? Icon(
                Icons.check,
                size: 20,
                color: color.computeLuminance() > 0.45 ? Colors.black87 : Colors.white,
              )
            : null,
      ),
    );
  }
}
