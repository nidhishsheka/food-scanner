// The Indian Packaged Food Benchmark (IPFB): one record per product, with
// the label values the user checked against the pack, what the label
// reader saw, and (when known) what Open Food Facts says. Records are
// captured in the app (benchmark mode) and evaluated by
// scripts/evaluate_benchmark.dart. Pure Dart. dataset/README.md.

import '../nutrition/category.dart';
import '../nutrition/grading.dart';
import '../nutrition/normalize.dart';
import '../nutrition/nutrient.dart';
import '../nutrition/nutrition_facts.dart';
import 'label_entry.dart';
import 'label_evaluation.dart';
import 'label_parser.dart';
import 'observation.dart';
import 'ocr_text.dart';

const benchmarkFormat = 'ipfb-1';

/// Dataset columns (dataset/README.md) from normalised values: per 100 g
/// or ml, energy in kcal, sodium in mg.
Map<String, double> datasetValues(NutritionFacts f) => {
  'energy_kcal': ?f[Nutrient.energyKcal],
  'protein_g': ?f[Nutrient.protein],
  'carbohydrate_g': ?f[Nutrient.carbohydrates],
  'total_sugars_g': ?f[Nutrient.sugars],
  'added_sugars_g': ?f[Nutrient.addedSugars],
  'total_fat_g': ?f[Nutrient.fat],
  'saturated_fat_g': ?f[Nutrient.saturatedFat],
  'trans_fat_g': ?f[Nutrient.transFat],
  'fibre_g': ?f[Nutrient.fibre],
  'sodium_mg': ?f[Nutrient.sodium],
};

class BenchmarkRecord {
  const BenchmarkRecord({
    required this.id,
    required this.collectedAt,
    required this.appVersion,
    required this.name,
    required this.liquid,
    required this.truth,
    this.barcode,
    this.brand,
    this.category,
    this.categorySource,
    this.servingSize,
    this.servingUnit,
    this.packSize,
    this.ingredientsText,
    this.claims = const [],
    this.labelLines = const [],
    this.frontLines = const [],
    this.photos = const {},
    this.openFoodFacts,
    this.corrections = 0,
    this.readerVersion = labelParserVersion,
  });

  factory BenchmarkRecord.fromJson(Map<String, dynamic> j) {
    Map<String, double> values(Object? m) => {
      for (final e in ((m ?? const {}) as Map).entries)
        e.key as String: (e.value as num).toDouble(),
    };
    List<OcrLine> lines(Object? l) => [
      for (final x in (l ?? const []) as List)
        OcrLine.fromJson(x as Map<String, dynamic>),
    ];
    return BenchmarkRecord(
      id: j['id'] as String,
      collectedAt: DateTime.parse(j['collected_at'] as String),
      appVersion: j['app_version'] as String? ?? '',
      readerVersion: j['reader_version'] as String? ?? '',
      barcode: j['barcode'] as String?,
      name: j['name'] as String? ?? '',
      brand: j['brand'] as String?,
      category: j['category'] as String?,
      categorySource: j['category_source'] as String?,
      liquid: j['basis'] == 'per_100ml',
      truth: values(j['truth']),
      servingSize: (j['serving_size'] as num?)?.toDouble(),
      servingUnit: j['serving_unit'] as String?,
      packSize: (j['pack_size'] as num?)?.toDouble(),
      ingredientsText: j['ingredients_text'] as String?,
      claims: [for (final c in (j['claims'] ?? const []) as List) c as String],
      labelLines: lines(j['label_lines']),
      frontLines: lines(j['front_lines']),
      photos: {
        for (final e in ((j['photos'] ?? const {}) as Map).entries)
          e.key as String: e.value as String,
      },
      openFoodFacts: j['open_food_facts'] == null
          ? null
          : values(j['open_food_facts']),
      corrections: j['corrections'] as int? ?? 0,
    );
  }

  final String id;
  final DateTime collectedAt;
  final String appVersion;
  final String readerVersion;
  final String? barcode;
  final String name;
  final String? brand;

