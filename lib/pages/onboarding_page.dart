import 'package:flutter/material.dart';

import '../main.dart';
import '../state.dart';
import '../theme.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  int step = 0;
  bool _filled = false;

  // Step 1: dati personali.
  final ageCtrl = TextEditingController();
  final heightCtrl = TextEditingController();
  final weightCtrl = TextEditingController();
  String sex = 'm';

  // Step 2: attività.
  String activity = 'light';

  // Step 3: obiettivo.
  String goal = 'maintain';

  // Step 4: budget mensile.
  final budgetCtrl = TextEditingController(text: '200');

  // Step 5: riepilogo calcolato (modificabile).
  final kcalCtrl = TextEditingController();
  final proteinCtrl = TextEditingController();
  final carbsCtrl = TextEditingController();
  final fatCtrl = TextEditingController();
  final waterCtrl = TextEditingController();

  bool busy = false;
  String? error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_filled) return;
    _filled = true;
    final state = AppScope.of(context);
    // Tieni l'onboarding visibile durante il salvataggio (home case).
    if (state.needsOnboarding) state.onboardingActive = true;
    final p = state.profile;
    sex = p['sex'] == 'f' ? 'f' : 'm';
    ageCtrl.text = p['age'] == null ? '' : '${p['age']}';
    heightCtrl.text = p['heightCm'] == null ? '' : '${p['heightCm']}';
    weightCtrl.text = p['weightKg'] == null ? '' : '${p['weightKg']}';
    if (p['activity'] is String) activity = p['activity'] as String;
    if (p['goal'] is String) goal = p['goal'] as String;
    final t = state.target;
    kcalCtrl.text = t['kcal'] == null ? '' : '${t['kcal']}';
    proteinCtrl.text = t['protein'] == null ? '' : '${t['protein']}';
    carbsCtrl.text = t['carbs'] == null ? '' : '${t['carbs']}';
    fatCtrl.text = t['fat'] == null ? '' : '${t['fat']}';
    final water = state.water;
    waterCtrl.text = (water['goal_ml'] as num?)?.toString() ?? '';
    final b = (state.budget['budget'] as num?);
    if (b != null && b > 0) budgetCtrl.text = '${b}';
  }

  @override
  void dispose() {
    ageCtrl.dispose();
    heightCtrl.dispose();
    weightCtrl.dispose();
    budgetCtrl.dispose();
    kcalCtrl.dispose();
    proteinCtrl.dispose();
    carbsCtrl.dispose();
    fatCtrl.dispose();
    waterCtrl.dispose();
    super.dispose();
  }

  Future<void> _calculate() async {
    final state = AppScope.of(context);
    final age = int.tryParse(ageCtrl.text.trim());
    final height = double.tryParse(heightCtrl.text.trim().replaceAll(',', '.'));
    final weight = double.tryParse(weightCtrl.text.trim().replaceAll(',', '.'));
    if (age == null || height == null || weight == null) {
      setState(() => error = 'Compila età, altezza e peso.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await state.saveProfile(
        sex: sex,
        age: age,
        heightCm: height,
        weightKg: weight,
        activity: activity,
        goal: goal,
      );
      try {
        await state.refresh();
      } catch (_) {}
      // Acqua consigliata: ~35 ml per kg.
      final water = (weight * 35).round();
      final target = state.target;
      kcalCtrl.text = target['kcal'] == null ? '' : '${target['kcal']}';
      proteinCtrl.text = target['protein'] == null ? '' : '${target['protein']}';
      carbsCtrl.text = target['carbs'] == null ? '' : '${target['carbs']}';
      fatCtrl.text = target['fat'] == null ? '' : '${target['fat']}';
      waterCtrl.text = '$water';
      setState(() => step = 4);
    } catch (e) {
      setState(() => error = 'Errore: $e');
    } finally {
      setState(() => busy = false);
    }
  }

  Future<void> _finish() async {
    final state = AppScope.of(context);
    final kcal = double.tryParse(kcalCtrl.text.trim().replaceAll(',', '.')) ?? 0;
    final protein = double.tryParse(proteinCtrl.text.trim().replaceAll(',', '.')) ?? 0;
    final carbs = double.tryParse(carbsCtrl.text.trim().replaceAll(',', '.')) ?? 0;
    final fat = double.tryParse(fatCtrl.text.trim().replaceAll(',', '.')) ?? 0;
    final water = double.tryParse(waterCtrl.text.trim().replaceAll(',', '.')) ?? 2000;
    final budget = double.tryParse(budgetCtrl.text.trim().replaceAll(',', '.')) ?? 0;
    if (kcal <= 0) {
      setState(() => error = 'Inserisci le calorie.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await state.setTarget(kcal, protein, carbs, fat);
      await state.saveWaterSettings(water, 250, 500);
      if (budget > 0) {
        await state.setBudget(budget, 0);
      }
    } catch (e) {
      if (mounted) setState(() => error = 'Errore: $e');
    } finally {
      state.onboardingActive = false;
      if (mounted) {
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
        state.notifyListeners();
      }
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Benvenuto')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Passo ${step + 1} di 5',
                    style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 12),
                Expanded(child: _buildStep()),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(error!, style: const TextStyle(color: Colors.red)),
                  ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (step > 0 && step < 4)
                      TextButton(
                        onPressed: busy ? null : () => setState(() => step--),
                        child: const Text('Indietro'),
                      ),
                    const Spacer(),
                    FilledButton(
                      onPressed: busy ? null : _next,
                      child: busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(step == 4 ? 'Usa l\'app' : 'Avanti'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _next() {
    if (step == 0) {
      // validate personal data
      if (ageCtrl.text.trim().isEmpty ||
          heightCtrl.text.trim().isEmpty ||
          weightCtrl.text.trim().isEmpty) {
        setState(() => error = 'Compila tutti i campi.');
        return;
      }
      setState(() {
        error = null;
        step = 1;
      });
    } else if (step == 1) {
      setState(() {
        error = null;
        step = 2;
      });
    } else if (step == 2) {
      setState(() {
        error = null;
        step = 3;
      });
    } else if (step == 3) {
      _calculate();
    } else if (step == 4) {
      _finish();
    }
  }

  Widget _buildStep() {
    switch (step) {
      case 0:
        return _personalStep();
      case 1:
        return _activityStep();
      case 2:
        return _goalStep();
      case 3:
        return _budgetStep();
      case 4:
      default:
        return _resultStep();
    }
  }

  Widget _personalStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Dati personali', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'm', label: Text('Uomo')),
            ButtonSegment(value: 'f', label: Text('Donna')),
          ],
          selected: {sex},
          onSelectionChanged: (s) => setState(() => sex = s.first),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: ageCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Età (anni)'),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: heightCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Altezza (cm)'),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: weightCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Peso (kg)'),
        ),
      ],
    );
  }

  Widget _activityStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Livello di movimento', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: activity,
          items: const [
            DropdownMenuItem(value: 'sedentary', child: Text('Sedentario')),
            DropdownMenuItem(value: 'light', child: Text('Leggero')),
            DropdownMenuItem(value: 'medium', child: Text('Medio')),
            DropdownMenuItem(value: 'high', child: Text('Alto')),
          ],
          onChanged: (v) => setState(() => activity = v ?? 'light'),
        ),
      ],
    );
  }

  Widget _goalStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Obiettivo', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'lose', label: Text('Perdere peso')),
            ButtonSegment(value: 'maintain', label: Text('Mantenere')),
            ButtonSegment(value: 'gain', label: Text('Massa')),
          ],
          selected: {goal},
          onSelectionChanged: (s) => setState(() => goal = s.first),
        ),
      ],
    );
  }

  Widget _budgetStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Budget mensile per la spesa', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        TextField(
          controller: budgetCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Euro al mese'),
        ),
      ],
    );
  }

  Widget _confirmStep() {
    return const Center(child: CircularProgressIndicator());
  }

  Widget _resultStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Fabbisogno giornaliero calcolato',
            style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        const Text('Puoi modificarli se vuoi.'),
        const SizedBox(height: 12),
        TextField(controller: kcalCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Calorie (kcal)')),
        const SizedBox(height: 8),
        TextField(controller: proteinCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Proteine (g)')),
        const SizedBox(height: 8),
        TextField(controller: carbsCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Carboidrati (g)')),
        const SizedBox(height: 8),
        TextField(controller: fatCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Grassi (g)')),
        const SizedBox(height: 8),
        TextField(controller: waterCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Acqua (ml)')),
      ],
    );
  }
}
