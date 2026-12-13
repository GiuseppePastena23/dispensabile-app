import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../api.dart';
import '../format.dart';
import '../main.dart';

class StatsPage extends StatefulWidget {
  const StatsPage({super.key});

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  Map<String, dynamic>? _stats;
  bool _loading = true;
  String? _error;
  final _weightCtrl = TextEditingController();
  bool _savingWeight = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _weightCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final state = AppScope.of(context);
    try {
      final data = await state.api.weekStats(null);
      if (mounted) {
        final latest = (data['weight'] as Map<String, dynamic>?)?['latest'] as Map<String, dynamic>?;
        if (latest != null && latest['kg'] != null) {
          _weightCtrl.text = '${latest['kg']}';
        }
        setState(() { _stats = data; _loading = false; _error = null; });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    }
  }

  Future<void> _saveWeight() async {
    final state = AppScope.of(context);
    final kg = double.tryParse(_weightCtrl.text.replaceAll(',', '.'));
    if (kg == null) return;
    setState(() => _savingWeight = true);
    try {
      await state.api.saveWeight(kg);
      await _load();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _savingWeight = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Statistiche settimanali')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!, style: TextStyle(color: scheme.error)))
              : _stats == null
                  ? const Center(child: Text('Nessun dato'))
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      children: [
                        _WeightCard(
                          controller: _weightCtrl,
                          saving: _savingWeight,
                          onSave: _saveWeight,
                          latest: (_stats!['weight'] as Map<String, dynamic>?)?['latest'] as Map<String, dynamic>?,
                        ),
                        const SizedBox(height: 16),
                        _KcalChart(stats: _stats!),
                        const SizedBox(height: 16),
                        _MacroSummary(stats: _stats!),
                      ],
                    ),
    );
  }
}

class _KcalChart extends StatelessWidget {
  const _KcalChart({required this.stats});
  final Map<String, dynamic> stats;

  @override
  Widget build(BuildContext context) {
    final days = (stats['days'] as List<dynamic>?) ?? <dynamic>[];
    if (days.isEmpty) return const SizedBox.shrink();

    final spots = <FlSpot>[];
    for (int i = 0; i < days.length; i++) {
      final d = days[i] as Map<String, dynamic>;
      final kcal = (d['kcal'] as num?)?.toDouble() ?? 0;
      spots.add(FlSpot(i.toDouble(), kcal));
    }

    final maxY = spots.map((s) => s.y).fold(0.0, (a, b) => a > b ? a : b);
    final target = (stats['target']?['kcal'] as num?)?.toDouble() ?? 2500;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Calorie per giorno', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 16),
            SizedBox(
              height: 200,
              child: LineChart(
                LineChartData(
                  minY: 0,
                  maxY: (maxY > target ? maxY : target) * 1.1,
                  gridData: const FlGridData(show: true),
                  titlesData: FlTitlesData(
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          final idx = value.toInt();
                          if (idx < 0 || idx >= days.length) return const SizedBox.shrink();
                          final d = days[idx] as Map<String, dynamic>;
                          final day = (d['day'] as String?) ?? '';
                          return Text(day.length >= 10 ? day.substring(8) : day, style: const TextStyle(fontSize: 10));
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: true, reservedSize: 40),
                    ),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  borderData: FlBorderData(show: false),
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      isCurved: true,
                      color: Theme.of(context).colorScheme.primary,
                      barWidth: 3,
                      dotData: const FlDotData(show: true),
                    ),
                    LineChartBarData(
                      spots: List.generate(days.length, (i) => FlSpot(i.toDouble(), target)),
                      isCurved: false,
                      color: Theme.of(context).colorScheme.secondary.withValues(alpha: 0.5),
                      barWidth: 1,
                      dotData: const FlDotData(show: false),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MacroSummary extends StatelessWidget {
  const _MacroSummary({required this.stats});
  final Map<String, dynamic> stats;

  @override
  Widget build(BuildContext context) {
    final days = (stats['days'] as List<dynamic>?) ?? <dynamic>[];
    if (days.isEmpty) return const SizedBox.shrink();

    double totalKcal = 0, totalProtein = 0, totalCarbs = 0, totalFat = 0;
    for (final d in days) {
      final m = d as Map<String, dynamic>;
      totalKcal += (m['kcal'] as num?)?.toDouble() ?? 0;
      totalProtein += (m['protein'] as num?)?.toDouble() ?? 0;
      totalCarbs += (m['carbs'] as num?)?.toDouble() ?? 0;
      totalFat += (m['fat'] as num?)?.toDouble() ?? 0;
    }
    final n = days.length;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Media giornaliera (ultimi $n giorni)', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            _MacroRow(label: 'Calorie', value: totalKcal / n, unit: 'kcal'),
            _MacroRow(label: 'Proteine', value: totalProtein / n, unit: 'g'),
            _MacroRow(label: 'Carboidrati', value: totalCarbs / n, unit: 'g'),
            _MacroRow(label: 'Grassi', value: totalFat / n, unit: 'g'),
          ],
        ),
      ),
    );
  }
}

class _WeightCard extends StatelessWidget {
  const _WeightCard({
    required this.controller,
    required this.saving,
    required this.onSave,
    required this.latest,
  });

  final TextEditingController controller;
  final bool saving;
  final VoidCallback onSave;
  final Map<String, dynamic>? latest;

  @override
  Widget build(BuildContext context) {
    final latestText = latest == null ? 'Nessun peso registrato' : '${latest!['kg']} kg il ${latest!['day']}';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Peso', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(latestText, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
            Row(
              children: [
                SizedBox(
                  width: 120,
                  child: TextField(
                    controller: controller,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Peso (kg)'),
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  onPressed: saving ? null : onSave,
                  child: saving
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Salva'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MacroRow extends StatelessWidget {
  const _MacroRow({required this.label, required this.value, required this.unit});
  final String label;
  final double value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text('${value.toStringAsFixed(0)} $unit', style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