  /// [ScoringCategory.id] and where it came from (user, offTags, inferred…).
  final String? category;
  final String? categorySource;
  final bool liquid;

  /// Checked values in dataset columns (per 100, kcal, sodium mg).
  final Map<String, double> truth;
  final double? servingSize;
  final String? servingUnit;
  final double? packSize;
  final String? ingredientsText;
  final List<String> claims;

  /// What the label reader saw in the nutrition-table photo.
  final List<OcrLine> labelLines;

  /// Text from the front-of-pack photo, if one was taken.
  final List<OcrLine> frontLines;

  /// Photo file names by side: `nutrition`, `front`.
  final Map<String, String> photos;

  /// Open Food Facts values for the same barcode, in dataset columns.
  final Map<String, double>? openFoodFacts;

  /// How many values the user changed from what the reader read.
  final int corrections;

  Map<String, Object?> toJson() => {
    'format': benchmarkFormat,
    'id': id,
    'collected_at': collectedAt.toIso8601String(),
    'app_version': appVersion,
    'reader_version': readerVersion,
    'barcode': barcode,
    'name': name,
    'brand': brand,
    'category': category,
    'category_source': categorySource,
    'basis': liquid ? 'per_100ml' : 'per_100g',
    'truth': truth,
    'serving_size': servingSize,
    'serving_unit': servingUnit,
    'pack_size': packSize,
    'ingredients_text': ingredientsText,
    'claims': claims,
    'corrections': corrections,
    'photos': photos,
    'open_food_facts': openFoodFacts,
    'label_lines': [for (final l in labelLines) l.toJson()],
    'front_lines': [for (final l in frontLines) l.toJson()],
  };
}

/// Builds a record from a confirmed label.
BenchmarkRecord buildBenchmarkRecord({
  required String id,
  required Observation confirmed,
  required DateTime now,
  required String appVersion,
  List<OcrLine> labelLines = const [],
  List<OcrLine> frontLines = const [],
  Map<String, String> photos = const {},
  CategoryDecision? category,
  Observation? openFoodFacts,
  int corrections = 0,
}) {
  final facts = normalize(confirmed.toNutritionInput());
  return BenchmarkRecord(
    id: id,
    collectedAt: now,
    appVersion: appVersion,
    barcode: confirmed.barcode,
    name: confirmed.productName ?? '',
    brand: confirmed.brand,
    category: category?.category.id,
    categorySource: category?.source.name,
    liquid: facts.isLiquid,
    truth: datasetValues(facts),
    servingSize: confirmed.servingSize,
    servingUnit: confirmed.servingUnit,
    packSize: confirmed.packSize,
    ingredientsText: confirmed.ingredientsText,
    claims: confirmed.claims,
    labelLines: labelLines,
    frontLines: frontLines,
    photos: photos,
    openFoodFacts: openFoodFacts == null
        ? null
        : datasetValues(normalize(openFoodFacts.toNutritionInput())),
    corrections: corrections,
  );
}

/// One product to evaluate.
class BenchmarkCase {
  const BenchmarkCase({
    required this.id,
    required this.truth,
    required this.lines,
    this.category = ScoringCategory.general,
    this.liquid = false,
    this.openFoodFacts,
  });

  factory BenchmarkCase.fromRecord(BenchmarkRecord r) => BenchmarkCase(
    id: r.id,
    truth: _fields(r.truth),
    lines: r.labelLines,
    category:
        ScoringCategory.values.where((c) => c.id == r.category).firstOrNull ??
        ScoringCategory.general,
    liquid: r.liquid,
    openFoodFacts: r.openFoodFacts == null ? null : _fields(r.openFoodFacts!),
  );

  /// A row of dataset/test_dataset.csv with its recognised text.
  factory BenchmarkCase.fromCsv(Map<String, String> row, List<OcrLine> lines) =>
      BenchmarkCase(
        id: row['id'] ?? '',
        truth: truthFromRow(row),
        lines: lines,
        category:
            inferCategory(
              row['product_name'],
              liquid: row['basis'] == 'per_100ml',
            )?.category ??
            ScoringCategory.general,
        liquid: row['basis'] == 'per_100ml',
      );

