import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/audit/claims.dart';
import 'package:food_scanner/audit/label_audit.dart';
import 'package:food_scanner/ingredients/analysis.dart';
import 'package:food_scanner/nutrition/nutrient.dart';
import 'package:food_scanner/nutrition/validation.dart';

import '../nutrition/test_helpers.dart';

AuditReport audit(
  Map<Nutrient, double> values, {
  List<Claim> claims = const [],
  String? ingredients,
  Basis basis = Basis.per100g,
}) {
  final f = facts(values, basis: basis);
  return auditLabel(
    facts: f,
    issues: validate(f),
    claims: claims,
    ingredients: ingredients == null ? null : analyzeIngredients(ingredients),
  );
}

List<String> ids(AuditReport r, AuditKind k) => [
  for (final i in r.items)
    if (i.kind == k) i.id,
];

void main() {
  group('claims from text', () {
    test('common wordings, longest first', () {
      expect(claimsFromText('HIGH PROTEIN · 0g Trans Fat · No Added Sugar'), [
        Claim.noAddedSugar,
        Claim.transFatFree,
        Claim.highProtein,
      ]);
      expect(claimsFromText('Trans fat free'), [Claim.transFatFree]);
      expect(claimsFromText('Low fat.'), [Claim.lowFat]);
      expect(claimsFromText('Rich in fibre and a source of protein'), [
        Claim.sourceOfProtein,
        Claim.highFibre,
      ]);
      expect(claimsFromText('Low fat, low sugar'), [
        Claim.lowSugar,
        Claim.lowFat,
      ]);
      expect(claimsFromText('Protein bar with almonds'), isEmpty);
    });

    test('Open Food Facts label tags', () {
      expect(
        claimsFromText(
          [
            'en:no-added-sugar',
            'en:vegetarian',
            'en:high-proteins',
          ].map(claimTextFromTag).join('\n'),
        ),
        [Claim.noAddedSugar, Claim.highProtein],
      );
      expect(claimTextFromTag('en:low-fat'), 'low fat');
    });
  });

  group('claims against the label', () {
    test('a "high protein" biscuit with 7 g protein fails; 12 g passes', () {
      final r = audit(biscuit, claims: [Claim.highProtein]);
      expect(ids(r, AuditKind.claimNotMet), ['high_protein']);
      expect(r.flags.single.detail, contains('7 g per 100 g'));
      expect(r.flags.single.detail, contains('at least 10 g'));
      final ok = audit(
        Map.of(biscuit)..[Nutrient.protein] = 12,
        claims: [Claim.highProtein],
      );
      expect(ids(ok, AuditKind.claimMet), ['high_protein']);
    });

    test('protein per 100 kcal counts as an alternative', () {
      // 4 g protein in 60 kcal = 6.7 g per 100 kcal ≥ 5.
      final r = audit(
        {Nutrient.energyKcal: 60, Nutrient.protein: 4},
        claims: [Claim.highProtein],
      );
      expect(ids(r, AuditKind.claimMet), ['high_protein']);
    });

    test('drinks use the per 100 ml limits', () {
      final r = audit(
        {Nutrient.energyKcal: 30, Nutrient.sugars: 3},
        claims: [Claim.lowSugar],
        basis: Basis.per100ml,
      );
      expect(ids(r, AuditKind.claimNotMet), ['low_sugar']);
      expect(r.flags.single.detail, contains('at most 2.5 g per 100 ml'));
    });

    test('trans fat free means below 0.2 g', () {
      expect(
        ids(
          audit({Nutrient.transFat: 0.2}, claims: [Claim.transFatFree]),
          AuditKind.claimNotMet,
        ),
        ['trans_fat_free'],
      );
      expect(
        ids(
          audit({Nutrient.transFat: 0.1}, claims: [Claim.transFatFree]),
          AuditKind.claimMet,
        ),
        ['trans_fat_free'],
      );
    });

    test('no added sugar vs the ingredients', () {
      final r = audit(
        biscuit,
        claims: [Claim.noAddedSugar],
        ingredients: 'Oats (60%), dates, jaggery, almonds',
      );
      expect(ids(r, AuditKind.claimNotMet), ['no_added_sugar']);
      expect(r.flags.single.detail, contains('Jaggery'));
      final ok = audit(
        {Nutrient.sugars: 20},
        claims: [Claim.noAddedSugar],
        ingredients: 'Oats, dates, almonds',
      );
      expect(ids(ok, AuditKind.claimMet), ['no_added_sugar']);
    });

    test('missing values: can\'t check, not a flag', () {
      final r = audit({Nutrient.energyKcal: 400}, claims: [Claim.highFibre]);
      expect(ids(r, AuditKind.cantCheck), ['high_fibre']);
      expect(r.clean, isTrue);
    });
  });

  group('consistency', () {
    test('energy that doesn\'t add up is flagged', () {
      // The reviewer's example: 60 g carbs, 10 g protein, 20 g fat → 460.
      final r = audit({
        Nutrient.energyKcal: 350,
        Nutrient.carbohydrates: 60,
        Nutrient.protein: 10,
        Nutrient.fat: 20,
      });
      expect(ids(r, AuditKind.inconsistent), ['energy_mismatch']);
      expect(r.flags.single.title, 'Energy doesn\'t add up');
    });

    test('a consistent label is clean and counts its checks', () {
      final r = audit(biscuit);
      expect(r.clean, isTrue);
      expect(r.checks, 5);
    });
  });
}
