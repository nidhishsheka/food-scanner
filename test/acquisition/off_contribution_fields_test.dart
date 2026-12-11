import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/acquisition/label_entry.dart';
import 'package:food_scanner/acquisition/off_contribution_fields.dart';
import 'package:food_scanner/nutrition/nutrient.dart';

void main() {
  final label = confirmLabel(
    const LabelDraft(
      productName: 'Local cream biscuits',
      brand: 'Udupi Bakes',
      barcode: '8901234567890',
      servingSize: 30,
      packSize: 120,
      ingredientsText: 'Maida, sugar, palm oil',
      values: {
        LabelField.energy: 480,
        LabelField.sugars: 25.5,
        LabelField.saltOrSodium: 350,
      },
    ),
    now: DateTime.utc(2026, 12, 5, 12),
  ).observation;

  test('sends exactly what the user confirmed', () {
    final f = contributionFields(label, appVersion: '0.5.0');
    expect(f['code'], '8901234567890');
    expect(f['product_name'], 'Local cream biscuits');
    expect(f['brands'], 'Udupi Bakes');
    expect(f['quantity'], '120 g');
    expect(f['serving_size'], '30 g');
    expect(f['nutrition_data_per'], '100g');
    expect(f['nutriment_energy-kcal'], '480');
    expect(f['nutriment_energy-kcal_unit'], 'kcal');
    expect(f['nutriment_sugars'], '25.5');
    expect(f['nutriment_sodium'], '350');
    expect(f['nutriment_sodium_unit'], 'mg');
    // Derived values (salt, kJ) are not sent.
    expect(f.containsKey('nutriment_salt'), isFalse);
    expect(f.containsKey('nutriment_energy-kj'), isFalse);
    expect(f['ingredients_text_en'], 'Maida, sugar, palm oil');
    expect(f['add_countries'], 'India');
    expect(f['app_name'], 'FoodScanner');
    expect(f.containsKey('password'), isFalse);
  });

  test('per serving labels', () {
    final perServing = confirmLabel(
      const LabelDraft(
        productName: 'X',
        barcode: '8901234567890',
        per: Basis.perServing,
        servingSize: 30,
        values: {LabelField.sugars: 9},
      ),
      now: DateTime.utc(2026),
    ).observation;
    expect(
      contributionFields(perServing, appVersion: '1')['nutrition_data_per'],
      'serving',
    );
  });

  test('only user labels with a barcode can be shared', () {
    expect(canContribute(label), isTrue);
    final noBarcode = confirmLabel(
      const LabelDraft(productName: 'X', values: {LabelField.sugars: 9}),
      now: DateTime.utc(2026),
    ).observation;
    expect(canContribute(noBarcode), isFalse);
  });
}
