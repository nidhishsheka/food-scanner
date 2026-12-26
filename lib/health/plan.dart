import 'dart:math';
import '../nutrition/nutrient.dart';

String dayKey(DateTime time) =>
    time.toLocal().toIso8601String().split('T').first;

enum Scope { daily, target, snack }

class Rule {
  const Rule(this.nutrient, this.scope, this.amount);
  final Nutrient nutrient;
  final Scope scope;
  final double amount;
  String get id => '${nutrient.id}:${scope.name}';
  String get label => switch (scope) {
    Scope.daily => 'Daily maximum',
    Scope.target => 'Daily target',
    Scope.snack => 'Snack maximum',
  };
  @override
  String toString() => '${nutrient.label} · $label $amount ${nutrient.unit}';
  Map<String, dynamic> toJson() => {'id': id, 'amount': amount};
  factory Rule.read(Map<String, dynamic> row) {
    final keys = (row['id'] as String).split(':');
    final amount = (row['amount'] as num).toDouble();
    if (!amount.isFinite || amount <= 0) throw const FormatException();
    return Rule(
      Nutrient.fromId(keys.first)!,
      Scope.values.byName(keys.last),
      amount,
    );
  }
}

typedef Amounts = Map<Nutrient, double>;

class Meal {
  Meal(this.time, this.name, this.values, {this.snack = false});
  final DateTime time;
  final String name;
  final Amounts values;
  final bool snack;
  Map<String, dynamic> toJson() => {
    'time': time.toIso8601String(),
    'name': name,
    'snack': snack,
    'values': {for (final e in values.entries) e.key.id: e.value},
  };
  factory Meal.read(Map<String, dynamic> row) =>
      Meal(DateTime.parse(row['time'] as String), row['name'] as String, {
        for (final e in (row['values'] as Map<String, dynamic>).entries)
          Nutrient.fromId(e.key)!: (e.value as num).toDouble(),
      }, snack: row['snack'] as bool);
}

class Plan {
  String profile = '';
  String avoid = '';
  final allergies = <String>{};
  final rules = <Rule>[];
  final meals = <Meal>[];
  final labs = <String>[];
  // Links supply context only. Calculation never consumes a lab result.
  final contextByRule = <String, String>{};
  void removeLab(String reading) {
    labs.remove(reading);
    contextByRule.removeWhere((_, value) => value == reading);
  }

  void removeRule(Rule rule) {
    rules.removeWhere((r) => r.id == rule.id);
    contextByRule.remove(rule.id);
  }

  Map<String, dynamic> toJson() => {
    'profile': profile,
    'avoid': avoid,
    'allergies': allergies.toList(),
    'rules': rules,
    'meals': meals,
    'labs': labs,
    'links': contextByRule,
  };
  Plan();
  factory Plan.read(Map<String, dynamic> row) => Plan()
    ..profile = row['profile'] as String
    ..avoid = row['avoid'] as String
    ..allergies.addAll((row['allergies'] as List<dynamic>).cast<String>())
    ..contextByRule.addAll(
      (row['links'] as Map<String, dynamic>? ?? {}).cast<String, String>(),
    )
    ..labs.addAll((row['labs'] as List<dynamic>).cast<String>())
    ..rules.addAll(
      (row['rules'] as List<dynamic>).cast<Map<String, dynamic>>().map(
        Rule.read,
      ),
    )
    ..meals.addAll(
      (row['meals'] as List<dynamic>).cast<Map<String, dynamic>>().map(
        Meal.read,
      ),
    );

  String? conflict(Rule r) {
    if (!r.amount.isFinite || r.amount <= 0) return 'Enter a positive amount.';
    for (final other in rules.where((x) => x.nutrient == r.nutrient)) {
      if (other.scope == r.scope) {
        return 'Remove the existing rule before replacing it.';
      }
      if ((other.scope == Scope.daily && other.amount < r.amount) ||
          (r.scope == Scope.daily && r.amount < other.amount)) {
        return 'Check this against the daily maximum with your clinician.';
      }
    }
    return null;
  }
}

