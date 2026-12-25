// Parses Open Food Facts API v2 product responses into Observations.
// Pure Dart; docs/DATA_VALIDATION.md §7.

import 'dart:convert';

import '../audit/claims.dart';
import '../nutrition/category.dart';
import '../nutrition/nutrient.dart';
import '../nutrition/nutrition_facts.dart';
import 'observation.dart';

/// Fields requested from the API. Keep in sync with what is parsed here.
const offFields = [
  'code',
  'product_name',
  'product_name_en',
  'generic_name',
  'brands',
  'categories_tags',
  'nutriments',
  'nutrition_data_per',
  'serving_size',
  'serving_quantity',
  'serving_quantity_unit',
  'product_quantity_unit',
  'ingredients_text',
  'ingredients_text_en',
  'ingredients_non_nutritive_sweeteners_n',
  'nutriscore',
  'image_front_url',
  'product_quantity',
  'additives_tags',
  'allergens_tags',
  'traces_tags',
  'labels_tags',
];

sealed class OffParseResult {
  const OffParseResult();
}

class OffFound extends OffParseResult {
  const OffFound(this.observation);
  final Observation observation;
}

class OffNotFound extends OffParseResult {
  const OffNotFound();
}

/// OFF nutrient key → our nutrient and the unit OFF stores it in.
const _nutrientKeys = <String, (Nutrient, String)>{
  'energy-kj': (Nutrient.energyKj, 'kJ'),
  'energy-kcal': (Nutrient.energyKcal, 'kcal'),
  'fat': (Nutrient.fat, 'g'),
  'saturated-fat': (Nutrient.saturatedFat, 'g'),
  'trans-fat': (Nutrient.transFat, 'g'),
  'carbohydrates': (Nutrient.carbohydrates, 'g'),
  'sugars': (Nutrient.sugars, 'g'),
  'added-sugars': (Nutrient.addedSugars, 'g'),
  'fiber': (Nutrient.fibre, 'g'),
  'proteins': (Nutrient.protein, 'g'),
  'salt': (Nutrient.salt, 'g'),
  'sodium': (Nutrient.sodium, 'g'),
};

double? _num(Object? v) => switch (v) {
  final num n => n.toDouble(),
  final String s => double.tryParse(s.trim().replaceAll(',', '.')),
  _ => null,
};

String? _text(Object? v) {
  if (v is! String) return null;
  final t = v.trim();
  return t.isEmpty ? null : t;
}

OffParseResult parseOffResponse(
  Map<String, dynamic> json, {
  required DateTime fetchedAt,
}) {
  final product = json['product'];
  if (json['status'] != 1 || product is! Map<String, dynamic>) {
    return const OffNotFound();
  }
  return OffFound(
    parseOffProduct(
      product,
      code: json['code']?.toString(),
      fetchedAt: fetchedAt,
      rawJson: jsonEncode(json),
    ),
  );
}

Observation parseOffProduct(
  Map<String, dynamic> p, {
  required DateTime fetchedAt,
  String? code,
  String? rawJson,
}) {
  final tags = [
    for (final t in (p['categories_tags'] as List?) ?? const [])
      if (t is String) t,
  ];

  final category = tags.isEmpty ? null : classifyOffTags(tags).category;
  final liquid =
      p['product_quantity_unit'] == 'ml' ||
      p['serving_quantity_unit'] == 'ml' ||
      (category?.isBeverage ?? false);
  final basis = liquid ? Basis.per100ml : Basis.per100g;

  final nutriments = (p['nutriments'] as Map?)?.cast<String, Object?>() ?? {};
  final nutrients = <RawNutrient>[];

  for (final entry in _nutrientKeys.entries) {
    final key = entry.key;
    final (nutrient, unit) = entry.value;
    var per100 = _num(nutriments['${key}_100g']);
    // OFF's generic "energy" is in kJ.
    if (per100 == null && key == 'energy-kj') {
      per100 = _num(nutriments['energy_100g']);
    }
    if (per100 != null) {
      nutrients.add(
        RawNutrient(
          nutrient: nutrient,
          value: per100,
          unit: unit,
          per: basis,
          source: ValueSource.off,
        ),
      );
      continue;
    }
    final perServing = _num(nutriments['${key}_serving']);
    if (perServing != null) {
      nutrients.add(
        RawNutrient(
          nutrient: nutrient,
          value: perServing,
          unit: unit,
          per: Basis.perServing,
          source: ValueSource.off,
        ),
      );
    }
  }

  List<String> tagList(String key) => [
    for (final t in (p[key] as List?) ?? const [])
      if (t is String) t,
  ];
  final packUnit = _text(p['product_quantity_unit'])?.toLowerCase();

  final name =
      _text(p['product_name']) ??
      _text(p['product_name_en']) ??
      _text(p['generic_name']);
  final brand = _text(p['brands'])?.split(',').first.trim();

  return Observation(
    source: ValueSource.off,
    observedAt: fetchedAt,
    barcode: code ?? _text(p['code']),
    productName: name,
    brand: brand,
    categoriesTags: tags,
    basis: basis,
    nutrients: nutrients,
    servingSize: _num(p['serving_quantity']),
    servingUnit: _text(p['serving_quantity_unit']) ?? 'g',
    fvlPercent: _fvl(p, nutriments),
    nonNutritiveSweeteners: _num(
      p['ingredients_non_nutritive_sweeteners_n'],
    )?.toInt(),
    ingredientsText:
        _text(p['ingredients_text']) ?? _text(p['ingredients_text_en']),
    imageUrl: _text(p['image_front_url']),
    packSize: _num(p['product_quantity']),
    packUnit: packUnit == 'ml' ? 'ml' : (packUnit == null ? null : 'g'),
    offAdditiveTags: tagList('additives_tags'),
    offAllergenTags: tagList('allergens_tags'),
    offTraceTags: tagList('traces_tags'),
    claims: [
      for (final c in claimsFromText(
        tagList('labels_tags').map(claimTextFromTag).join('\n'),
      ))
        c.id,
    ],
    rawJson: rawJson,
  );
}

/// Prefers OFF's own Nutri-Score 2023 input (which includes estimates from
/// category), then the estimate from ingredients.
double? _fvl(Map<String, dynamic> p, Map<String, Object?> nutriments) {
  try {
    final positive =
        (((p['nutriscore'] as Map?)?['2023'] as Map?)?['data']
                as Map?)?['components']
            as Map?;
    for (final c in (positive?['positive'] as List?) ?? const []) {
      if (c is Map && c['id'] == 'fruits_vegetables_legumes') {
        final v = _num(c['value']);
        if (v != null) return v;
      }
    }
  } on TypeError {
    // Unexpected shape; fall through to the estimate.
  }
  return _num(
    nutriments['fruits-vegetables-legumes-estimate-from-ingredients_100g'],
  );
}
