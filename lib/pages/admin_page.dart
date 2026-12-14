import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart';

/// Amministrazione: si usa solo dal sito in rete locale.
/// Il server rifiuta queste richieste quando arrivano dal tunnel.
class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  late final Api api;
  final name = TextEditingController();
  final password = TextEditingController();
  final newName = TextEditingController();
  final newPassword = TextEditingController();

  bool loading = true;
  bool setupDone = false;
  bool isAdmin = false;
  String? error;
  List<dynamic> users = <dynamic>[];
  List<dynamic> sessions = <dynamic>[];

  bool started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    started = true;
    api = Api(AppScope.of(context).baseUrl);
    _load();
  }

  @override
  void dispose() {
    name.dispose();
    password.dispose();
    newName.dispose();
    newPassword.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final state = await api.authState();
      setState(() {
        setupDone = state['setup'] == true;
        loading = false;
      });
    } on ApiException catch (exception) {
      setState(() {
        error = exception.message;
        loading = false;
      });
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      await action();
    } on ApiException catch (exception) {
      setState(() => error = exception.message);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _loadData() async {
    users = await api.adminUsers();
    sessions = await api.adminSessions();
  }

  Future<void> _setup() => _run(() async {
        if (name.text.trim().isEmpty || password.text.length < 12 ||
            !RegExp(r'[a-zA-Z]').hasMatch(password.text) ||
            !RegExp(r'[0-9]').hasMatch(password.text)) {
          throw ApiException('Password di almeno 12 caratteri, con una lettera e un numero.');
        }
        await api.setupAdmin(name.text.trim(), password.text);
        setupDone = true;
        isAdmin = true;
        await _loadData();
      });

  Future<void> _login() => _run(() async {
        final data = await api.login(name.text.trim(), password.text);
        final user = data['user'] as Map<String, dynamic>?;
        if (user?['role'] != 'admin') {
          await api.logout();
          throw ApiException('Questo account non è amministratore.');
        }
        isAdmin = true;
        await _loadData();
      });

  Future<void> _createUser() => _run(() async {
        await api.createUser(newName.text.trim(), newPassword.text);
        newName.clear();
        newPassword.clear();
        await _loadData();
      });

  Future<void> _toggle(Map<String, dynamic> user) => _run(() async {
        users = await api.updateUser(user['id'] as int, {'active': user['active'] != true});
      });

  Future<void> _resetPassword(Map<String, dynamic> user) async {
    final field = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Nuova password per ${user['username']}'),
        content: TextField(
          controller: field,
          obscureText: true,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Password (almeno 8 caratteri)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(field.text),
            child: const Text('Salva'),
          ),
        ],
      ),
    );
    field.dispose();
    if (value == null || value.isEmpty) return;
    await _run(() async {
      users = await api.updateUser(user['id'] as int, {'password': value});
    });
  }

  Future<void> _delete(Map<String, dynamic> user) => _run(() async {
        await api.deleteUser(user['id'] as int);
        await _loadData();
      });

  Future<void> _revoke(Map<String, dynamic> session) => _run(() async {
        await api.revokeSession(session['token'].toString());
        sessions = await api.adminSessions();
      });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Amministrazione')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(error!, style: TextStyle(color: scheme.error)),
                ),
              if (loading) const LinearProgressIndicator(),
              if (!setupDone) ..._setupForm(context),
              if (setupDone && !isAdmin) ..._loginForm(context),
              if (isAdmin) ..._adminBody(context),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _setupForm(BuildContext context) => [
        Text('Crea l\u2019amministratore', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        const Text('È il primo account. Da qui poi crei l\u2019utente che usa l\u2019app.'),
        const SizedBox(height: 12),
        TextField(
          controller: name,
          autofillHints: const [AutofillHints.newUsername],
          decoration: const InputDecoration(labelText: 'Nome utente'),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: password,
          obscureText: true,
          autofillHints: const [AutofillHints.newPassword],
          decoration: const InputDecoration(labelText: 'Password (almeno 8 caratteri)'),
        ),
        const SizedBox(height: 12),
        FilledButton(onPressed: loading ? null : _setup, child: const Text('Crea amministratore')),
      ];

  List<Widget> _loginForm(BuildContext context) => [
        Text('Entra come amministratore', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        TextField(
          controller: name,
          autofillHints: const [AutofillHints.username],
          decoration: const InputDecoration(labelText: 'Nome utente'),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: password,
          obscureText: true,
          autofillHints: const [AutofillHints.password],
          decoration: const InputDecoration(labelText: 'Password'),
          onSubmitted: (_) => _login(),
        ),
        const SizedBox(height: 12),
        FilledButton(onPressed: loading ? null : _login, child: const Text('Entra')),
      ];

  List<Widget> _adminBody(BuildContext context) => [
        Text('Utenti', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final user in users)
          Card(
            child: ListTile(
              title: Text(user['username'].toString()),
              subtitle: Text(
                '${user['role'] == 'admin' ? 'Amministratore' : 'Utente'} · '
                '${user['active'] == true ? 'attivo' : 'disattivato'}',
              ),
              trailing: Wrap(
                spacing: 4,
                children: [
                  IconButton(
                    tooltip: 'Cambia password',
                    onPressed: () => _resetPassword(user as Map<String, dynamic>),
                    icon: const Icon(Icons.key_outlined),
                  ),
                  IconButton(
                    tooltip: user['active'] == true ? 'Disattiva' : 'Attiva',
                    onPressed: () => _toggle(user as Map<String, dynamic>),
                    icon: Icon(user['active'] == true ? Icons.block : Icons.check_circle_outline),
                  ),
                  IconButton(
                    tooltip: 'Cancella',
                    onPressed: () => _delete(user as Map<String, dynamic>),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 16),
        Text('Nuovo utente', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        TextField(
          controller: newName,
          autofillHints: const [AutofillHints.newUsername],
          decoration: const InputDecoration(labelText: 'Nome utente'),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: newPassword,
          obscureText: true,
          autofillHints: const [AutofillHints.newPassword],
          decoration: const InputDecoration(labelText: 'Password (almeno 8 caratteri)'),
        ),
        const SizedBox(height: 12),
        FilledButton(onPressed: loading ? null : _createUser, child: const Text('Crea utente')),
        const SizedBox(height: 24),
        Text('Sessioni aperte', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (sessions.isEmpty) const Text('Nessuna sessione.'),
        for (final session in sessions)
          Card(
            child: ListTile(
              title: Text(session['username'].toString()),
              subtitle: Text('Dal ${session['created_at']}'),
              trailing: IconButton(
                tooltip: 'Chiudi sessione',
                onPressed: () => _revoke(session as Map<String, dynamic>),
                icon: const Icon(Icons.logout),
              ),
            ),
          ),
      ];
}
