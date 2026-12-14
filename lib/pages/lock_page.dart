import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

import '../api.dart';
import '../main.dart';
import 'admin_page.dart';
import 'settings_page.dart';

class LockPage extends StatefulWidget {
  const LockPage({super.key});

  @override
  State<LockPage> createState() => _LockPageState();
}

class _LockPageState extends State<LockPage> {
  final name = TextEditingController();
  final password = TextEditingController();
  String? error;
  bool busy = false;
  final _auth = LocalAuthentication();

  @override
  void initState() {
    super.initState();
    // Se lo sblocco rapido è acceso, chiedo subito impronta o PIN.
    WidgetsBinding.instance.addPostFrameCallback((_) => autoUnlock());
  }

  /// Chiede una volta sola: se annulli, scrivi la password.
  Future<void> autoUnlock() async {
    if (!mounted || kIsWeb) return;
    final state = AppScope.of(context);
    if (!state.biometricUnlock || state.api.refresh == null) return;
    await biometricLogin();
  }

  @override
  void dispose() {
    name.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    final state = AppScope.of(context);
    if (name.text.trim().isEmpty || password.text.isEmpty) {
      setState(() => error = 'Scrivi nome utente e password.');
      return;
    }

    setState(() {
      busy = true;
      error = null;
    });
    try {
      await state.login(name.text.trim(), password.text);
    } on ApiException catch (exception) {
      setState(() => error = exception.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> biometricLogin() async {
    final state = AppScope.of(context);
    if (state.api.refresh == null) {
      setState(() => error = 'Nessuna sessione salvata. Inserisci la password.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      // biometricOnly: false vuol dire che vale anche il PIN del telefono.
      final ok = await _auth.authenticate(
        localizedReason: 'Sblocca Dispensabile',
        options: const AuthenticationOptions(biometricOnly: false, stickyAuth: true),
      );
      if (!ok) {
        if (mounted) setState(() => busy = false);
        return;
      }
      final renewed = await state.renewSession();
      if (!renewed) {
        if (mounted) setState(() => error = 'Sessione scaduta. Inserisci la password.');
      }
    } catch (_) {
      if (mounted) setState(() => error = 'Biometria non disponibile.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void openAdmin() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminPage()));
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final senzaAccount = !state.setupDone;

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
                    senzaAccount ? 'Nessun account' : 'Entra',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    senzaAccount
                        ? 'Crea l\u2019amministratore dal sito, in rete locale. Poi l\u2019amministratore crea il tuo utente.'
                        : 'Dispensa e diario sono protetti.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 24),
                  if (!senzaAccount) ...[
                    TextField(
                      controller: name,
                      autofocus: true,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.username],
                      decoration: const InputDecoration(labelText: 'Nome utente'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: password,
                      obscureText: true,
                      autofillHints: const [AutofillHints.password],
                      decoration: const InputDecoration(labelText: 'Password'),
                      onSubmitted: (_) => submit(),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        error!,
                        style: TextStyle(color: scheme.error),
                        textAlign: TextAlign.center,
                      ),
                    ],
                    const SizedBox(height: 20),
                    if (!kIsWeb && AppScope.of(context).api.refresh != null) ...[
                      OutlinedButton.icon(
                        onPressed: busy ? null : biometricLogin,
                        icon: const Icon(Icons.fingerprint),
                        label: const Text('Entra con impronta o PIN'),
                      ),
                      const SizedBox(height: 12),
                    ],
                    FilledButton(
                      onPressed: busy ? null : submit,
                      child: busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Entra'),
                    ),
                  ],
                  const SizedBox(height: 8),
                  if (kIsWeb)
                    TextButton.icon(
                      onPressed: openAdmin,
                      icon: const Icon(Icons.admin_panel_settings_outlined),
                      label: const Text('Amministrazione'),
                    ),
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
