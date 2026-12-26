import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import '../app/personal_fit.dart';
import '../data/product_repository.dart';
import '../data/plan_store.dart';
import '../health/plan.dart';
import '../ingredients/allergens.dart';
import '../nutrition/explain.dart' show formatNumber;
import '../nutrition/nutrient.dart';
import 'document_review.dart';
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
              ? 'My plan, reports and food diary'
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
  bool busy = false, failed = false, checked = false, snack = false;
  String? confirmed;
  DateTime? snackStart;
  List<HistoryEntry> history = [];
  final checkedHistory = <int, CheckedFood>{};
  double size = 30, margin = 0;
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
      final h = widget.product == null
          ? <HistoryEntry>[]
          : await s.repository.history(limit: 500);
      if (!mounted) return;
      profile.text = p.profile;
      avoid.text = p.avoid;
      setState(() {
        data = p;
        history = h;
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
        checkedHistory.clear();
        data = next;
        confirmed = null;
        checked = false;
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

  Future<void> review(bool labs) async {
    if (avoid.text != plan.avoid) {
      notice('Save your exclusions before importing.');
      return;
    }
    final draft = Plan.read(
      jsonDecode(jsonEncode(plan)) as Map<String, dynamic>,
    );
    final save = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => DocumentReview(plan: draft, labs: labs),
      ),
    );
    if (save == true && mounted) {
      await change((p) {
        p.rules
          ..clear()
          ..addAll(draft.rules);
        p.labs
          ..clear()
          ..addAll(draft.labs);
        p.avoid = draft.avoid;
        avoid.text = p.avoid;
      });
    }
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
                    if (widget.product != null)
                      ...portion(CheckedFood(widget.product!, plan)),
                    heading('My plan'),
                    for (final r in plan.rules) ...[
                      remove(
                        r.toString(),
                        () => change((p) => p.removeRule(r)),
                      ),
                      if (plan.labs.isNotEmpty)
                        DropdownButton<String>(
                          isExpanded: true,
                          hint: const Text('Link a relevant report (optional)'),
                          value: plan.contextByRule[r.id],
                          items: [
                            const DropdownMenuItem(
                              value: '',
                              child: Text('Unlink report'),
                            ),
                            for (final lab in plan.labs.toSet())
                              DropdownMenuItem(
                                value: lab,
                                child: Text(
                                  lab.replaceAll('\n', ' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (lab) => change((p) {
                            if (lab == null || lab.isEmpty) {
                              p.contextByRule.remove(r.id);
                            } else {
                              p.contextByRule[r.id] = lab;
                            }
                          }),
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
                    OutlinedButton(
                      onPressed: () => review(false),
                      child: const Text('Read clinician instructions'),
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
                      onChanged: (_) => setState(() => checked = false),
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
                    heading('Lab history'),
                    OutlinedButton(
                      onPressed: () => review(true),
                      child: const Text('Add blood report'),
                    ),
                    for (final entry in plan.labs.reversed)
                      remove(entry, () => change((p) => p.removeLab(entry))),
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

  List<Widget> portion(CheckedFood food) {
    final now = DateTime.now();
    final complete = confirmed == dayKey(now);
    Fit check(CheckedFood f) => evaluate(
      plan,
      f.values,
      size,
      now,
      complete: complete,
      snack: snack,
      snackStart: snackStart,
      margin: margin,
      warnings: [
        ...f.warnings,
        if (avoid.text != plan.avoid) 'Save your edited exclusions first.',
        if (f.needsReview && !checked)
          'Review the actual pack for exclusions and traces.',
      ],
    );
    final fit = check(food);
    final options = swaps(food, plan, history, check, cache: checkedHistory);
    final unit = food.unit;
    String show(double? x) => x == null ? 'unknown' : formatNumber(x);
    return [
      heading(food.product.displayName),
      Text(
        'Selected portion · ${size.toInt()} $unit',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      Slider(
        min: 1,
        max: 500,
        divisions: 499,
        value: size,
        onChanged: (v) => setState(() => size = v.roundToDouble()),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: snack,
        title: const Text('Snack'),
        subtitle: const Text('Snack limits apply only when selected.'),
        onChanged: (v) => setState(() => snack = v),
      ),
      if (snack)
        TextButton(
          onPressed: () => setState(() => snackStart = DateTime.now()),
          child: Text(
            snackStart == null
                ? 'Start new snack · otherwise counts today’s snacks'
                : 'New snack started for this screen',
          ),
        ),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        value: complete,
        title: const Text('Today’s diary is complete so far'),
        onChanged: (v) => setState(
          () => confirmed = v == true ? dayKey(DateTime.now()) : null,
        ),
      ),
      if (food.needsReview)
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: checked,
          title: const Text('I checked the pack for all exclusions and traces'),
          onChanged: (v) => setState(() => checked = v!),
        ),
      Text(
        'Sensitivity test · upper-limit values +${(margin * 100).round()}% for this portion only',
      ),
      Slider(
        value: margin,
        min: 0,
        max: 0.5,
        divisions: 10,
        onChanged: (v) => setState(() => margin = v),
      ),
      const Text(
        'A hypothetical increase, not a measured error rate. Diary entries use label amounts.',
      ),
      Card(
        color: Theme.of(context).colorScheme.secondaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(fit.verdict, style: Theme.of(context).textTheme.titleMedium),
              for (final w in fit.blockers) Text(w),
              if (fit.blockers.isEmpty &&
                  fit.caps.isNotEmpty &&
                  fit.pressure.isFinite)
                Text(
                  'Largest share of a remaining limit: ${formatNumber(100 * fit.pressure)}%',
                ),
              if (fit.ceiling != null)
                Text(
                  'Whole-unit ceiling: ${fit.ceiling!.floor()} $unit · limited by ${fit.limiting.map((n) => n.label).join(", ")}. This uses the remaining budget, with no reserve for later meals.',
                ),
              if (fit.blockers.isEmpty && fit.ceiling == null)
                const Text('No finite ceiling from these rules.'),
            ],
          ),
        ),
      ),
      for (final b in fit.rows)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            [
              b.rule.toString(),
              if (plan.contextByRule.containsKey(b.rule.id))
                'Linked by you · ${plan.contextByRule[b.rule.id]}',
            ].join('\n'),
          ),
          subtitle: Text(
            'Used ${show(b.used)} · remaining ${show(b.remaining)} · portion ${show(b.portion)} ${b.rule.nutrient.unit}',
          ),
        ),
      FilledButton(
        onPressed: food.values.isEmpty || food.warnings.isNotEmpty
            ? null
            : () => change(
                (p) => p.meals.add(
                  Meal(
                    DateTime.now(),
                    '${food.product.displayName} · ${size.toInt()} $unit${snack ? " · snack" : ""}',
                    food.portion(size),
                    snack: snack,
                  ),
                ),
              ),
        child: const Text('Log actual intake'),
      ),
      heading('Other scans · same portion'),
      if (options.isEmpty)
        const Text(
          'No lower-use match. Needs a shared category, complete limits and no allergy or exclusion filters.',
        ),
      for (final pair in options)
        ListTile(
          title: Text(pair.$1.product.displayName),
          subtitle: Text(
            'Largest share of any remaining limit: ${formatNumber(pair.$2.pressure * 100)}% · ${pair.$2.verdict}',
          ),
        ),
    ];
  }
}
