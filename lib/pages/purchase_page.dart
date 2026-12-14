import 'package:flutter/material.dart';

import '../format.dart';
import 'add_food_page.dart';

/// Riepilogo di un acquisto appena scansionato. Da qui porti i prodotti in
/// dispensa, uno alla volta: il nome è già scritto.
class PurchasePage extends StatefulWidget {
  const PurchasePage({super.key, this.store, this.total, this.items = const []});

  /// Negozio e totale dello scontrino.
  final String? store;
  final double? total;

  /// Prodotti scelti: nome e prezzo.
  final List<Map<String, dynamic>> items;

  @override
  State<PurchasePage> createState() => _PurchasePageState();
}

class _PurchasePageState extends State<PurchasePage> {
  final added = <String>{};

  Future<void> _add(String name) async {
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => AddFoodPage(initialName: name)),
    );
    if (done == true && mounted) setState(() => added.add(name));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final small = TextStyle(fontSize: 12, color: scheme.onSurfaceVariant);
    final total = widget.total;

    return Scaffold(
      appBar: AppBar(title: const Text('Riepilogo acquisto')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${widget.store ?? 'Scontrino'}', style: theme.textTheme.titleMedium),
                  if (total != null) ...[
                    const SizedBox(height: 4),
                    Text(euroText(total), style: theme.textTheme.headlineSmall),
                  ],
                  if (widget.items.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text('${widget.items.length} prodotti', style: small),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text('Aggiungi alla dispensa', style: theme.textTheme.titleMedium),
          Text('Un prodotto alla volta. Il nome è già scritto: la ricerca su Open Food Facts parte da sola.', style: small),
          for (final item in widget.items)
            Builder(
              builder: (context) {
                final name = '${item['name'] ?? ''}'.trim();
                final price = item['price'];
                final done = added.contains(name);

                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(name),
                  subtitle: price is num && price > 0 ? Text(euroText(price), style: small) : null,
                  trailing: done
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.check_circle, size: 20, color: scheme.primary),
                            const SizedBox(width: 4),
                            Text('In dispensa', style: small),
                          ],
                        )
                      : OutlinedButton(
                          onPressed: name.isEmpty ? null : () => _add(name),
                          child: const Text('Aggiungi'),
                        ),
                );
              },
            ),
        ],
      ),
    );
  }
}
