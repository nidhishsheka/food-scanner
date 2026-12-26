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