class Budget {
  Budget(this.rule, this.used, this.portion);
  final Rule rule;
  final double? used, portion;
  double? get remaining => used == null ? null : max(0, rule.amount - used!);
  double? get share => remaining == null || portion == null
      ? null
      : portion == 0
      ? 0
      : remaining == 0
      ? double.infinity
      : portion! / remaining!;
}

class Fit {
  Fit(this.rows, this.blockers, this.ceiling, this.limiting);
  final List<Budget> rows;
  final List<String> blockers;
  final double? ceiling;
  final List<Nutrient> limiting;
  Iterable<Budget> get caps => rows.where((b) => b.rule.scope != Scope.target);
  double get pressure =>
      caps.fold<double>(0, (v, b) => max(v, b.share ?? double.infinity));
  String get verdict {
    if (blockers.isNotEmpty) return 'Check before choosing';
    if (caps.isEmpty) return 'Target progress only';
    if (pressure > 1) return 'Over a recorded limit';
    if (pressure >= 0.8) return 'Uses most of a remaining limit';
    return 'Within recorded limits';
  }
}

/// All entries in the selected snack count together. Targets never impose caps.
/// Margin is a user-specified sensitivity scenario, not a confidence interval.
Fit evaluate(
  Plan plan,
  Amounts per100,
  double size,
  DateTime now, {
  required bool complete,
  bool snack = false,
  DateTime? snackStart,
  double margin = 0,
  List<String> warnings = const [],
}) {
  if (!size.isFinite || size <= 0 || !margin.isFinite || margin < 0) {
    throw ArgumentError();
  }
  final blockers = [...warnings];
  final rows = <Budget>[];
  if (!complete) blockers.add('Confirm today’s diary is complete so far.');
  if (plan.rules.isEmpty) blockers.add('Add a confirmed dietary rule.');
  final today = plan.meals.where((m) => dayKey(m.time) == dayKey(now));
  final limits = <Nutrient, double>{};
  for (final r in plan.rules) {
    if (r.scope == Scope.snack && !snack) continue;
    final n = r.nutrient;
    double? used = complete ? 0 : null;
    for (final meal in today) {
      if (r.scope == Scope.snack &&
          (!meal.snack ||
              (snackStart != null && meal.time.isBefore(snackStart)))) {
        continue;
      }
      final v = meal.values[n];
      if (v == null || !v.isFinite || v < 0) {
        used = null;
        break;
      }
      if (used != null) used += v;
    }
    final value = per100[n];
    final valid = value != null && value.isFinite && value >= 0;
    final upper = valid
        ? value * (r.scope == Scope.target ? 1 : 1 + margin)
        : null;
    final b = Budget(r, used, upper == null ? null : upper * size / 100);
    rows.add(b);
    if (r.scope == Scope.target) continue;
    if (upper == null || used == null) {
      if (upper == null || complete) {
        blockers.add('Missing or unchecked ${n.label} in the label or diary.');
      }
      continue;
    }
    if (used > r.amount) {
      blockers.add('${n.label} already exceeds the recorded limit.');
    }
    if (upper > 0) {
      if (!(b.remaining! * 100 / upper).isFinite) {
        blockers.add('Check the recorded amounts.');
        continue;
      }
      limits[n] = min(limits[n] ?? double.infinity, b.remaining! * 100 / upper);
    }
  }
  if (rows.isEmpty && plan.rules.isNotEmpty) {
    blockers.add('Select Snack to apply your snack rules.');
  }
  final cap = limits.isEmpty || blockers.isNotEmpty
      ? null
      : limits.values.reduce(min);
  return Fit(rows, blockers, cap, [
    for (final e in limits.entries)
      if (e.value == cap) e.key,
  ]);
}
