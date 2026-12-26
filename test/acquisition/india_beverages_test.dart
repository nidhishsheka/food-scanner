// Published values transcribed from Coca-Cola India, 26 Dec 2026.
// Synthetic line positions exercise parsing, not camera recognition.
// https://www.coca-cola.com/in/en/brands/coca-cola/products-coca-cola
// https://www.coca-cola.com/in/en/brands/coca-cola/products-coca-cola-zero-sugar
// https://www.coca-cola.com/in/en/brands/sprite/products
import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/acquisition/label_entry.dart';
import 'package:food_scanner/acquisition/label_parser.dart';
import 'package:food_scanner/audit/claims.dart';
import 'package:food_scanner/audit/label_audit.dart';
import 'package:food_scanner/nutrition/normalize.dart';
import 'package:food_scanner/nutrition/nutrient.dart';
import 'label_parser_test.dart' show table;

void main() {
  for (final (name, energy, carb, sugar, sodium) in [
    ('Coca-Cola', 44, 10.9, 10.6, 8.5),
    ('Coca-Cola Zero Sugar', 0, 0.0, 0.0, 7.5),
    ('Sprite', 49, 12.2, 11.7, 10.1),
    ('Sprite Zero Sugar', 0, 0.0, 0.0, 7.8),
  ]) {
    test('India panel transcription · $name', () {
      final e = parseNutritionLabel(
        table([
          ['Nutritional Information', 'Per 100 ml'],
          ['Energy (kcal)', '$energy'],
          ['Carbohydrate (g)', '$carb'],
          ['Total Sugars (g)', '$sugar'],
          ['Added Sugars (g)', '$sugar'],
          ['Protein (g)', '0'],
          ['Total Fat (g)', '0'],
          ['Sodium (mg)', '$sodium'],
        ]),
      )!;
      final c = confirmLabel(
        LabelDraft.fromExtraction(e).copyWith(productName: name),
        now: DateTime(2026, 12, 26),
        extraction: e,
      );
      final f = normalize(c.observation.toNutritionInput());
      expect(f.basis, Basis.per100ml);
      expect(f[Nutrient.sugars], sugar);
      expect(f[Nutrient.addedSugars], sugar);
      expect(f[Nutrient.sodium], sodium);
      expect(f[Nutrient.energyKcal], energy);
      final audit = auditLabel(facts: f, claims: claimsFromText(name));
      if (sugar == 0) {
        expect(audit.items.single.kind, AuditKind.claimMet);
      } else {
        expect(audit.items, isEmpty);
      }
    });
  }
}