  final String id;
  final Map<LabelField, double> truth;
  final List<OcrLine> lines;
  final ScoringCategory category;
  final bool liquid;
  final Map<LabelField, double>? openFoodFacts;
}

Map<LabelField, double> _fields(Map<String, double> columns) =>
    truthFromRow({for (final e in columns.entries) e.key: '${e.value}'});

const _nutrientOf = {
  LabelField.energy: (Nutrient.energyKcal, 'kcal'),
  LabelField.protein: (Nutrient.protein, 'g'),
  LabelField.carbohydrates: (Nutrient.carbohydrates, 'g'),
  LabelField.sugars: (Nutrient.sugars, 'g'),
  LabelField.addedSugars: (Nutrient.addedSugars, 'g'),
  LabelField.fat: (Nutrient.fat, 'g'),
  LabelField.saturatedFat: (Nutrient.saturatedFat, 'g'),
  LabelField.transFat: (Nutrient.transFat, 'g'),
  LabelField.fibre: (Nutrient.fibre, 'g'),
  LabelField.saltOrSodium: (Nutrient.sodium, 'mg'),
};

GradeResult _grade(
  Map<LabelField, double> values,
  ScoringCategory category,
  bool liquid,
) {
  final basis = liquid ? Basis.per100ml : Basis.per100g;
  return gradeProduct(
    normalize(
      NutritionInput(
        basis: basis,
        nutrients: [
          for (final e in values.entries)
            if (_nutrientOf[e.key] case (final n, final unit))
              RawNutrient(
                nutrient: n,
                value: e.value,
                unit: unit,
                per: basis,
                source: ValueSource.manual,
                verified: true,
              ),
        ],
      ),
    ),
    CategoryDecision(category, CategorySource.user),
  );
}

const _labelCheckCodes = {
  'energy_mismatch',
  'salt_sodium_mismatch',
  'sugars_exceed_carbs',
  'added_exceed_total_sugars',
  'saturated_exceed_fat',
  'trans_plus_saturated_exceed_fat',
  'macros_exceed_100',
  'over_100g',
  'energy_impossible',
  'negative_value',
};

class _Bin {
  _Bin(this.from, this.to);
  final double from;
  final double to;
  int read = 0;
  int right = 0;
}

class BenchmarkReport {
  final reader = EvaluationReport();

  /// |read − truth| ÷ truth, per field, for values read with a true value.
  final relativeErrors = {for (final f in LabelField.values) f: <double>[]};

  int gradesCompared = 0;
  int gradeSame = 0;
  int gradeWithinOne = 0;
  int readerGaveRange = 0;
  final scoreDifferences = <int>[];
  final gradeMisses = <String>[];

  final bins = [_Bin(0, 0.5), _Bin(0.5, 0.8), _Bin(0.8, 0.9), _Bin(0.9, 1.01)];

  /// Label check (validation on the reader's values) as a misread detector.
  int flaggedWithMistake = 0;
  int flaggedNoMistake = 0;
  int unflaggedWithMistake = 0;
  int unflaggedNoMistake = 0;

  int offProducts = 0;
  final offCompared = {for (final f in LabelField.values) f: 0};
  final offAgree = {for (final f in LabelField.values) f: 0};

