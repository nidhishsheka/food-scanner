import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import '../data/product_repository.dart';
import '../data/plan_store.dart';
import '../health/plan.dart';
import '../ingredients/allergens.dart';
import '../nutrition/explain.dart' show formatNumber;
import '../nutrition/nutrient.dart';
import 'manual_meal.dart';
import 'services.dart';

class PlanButton extends StatelessWidget {
  const PlanButton({super.key, this.product});
  final SavedProduct? product;
  @override
  Widget build(BuildContext context) {
    if (Services.of(context).planStore == null) return const SizedBox.shrink();
    return Card(
      child: ListTile(
        leading: const Icon(Icons.tune),
        title: const Text('Food for me'),
        subtitle: Text(
          product == null
              ? 'My plan and food diary'
              : 'Check a portion against my plan',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => PlanScreen(product: product)),
        ),
      ),
    );
  }
}

class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key, this.product});
  final SavedProduct? product;
  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  Plan? data;
  Plan get plan => data!;
  bool busy = false, failed = false;
  Nutrient nutrient = Nutrient.sodium;
  Scope scope = Scope.daily;
  final amount = TextEditingController();
  final profile = TextEditingController();
  final avoid = TextEditingController();
  @override
  void dispose() {
    amount.dispose();
    profile.dispose();
    avoid.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) load();
    });
  }

  Future<void> load() async {
    final s = Services.of(context);
    try {
      final p = await s.planStore!.load();
      if (!mounted) return;
      profile.text = p.profile;
      avoid.text = p.avoid;
      setState(() {
        data = p;
        failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  void notice(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> change(void Function(Plan) edit, {bool erase = false}) async {
    if (busy) return;
    final store = Services.of(context).planStore!;
    final next = erase
        ? Plan()
        : Plan.read(jsonDecode(jsonEncode(plan)) as Map<String, dynamic>);
    edit(next);
    setState(() => busy = true);
    try {
      if (erase) {
        await store.erase();
      } else {
        await store.save(next);
      }
      if (!mounted) return;
      setState(() {
        data = next;
        if (erase) {
          profile.clear();
          avoid.clear();
          amount.clear();
        }
      });
      notice(
        erase
            ? 'Private data deleted'
            : store is SessionPlanStore
            ? 'Saved for this session'
            : 'Saved on this device',
      );
    } catch (_) {
      if (mounted) notice('Could not save. Your previous plan is unchanged.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> erase() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete all private data?'),
        content: const Text(
          'Erases your plan, lab history and food diary. Product scans remain.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) await change((_) {}, erase: true);
  }

  Widget heading(String s) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(s, style: Theme.of(context).textTheme.titleMedium),
  );
  Widget remove(String text, VoidCallback action) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(text),
    trailing: IconButton(
      tooltip: 'Remove',
      icon: const Icon(Icons.close),
      onPressed: action,
    ),
  );
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Food for me')),
      body: failed
          ? Center(
              child: TextButton(
                onPressed: load,
                child: const Text('Could not read private data. Retry'),
              ),
            )
          : data == null
          ? const Center(child: CircularProgressIndicator())
          : PopScope(
              canPop: !busy,
              child: AbsorbPointer(
                absorbing: busy,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (busy) const LinearProgressIndicator(),
                    if (Services.of(context).planStore is SessionPlanStore)
                      const Text(
                        'Preview · data disappears on reload. Use sample data only.',
                      ),
                    const Text(
                      'Private on this device · Check against your clinician’s plan. Lab readings are for reference only. No diagnosis or guarantee of safety.',
                    ),
                    heading('My plan'),
                    for (final r in plan.rules) ...[
                      remove(
                        r.toString(),
                        () => change((p) => p.removeRule(r)),
                      ),
                    ],
                    DropdownButton<Nutrient>(
                      isExpanded: true,
                      value: nutrient,
                      items: [
                        for (final n in Nutrient.values)
                          DropdownMenuItem(
                            value: n,
                            child: Text('${n.label} (${n.unit})'),
                          ),
                      ],
                      onChanged: (n) => setState(() => nutrient = n!),
                    ),
                    DropdownButton<Scope>(
                      isExpanded: true,
                      value: scope,
                      items: [
                        for (final s in Scope.values)
                          DropdownMenuItem(
                            value: s,
                            child: Text(Rule(nutrient, s, 1).label),
                          ),
                      ],
                      onChanged: (s) => setState(() => scope = s!),
                    ),
                    TextField(
                      controller: amount,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Confirmed amount (${nutrient.unit})',
                      ),
                    ),
                    FilledButton.tonal(
                      onPressed: () {
                        final r = Rule(
                          nutrient,
                          scope,
                          double.tryParse(amount.text) ?? 0,
                        );
                        final error = plan.conflict(r);
                        if (error != null) {
                          notice(error);
                          return;
                        }
                        change((p) => p.rules.add(r));
                        amount.clear();
                      },
                      child: const Text('Add confirmed rule'),
                    ),
                    heading('Allergies and exclusions'),
                    const Text(
                      'Always check the pack. Keyword matching may miss allergens, synonyms or traces.',
                    ),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final a in Allergen.values)
                          FilterChip(
                            label: Text(a.label),
                            selected: plan.allergies.contains(a.name),
                            onSelected: (on) => change((p) {
                              if (on) {
                                p.allergies.add(a.name);
                              } else {
                                p.allergies.remove(a.name);
                              }
                            }),
                          ),
                      ],
                    ),
                    TextField(
                      controller: avoid,
                      decoration: const InputDecoration(
                        labelText: 'Avoid ingredients, comma separated',
                      ),
                    ),
                    TextField(
                      controller: profile,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Profile notes · reference only',
                        hintText:
                            'Age, height, weight, activity, goals, conditions',
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () => change((p) {
                        p.profile = profile.text;
                        p.avoid = avoid.text.trim();
                        avoid.text = p.avoid;
                      }),
                      child: const Text('Save profile and exclusions'),
                    ),
                    heading('Food diary'),
                    if (plan.rules.isNotEmpty)
                      OutlinedButton(
                        onPressed: () async {
                          final meal = await enterTotals(context, plan);
                          if (meal != null && mounted) {
                            await change((p) => p.meals.add(meal));
                          }
                        },
                        child: const Text('Log a meal or earlier intake'),
                      ),
                    const Text(
                      'Open a product to log it. Include earlier meals and drinks.',
                    ),
                    for (final m in plan.meals.reversed)
                      remove(
                        '${dayKey(m.time)} · ${m.name}\n${m.values.entries.map((e) => "${e.key.label} ${formatNumber(e.value)} ${e.key.unit}").join(" · ")}',
                        () => change(
                          (p) => p.meals.removeAt(plan.meals.indexOf(m)),
                        ),
                      ),
                    TextButton(
                      onPressed: erase,
                      child: const Text('Delete all private data'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
