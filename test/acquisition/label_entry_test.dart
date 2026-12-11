import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/acquisition/label_entry.dart';
import 'package:food_scanner/nutrition/category.dart';
import 'package:food_scanner/nutrition/grading.dart';
import 'package:food_scanner/nutrition/normalize.dart';
import 'package:food_scanner/nutrition/nutriscore_2023.dart';
import 'package:food_scanner/nutrition/nutrient.dart';
import 'package:food_scanner/nutrition/nutrition_facts.dart';

final now = DateTime.utc(2026, 12, 5, 12);

/// A typical Indian biscuit label, per 100 g, sodium in mg.
const biscuitValues = {
  LabelField.energy: 480.0,
  LabelField.protein: 7.0,
  LabelField.carbohydrates: 70.0,
  LabelField.sugars: 25.0,
  LabelField.addedSugars: 22.0,
  LabelField.fat: 19.0,
  LabelField.saturatedFat: 9.0,
  LabelField.fibre: 2.0,
  LabelField.saltOrSodium: 350.0,
};

RawNutrient raw(ConfirmedLabel c, Nutrient n) =>
    c.observation.nutrients.firstWhere((x) => x.nutrient == n);

void main() {
  group('LabelDraft', () {
    test('needs a name, a value, and a serving size when per serving', () {
      expect(const LabelDraft().canSave, isFalse);
      expect(
        const LabelDraft(productName: 'X').blockingProblems,
        contains('Enter at least one value from the label.'),
      );
      expect(
        const LabelDraft(
          productName: 'X',
          values: {LabelField.sugars: 9},
        ).canSave,
        isTrue,
      );
      const perServing = LabelDraft(
        productName: 'X',
        per: Basis.perServing,
        values: {LabelField.sugars: 9},
      );
      expect(perServing.canSave, isFalse);
      expect(perServing.copyWith(servingSize: () => 30).canSave, isTrue);
    });

    test('liquid when per 100 ml or a serving in ml', () {
      expect(const LabelDraft(per: Basis.per100ml).isLiquid, isTrue);
      expect(
        const LabelDraft(per: Basis.perServing, servingUnit: 'ml').isLiquid,
        isTrue,
      );
      expect(const LabelDraft().isLiquid, isFalse);
    });
  });

  group('manual entry', () {
    test('becomes a verified, manual observation that grades correctly', () {
      final c = confirmLabel(
        const LabelDraft(
          productName: ' Cream biscuits ',
          brand: '',
          barcode: '8901234567890',
          values: biscuitValues,
        ),
        now: now,
      );
      final o = c.observation;
      expect(o.productName, 'Cream biscuits');
      expect(o.brand, isNull);
      expect(o.barcode, '8901234567890');
      expect(o.source, ValueSource.manual);
      expect(o.basis, Basis.per100g);
      expect(c.corrections, isEmpty);
      expect(
        o.nutrients.every((n) => n.source == ValueSource.manual && n.verified),
        isTrue,
      );
      expect(raw(c, Nutrient.sodium).unit, 'mg');
      expect(raw(c, Nutrient.energyKcal).value, 480);

      final r = gradeProduct(
        normalize(o.toNutritionInput()),
        const CategoryDecision(ScoringCategory.general, CategorySource.user),
      );
      expect(r.grade, Grade.e);
      expect(r.score, 24);
      expect(r.confidence, Confidence.high);
    });

    test('ingredients and pack size are kept', () {
      final c = confirmLabel(
        const LabelDraft(
          productName: 'X',
          values: {LabelField.sugars: 2},
          ingredientsText: '  Maida, sugar  ',
          packSize: 52,
        ),
        now: now,
      );
      expect(c.observation.ingredientsText, 'Maida, sugar');
      expect(c.observation.packSize, 52);
      expect(c.observation.packUnit, 'g');
      final empty = confirmLabel(
        const LabelDraft(productName: 'X', values: {LabelField.sugars: 2}),
        now: now,
      );
      expect(empty.observation.ingredientsText, isNull);
      expect(empty.observation.packUnit, isNull);
    });

    test('salt in g and energy in kJ', () {
      final c = confirmLabel(
        const LabelDraft(
          productName: 'X',
          energyUnit: EnergyUnit.kJ,
          saltMode: SaltMode.saltG,
          values: {LabelField.energy: 2000, LabelField.saltOrSodium: 1.2},
        ),
        now: now,
      );
      expect(raw(c, Nutrient.energyKj).value, 2000);
      expect(raw(c, Nutrient.salt).unit, 'g');
      final f = normalize(c.observation.toNutritionInput());
      expect(f[Nutrient.sodium], 480);
    });

    test('per serving values are converted using the serving size', () {
      final c = confirmLabel(
        const LabelDraft(
          productName: 'Juice',
          per: Basis.perServing,
          servingSize: 200,
          servingUnit: 'ml',
          values: {LabelField.sugars: 22, LabelField.energy: 90},
        ),
        now: now,
      );
      expect(c.observation.basis, Basis.per100ml);
      expect(raw(c, Nutrient.sugars).per, Basis.perServing);
      final f = normalize(c.observation.toNutritionInput());
      expect(f[Nutrient.sugars], 11);
      expect(f[Nutrient.energyKcal], 45);
      expect(f.isLiquid, isTrue);
    });
  });

  group('verifying an extraction', () {
    const extraction = LabelExtraction(
      extractor: ValueSource.ocrLocal,
      productName: 'Cream biscuit',
      servingSize: 30,
      values: {
        LabelField.energy: ExtractedValue(480, confidence: 0.95),
        LabelField.sugars: ExtractedValue(52, confidence: 0.4), // misread
        LabelField.protein: ExtractedValue(7, confidence: 0.9),
        LabelField.transFat: ExtractedValue(0.1, confidence: 0.5),
      },
    );

    test('pre-fills the draft', () {
      final d = LabelDraft.fromExtraction(extraction, barcode: '123');
      expect(d.productName, 'Cream biscuit');
      expect(d.values[LabelField.sugars], 52);
      expect(d.servingSize, 30);
      expect(d.barcode, '123');
    });

    test('unchanged values keep the extractor as source; edits are manual', () {
      final d = LabelDraft.fromExtraction(extraction).copyWith(
        values: {
          LabelField.energy: 480, // unchanged
          LabelField.sugars: 25, // corrected
          LabelField.protein: 7, // unchanged
          // trans fat removed
          LabelField.fibre: 2, // added
        },
      );
      final c = confirmLabel(d, now: now, extraction: extraction);

      final energy = raw(c, Nutrient.energyKcal);
      expect(energy.source, ValueSource.ocrLocal);
      expect(energy.verified, isTrue);
      expect(energy.confidence, 0.95);

      final sugars = raw(c, Nutrient.sugars);
      expect(sugars.source, ValueSource.manual);
      expect(sugars.verified, isTrue);
      expect(sugars.confidence, isNull);

      expect(raw(c, Nutrient.fibre).source, ValueSource.manual);
      expect(
        c.observation.nutrients.any((n) => n.nutrient == Nutrient.transFat),
        isFalse,
      );
      expect(c.observation.source, ValueSource.ocrLocal);
    });

    test('records exactly what the extractor got wrong', () {
      final d = LabelDraft.fromExtraction(extraction).copyWith(
        servingSize: () => 25,
        values: {
          LabelField.energy: 480,
          LabelField.sugars: 25,
          LabelField.protein: 7,
          LabelField.fibre: 2,
        },
      );
      final c = confirmLabel(d, now: now, extraction: extraction);
      final byField = {for (final x in c.corrections) x.field: x};

      expect(byField.keys.toSet(), {
        'serving_size',
        'sugars',
        'trans_fat',
        'fibre',
      });
      expect(byField['serving_size']!.extracted, '30 g');
      expect(byField['serving_size']!.corrected, '25 g');
      expect(byField['sugars']!.extracted, '52 g');
      expect(byField['sugars']!.corrected, '25 g');
      expect(byField['sugars']!.confidence, 0.4);
      expect(byField['trans_fat']!.corrected, isNull); // removed
      expect(byField['fibre']!.extracted, isNull); // missed
    });

    test('a unit change counts as a correction', () {
      const ex = LabelExtraction(
        extractor: ValueSource.ocrLocal,
        values: {LabelField.saltOrSodium: ExtractedValue(1.2)},
        saltMode: SaltMode.sodiumMg,
      );
      final d = LabelDraft.fromExtraction(
        ex,
      ).copyWith(saltMode: SaltMode.saltG);
      final c = confirmLabel(d, now: now, extraction: ex);
      expect(c.corrections.single.extracted, '1.2 mg');
      expect(c.corrections.single.corrected, '1.2 g');
      expect(raw(c, Nutrient.salt).source, ValueSource.manual);
    });

    test('a fully correct extraction has no corrections', () {
      final c = confirmLabel(
        LabelDraft.fromExtraction(extraction),
        now: now,
        extraction: extraction,
      );
      expect(c.corrections, isEmpty);
      expect(
        c.observation.nutrients.every((n) => n.source == ValueSource.ocrLocal),
        isTrue,
      );
    });
  });
}