  String toMarkdown({DateTime? generatedAt}) {
    String pct(int n, int d) =>
        d == 0 ? '–' : '${(n * 100 / d).toStringAsFixed(0)}%';
    double median(List<double> xs) {
      final s = [...xs]..sort();
      return s.isEmpty
          ? double.nan
          : s.length.isOdd
          ? s[s.length ~/ 2]
          : (s[s.length ~/ 2 - 1] + s[s.length ~/ 2]) / 2;
    }

    final r = reader;
    final b = StringBuffer()
      ..writeln('# Benchmark report')
      ..writeln()
      ..writeln(
        'Label reader `$labelParserVersion`'
        '${generatedAt == null ? '' : ' · generated ${generatedAt.toIso8601String().substring(0, 10)}'}',
      )
      ..writeln()
      ..writeln('Products with a label photo: **${r.products}**. ')
      ..writeln(
        'Fully correct labels: **${r.perfect}** (${pct(r.perfect, r.products)}). '
        'No table found: ${r.notRead.length}.',
      )
      ..writeln()
      ..writeln('## Values')
      ..writeln()
      ..writeln(
        '| Field | On label | Read | Right | Recall | Precision | Median error | Conf. right | Conf. wrong |',
      )
      ..writeln('|---|---|---|---|---|---|---|---|---|');
    for (final e in r.fields.entries) {
      final s = e.value;
      if (s.inTruth == 0 && s.read == 0) continue;
      final errs = relativeErrors[e.key]!;
      String conf(double sum, int n) =>
          n == 0 ? '–' : (sum / n).toStringAsFixed(2);
      b.writeln(
        '| ${e.key.label} | ${s.inTruth} | ${s.read} | ${s.correct} | '
        '${pct(s.correct, s.inTruth)} | ${pct(s.correct, s.read)} | '
        '${errs.isEmpty ? '–' : '${(median(errs) * 100).toStringAsFixed(1)}%'} | '
        '${conf(s.confidenceCorrect, s.correct)} | '
        '${conf(s.confidenceWrong, s.wrong)} |',
      );
    }
    b
      ..writeln()
      ..writeln(
        'Right = within 2% or 0.05 (label rounding). Median error is over '
        'values read where the label has one, right or wrong.',
      )
      ..writeln()
      ..writeln('## Confidence calibration')
      ..writeln()
      ..writeln('| Reader confidence | Values | Right |')
      ..writeln('|---|---|---|');
    for (final bin in bins) {
      b.writeln(
        '| ${bin.from.toStringAsFixed(1)}–${bin.to > 1 ? '1.0' : bin.to.toStringAsFixed(1)} '
        '| ${bin.read} | ${pct(bin.right, bin.read)} |',
      );
    }
    b
      ..writeln()
      ..writeln(
        'Values under 0.8 are highlighted on the check screen. A well '
        'calibrated reader is right about as often as its confidence says.',
      )
      ..writeln()
      ..writeln('## Grade from read values vs checked values')
      ..writeln()
      ..writeln(
        'Compared: $gradesCompared. Same grade: **${pct(gradeSame, gradesCompared)}**. '
        'Within one grade: ${pct(gradeWithinOne, gradesCompared)}. '
        'Reader values only gave a range or no grade: $readerGaveRange.',
      );
    if (scoreDifferences.isNotEmpty) {
      final mean =
          scoreDifferences.reduce((a, b) => a + b) / scoreDifferences.length;
      b.writeln(
        'Mean difference in score out of 100: ${mean.toStringAsFixed(1)}.',
      );
    }
    if (gradeMisses.isNotEmpty) {
      b
        ..writeln()
        ..writeln('Different grades: ${gradeMisses.join('; ')}.');
    }
    final flagged = flaggedWithMistake + flaggedNoMistake;
    final mistaken = flaggedWithMistake + unflaggedWithMistake;
    b
      ..writeln()
      ..writeln('## Label check as a misread detector')
      ..writeln()
      ..writeln(
        'On the values as read, before the user checked them: of '
        '$mistaken labels with a misread, the label check flagged '
        '**$flaggedWithMistake** (${pct(flaggedWithMistake, mistaken)}). '
        'It flagged $flaggedNoMistake fully correct labels '
        '(${pct(flaggedNoMistake, flagged)} of its flags).',
      )
      ..writeln()
      ..writeln('## Open Food Facts vs the pack')
      ..writeln()
      ..writeln('Products with Open Food Facts values: $offProducts.')
      ..writeln();
    if (offProducts > 0) {
      b
        ..writeln('| Field | Compared | Agree |')
        ..writeln('|---|---|---|');
      for (final f in LabelField.values) {
        final n = offCompared[f]!;
        if (n == 0) continue;
        b.writeln('| ${f.label} | $n | ${pct(offAgree[f]!, n)} |');
      }
    }
    if (r.mistakes.isNotEmpty) {
      b
        ..writeln()
        ..writeln('## Every misread')
        ..writeln()
        ..writeln('| Product | Field | Label | Read | Confidence |')
        ..writeln('|---|---|---|---|---|');
      for (final m in r.mistakes) {
        b.writeln(
          '| ${m.id} | ${m.field.label} | ${m.truth?.toStringAsFixed(2) ?? '–'} '
          '| ${m.read?.toStringAsFixed(2) ?? '–'} '
          '| ${m.confidence?.toStringAsFixed(2) ?? '–'} |',
        );
      }
    }
    return b.toString();
  }
}

