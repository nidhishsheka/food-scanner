import 'package:material_ui/material_ui.dart';
import '../health/plan.dart';
import '../nutrition/nutrient.dart';

/// Record known totals for home cooking or earlier meals without creating
/// a fake product in the shared product database.
Future<Meal?> enterTotals(BuildContext context, Plan plan) {
  final fields = <Nutrient, String>{
    for (final rule in plan.rules) rule.nutrient: '',
  };
  bool snack = false;
  String label = '';
  String? error;
  return showDialog<Meal>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) => AlertDialog(
        title: const Text('Add a meal'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Enter totals for the whole portion. A blank stays unknown and can prevent a ceiling.',
              ),
              TextField(
                decoration: const InputDecoration(labelText: 'Meal or drink'),
                onChanged: (v) => label = v,
              ),
              for (final n in fields.keys)
                TextField(
                  key: ValueKey(n),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: '${n.label} (${n.unit})',
                  ),
                  onChanged: (v) => fields[n] = v.trim(),
                ),
              CheckboxListTile(
                title: const Text('Snack'),
                value: snack,
                onChanged: (v) => update(() => snack = v!),
              ),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final totals = <Nutrient, double>{};
              for (final entry in fields.entries) {
                if (entry.value.isEmpty) continue;
                final value = double.tryParse(entry.value);
                if (value == null || !value.isFinite || value < 0) {
                  update(() => error = 'Check ${entry.key.label}.');
                  return;
                }
                totals[entry.key] = value;
              }
              if (totals.isEmpty || label.trim().isEmpty) {
                update(() => error = 'Enter a name and at least one amount.');
                return;
              }
              Navigator.pop(
                ctx,
                Meal(DateTime.now(), label.trim(), totals, snack: snack),
              );
            },
            child: const Text('Log meal'),
          ),
        ],
      ),
    ),
  );
}
