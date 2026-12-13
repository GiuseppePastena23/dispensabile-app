import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart';
import 'settings_page.dart';

class LockPage extends StatefulWidget {
  const LockPage({super.key});

  @override
  State<LockPage> createState() => _LockPageState();
}

class _LockPageState extends State<LockPage> {
  final pin = TextEditingController();
  final confirm = TextEditingController();
  String? error;
  bool busy = false;

  @override
  void dispose() {
    pin.dispose();
    confirm.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    final state = AppScope.of(context);
    final value = pin.text.trim();
    if (value.length < 4) {
      setState(() => error = 'Il PIN ha almeno 4 caratteri.');
      return;
    }
    if (!state.pinSet && value != confirm.text.trim()) {
      setState(() => error = 'I due PIN non sono uguali.');
      return;
    }

    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (state.pinSet) {
        await state.unlock(value);
      } else {
        await state.setupPin(value);
      }
    } on ApiException catch (exception) {
      setState(() => error = exception.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final setup = !state.pinSet;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.lock_outline, size: 56, color: scheme.primary),
                  const SizedBox(height: 16),
                  Text(
                    setup ? 'Scegli un PIN' : 'Inserisci il PIN',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    setup
                        ? 'Protegge dispensa e diario. Ti servirà a ogni nuovo accesso.'
                        : 'Dispensa e diario sono protetti.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: pin,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    autofocus: true,
                    textAlign: TextAlign.center,
                    decoration: const InputDecoration(labelText: 'PIN'),
                    onSubmitted: (_) => submit(),
                  ),
                  if (setup) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: confirm,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      decoration: const InputDecoration(labelText: 'Ripeti il PIN'),
                    ),
                  ],
                  if (error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      error!,
                      style: TextStyle(color: scheme.error),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: busy ? null : submit,
                    child: busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(setup ? 'Crea il PIN' : 'Entra'),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const SettingsPage()),
                    ),
                    icon: const Icon(Icons.dns_outlined),
                    label: Text(state.baseUrl.isEmpty ? 'Indirizzo del server' : state.baseUrl),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