/// Evaluates the label reader, the grade and the label check on [cases].
BenchmarkReport evaluateBenchmark(List<BenchmarkCase> cases) {
  final report = BenchmarkReport();
  for (final c in cases) {
    final off = c.openFoodFacts;
    if (off != null && off.isNotEmpty) {
      report.offProducts++;
      for (final f in LabelField.values) {
        final t = c.truth[f];
        final o = off[f];
        if (t == null || o == null) continue;
        report.offCompared[f] = report.offCompared[f]! + 1;
        if (closeEnough(o, t)) {
          report.offAgree[f] = report.offAgree[f]! + 1;
        }
      }
    }
    if (c.lines.isEmpty) continue;

    final before = report.reader.mistakes.length;
    final r = report.reader;
    r.products++;
    final extraction = parseNutritionLabel(c.lines);
    if (extraction == null) {
      r.notRead.add(c.id);
      for (final f in c.truth.keys) {
        r.fields[f]!.inTruth++;
      }
      continue;
    }
    final read = readValues(extraction);
    var allRight = true;
    for (final f in LabelField.values) {
      final t = c.truth[f];
      final rv = read[f];
      final s = r.fields[f]!;
      if (t != null) s.inTruth++;
      if (rv != null) {
        s.read++;
        final right = t != null && closeEnough(rv.$1, t);
        for (final bin in report.bins) {
          if (rv.$2 >= bin.from && rv.$2 < bin.to) {
            bin.read++;
            if (right) bin.right++;
          }
        }
        if (t != null && t.abs() > 0) {
          report.relativeErrors[f]!.add((rv.$1 - t).abs() / t.abs());
        }
      }
      if (t != null && rv != null && closeEnough(rv.$1, t)) {
        s.correct++;
        s.confidenceCorrect += rv.$2;
      } else if (t != null || rv != null) {
        if (rv != null) s.confidenceWrong += rv.$2;
        allRight = false;
        r.mistakes.add(Mistake(c.id, f, t, rv?.$1, rv?.$2));
      }
    }
    if (allRight) r.perfect++;
    final hadMistake = r.mistakes.length > before;

    final readValuesOnly = {for (final e in read.entries) e.key: e.value.$1};
    final fromReader = _grade(readValuesOnly, c.category, c.liquid);
    final fromTruth = _grade(c.truth, c.category, c.liquid);

    final flagged = fromReader.issues.any(
      (i) => _labelCheckCodes.contains(i.code),
    );
    switch ((flagged, hadMistake)) {
      case (true, true):
        report.flaggedWithMistake++;
      case (true, false):
        report.flaggedNoMistake++;
      case (false, true):
        report.unflaggedWithMistake++;
      case (false, false):
        report.unflaggedNoMistake++;
    }

    final gt = fromTruth.grade;
    final gr = fromReader.grade;
    if (fromTruth.status == GradeStatus.graded && gt != null) {
      if (fromReader.status != GradeStatus.graded || gr == null) {
        report.readerGaveRange++;
      } else {
        report.gradesCompared++;
        final d = (gt.index - gr.index).abs();
        if (d == 0) report.gradeSame++;
        if (d <= 1) report.gradeWithinOne++;
        if (d > 0) {
          report.gradeMisses.add('${c.id} ${gt.letter}→${gr.letter}');
        }
        final st = fromTruth.score100Value;
        final sr = fromReader.score100Value;
        if (st != null && sr != null) {
          report.scoreDifferences.add((st - sr).abs());
        }
      }
    }
  }
  return report;
}
