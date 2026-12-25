import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../acquisition/label_entry.dart';
import '../acquisition/observation.dart';
import '../nutrition/category.dart';
import '../nutrition/grading.dart';
import '../nutrition/nutrient.dart';
import '../nutrition/nutrition_facts.dart';
import 'product_repository.dart';
import 'score_json.dart';

const _schemaVersion = 3;

/// SQLite implementation of docs/DATABASE_SCHEMA.md.
class SqliteProductRepository implements ProductRepository {
  SqliteProductRepository._(this._db, this._clock);

  final Database _db;
  final DateTime Function() _clock;

  static Future<SqliteProductRepository> open({
    String fileName = 'food_scanner.db',
    DateTime Function()? clock,
  }) async {
    final dir = await getDatabasesPath();
    final db = await openDatabase(
      p.join(dir, fileName),
      version: _schemaVersion,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) => _migrate(db, 0, version),
      onUpgrade: _migrate,
    );
    return SqliteProductRepository._(db, clock ?? DateTime.now);
  }

  static Future<void> _migrate(Database db, int from, int to) async {
    if (from < 1 && to >= 1) {
      final batch = db.batch()
        ..execute('''
          CREATE TABLE products (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            barcode TEXT UNIQUE,
            name TEXT,
            brand TEXT,
            category_override TEXT,
            created_at TEXT NOT NULL
          )''')
        ..execute('''
          CREATE TABLE observations (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            product_id INTEGER NOT NULL REFERENCES products(id),
            source TEXT NOT NULL,
            observed_at TEXT NOT NULL,
            product_name TEXT,
            brand TEXT,
            categories_json TEXT,
            basis TEXT NOT NULL,
            serving_size REAL,
            serving_unit TEXT,
            fvl_percent REAL,
            non_nutritive_sweeteners INTEGER,
            ingredients_text TEXT,
            image_url TEXT,
            fingerprint TEXT NOT NULL,
            raw_json TEXT
          )''')
        ..execute('''
          CREATE TABLE nutrient_values (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            observation_id INTEGER NOT NULL REFERENCES observations(id),
            nutrient TEXT NOT NULL,
            value REAL NOT NULL,
            unit TEXT NOT NULL,
            per TEXT NOT NULL,
            source TEXT NOT NULL,
            verified INTEGER NOT NULL DEFAULT 0,
            confidence REAL,
            UNIQUE (observation_id, nutrient, per)
          )''')
        ..execute('''
          CREATE TABLE score_results (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            observation_id INTEGER NOT NULL REFERENCES observations(id),
            algorithm_version TEXT NOT NULL,
            scoring_category TEXT NOT NULL,
            status TEXT NOT NULL,
            grade TEXT,
            grade_min TEXT,
            grade_max TEXT,
            score INTEGER,
            confidence TEXT NOT NULL,
            result_json TEXT NOT NULL,
            computed_at TEXT NOT NULL
          )''')
        ..execute('''
          CREATE TABLE scans (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            product_id INTEGER NOT NULL REFERENCES products(id),
            observation_id INTEGER NOT NULL REFERENCES observations(id),
            scanned_at TEXT NOT NULL
          )''')
        ..execute(
          'CREATE INDEX idx_observations_product ON observations(product_id)',
        )
        ..execute('CREATE INDEX idx_scans_time ON scans(scanned_at)');
      await batch.commit(noResult: true);
    }
    if (from < 2 && to >= 2) {
      await db.execute('''
        CREATE TABLE label_corrections (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          observation_id INTEGER NOT NULL REFERENCES observations(id),
          extractor TEXT NOT NULL,
          field TEXT NOT NULL,
          extracted TEXT,
          corrected TEXT,
          confidence REAL,
          created_at TEXT NOT NULL
        )''');
    }
    if (from < 3 && to >= 3) {
      final batch = db.batch()
        ..execute('ALTER TABLE observations ADD COLUMN pack_size REAL')
        ..execute('ALTER TABLE observations ADD COLUMN pack_unit TEXT')
        ..execute('ALTER TABLE observations ADD COLUMN off_tags_json TEXT');
      await batch.commit(noResult: true);
    }
  }

  String _now() => _clock().toUtc().toIso8601String();

  @override
  Future<SavedProduct?> findByBarcode(String barcode) async {
    final rows = await _db.query(
      'products',
      where: 'barcode = ?',
      whereArgs: [barcode],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _latest(rows.first);
  }

  Future<SavedProduct?> _latestById(int productId) async {
    final rows = await _db.query(
      'products',
      where: 'id = ?',
      whereArgs: [productId],
      limit: 1,
    );
    return rows.isEmpty ? null : _latest(rows.first);
  }

  Future<SavedProduct?> _latest(Map<String, Object?> product) async {
    final productId = product['id']! as int;
    final obs = await _db.query(
      'observations',
      where: 'product_id = ?',
      whereArgs: [productId],
      orderBy: 'id DESC',
      limit: 1,
    );
    if (obs.isEmpty) return null;
    final row = obs.first;
    final observationId = row['id']! as int;
    final values = await _db.query(
      'nutrient_values',
      where: 'observation_id = ?',
      whereArgs: [observationId],
    );
    return SavedProduct(
      productId: productId,
      observationId: observationId,
      barcode: product['barcode'] as String?,
      categoryOverride: ScoringCategory.fromId(
        product['category_override'] as String?,
      ),
      observation: _observationFromRow(row, product['barcode'] as String?, [
        for (final v in values) ?_rawFromRow(v),
      ]),
    );
  }

  Observation _observationFromRow(
    Map<String, Object?> row,
    String? barcode,
    List<RawNutrient> nutrients,
  ) {
    final categories = row['categories_json'] as String?;
    final tagsJson = row['off_tags_json'] as String?;
    final tags = tagsJson == null
        ? const <String, dynamic>{}
        : jsonDecode(tagsJson) as Map<String, dynamic>;
    List<String> tagList(String key) =>
        ((tags[key] as List?) ?? const []).cast<String>();
    return Observation(
      source: ValueSource.fromId(row['source']! as String),
      observedAt: DateTime.parse(row['observed_at']! as String),
      barcode: barcode,
      productName: row['product_name'] as String?,
      brand: row['brand'] as String?,
      categoriesTags: categories == null
          ? const []
          : (jsonDecode(categories) as List).cast<String>(),
      basis: Basis.fromId(row['basis']! as String),
      servingSize: (row['serving_size'] as num?)?.toDouble(),
      servingUnit: row['serving_unit'] as String?,
      fvlPercent: (row['fvl_percent'] as num?)?.toDouble(),
      nonNutritiveSweeteners: row['non_nutritive_sweeteners'] as int?,
      ingredientsText: row['ingredients_text'] as String?,
      imageUrl: row['image_url'] as String?,
      packSize: (row['pack_size'] as num?)?.toDouble(),
      packUnit: row['pack_unit'] as String?,
      offAdditiveTags: tagList('additives'),
      offAllergenTags: tagList('allergens'),
      offTraceTags: tagList('traces'),
      claims: tagList('claims'),
      rawJson: row['raw_json'] as String?,
      nutrients: nutrients,
    );
  }

  RawNutrient? _rawFromRow(Map<String, Object?> row) {
    final nutrient = Nutrient.fromId(row['nutrient']! as String);
    if (nutrient == null) return null;
    return RawNutrient(
      nutrient: nutrient,
      value: (row['value']! as num).toDouble(),
      unit: row['unit']! as String,
      per: Basis.fromId(row['per']! as String),
      source: ValueSource.fromId(row['source']! as String),
      verified: row['verified'] == 1,
      confidence: (row['confidence'] as num?)?.toDouble(),
    );
  }

  @override
  Future<SavedProduct> saveObservation(Observation o) async {
    final productId = await _db.transaction((txn) async {
      int? productId;
      if (o.barcode != null) {
        final rows = await txn.query(
          'products',
          columns: ['id'],
          where: 'barcode = ?',
          whereArgs: [o.barcode],
          limit: 1,
        );
        if (rows.isNotEmpty) productId = rows.first['id']! as int;
      }
      productId ??= await txn.insert('products', {
        'barcode': o.barcode,
        'name': o.productName,
        'brand': o.brand,
        'created_at': _now(),
      });

      final last = await txn.query(
        'observations',
        columns: ['fingerprint'],
        where: 'product_id = ?',
        whereArgs: [productId],
        orderBy: 'id DESC',
        limit: 1,
      );
      if (last.isNotEmpty && last.first['fingerprint'] == o.fingerprint) {
        return productId;
      }

      final observationId = await txn.insert('observations', {
        'product_id': productId,
        'source': o.source.id,
        'observed_at': o.observedAt.toUtc().toIso8601String(),
        'product_name': o.productName,
        'brand': o.brand,
        'categories_json': jsonEncode(o.categoriesTags),
        'basis': o.basis.id,
        'serving_size': o.servingSize,
        'serving_unit': o.servingUnit,
        'fvl_percent': o.fvlPercent,
        'non_nutritive_sweeteners': o.nonNutritiveSweeteners,
        'ingredients_text': o.ingredientsText,
        'image_url': o.imageUrl,
        'pack_size': o.packSize,
        'pack_unit': o.packUnit,
        'off_tags_json': jsonEncode({
          'additives': o.offAdditiveTags,
          'allergens': o.offAllergenTags,
          'traces': o.offTraceTags,
          'claims': o.claims,
        }),
        'fingerprint': o.fingerprint,
        'raw_json': o.rawJson,
      });
      for (final n in o.nutrients) {
        await txn.insert('nutrient_values', {
          'observation_id': observationId,
          'nutrient': n.nutrient.id,
          'value': n.value,
          'unit': n.unit,
          'per': n.per.id,
          'source': n.source.id,
          'verified': n.verified ? 1 : 0,
          'confidence': n.confidence,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      await txn.update(
        'products',
        {'name': o.productName, 'brand': o.brand},
        where: 'id = ?',
        whereArgs: [productId],
      );
      return productId;
    });
    return (await _latestById(productId))!;
  }

  @override
  Future<SavedProduct> setCategoryOverride(
    SavedProduct product,
    ScoringCategory? category,
  ) async {
    await _db.update(
      'products',
      {'category_override': category?.id},
      where: 'id = ?',
      whereArgs: [product.productId],
    );
    return product.withCategoryOverride(category);
  }

  @override
  Future<void> saveScore(SavedProduct product, GradeResult r) async {
    await _db.insert('score_results', {
      'observation_id': product.observationId,
      'algorithm_version': r.version,
      'scoring_category': r.category.category.id,
      'status': r.status.name,
      'grade': r.grade?.name,
      'grade_min': r.minGrade?.name,
      'grade_max': r.maxGrade?.name,
      'score': r.score,
      'confidence': r.confidence.name,
      'result_json': jsonEncode(gradeResultToJson(r)),
      'computed_at': _now(),
    });
  }

  @override
  Future<void> recordScan(SavedProduct product) async {
    await _db.insert('scans', {
      'product_id': product.productId,
      'observation_id': product.observationId,
      'scanned_at': _now(),
    });
  }

  @override
  Future<void> saveCorrections(
    SavedProduct product,
    List<FieldCorrection> corrections,
  ) async {
    if (corrections.isEmpty) return;
    final batch = _db.batch();
    final now = _now();
    for (final c in corrections) {
      batch.insert('label_corrections', {
        'observation_id': product.observationId,
        'extractor': product.observation.source.id,
        'field': c.field,
        'extracted': c.extracted,
        'corrected': c.corrected,
        'confidence': c.confidence,
        'created_at': now,
      });
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<List<HistoryEntry>> history({int limit = 50}) async {
    final rows = await _db.rawQuery(
      '''
      SELECT product_id, MAX(scanned_at) AS last_scanned
      FROM scans
      GROUP BY product_id
      ORDER BY last_scanned DESC
      LIMIT ?''',
      [limit],
    );
    final out = <HistoryEntry>[];
    for (final row in rows) {
      final product = await _latestById(row['product_id']! as int);
      if (product == null) continue;
      final score = await _db.query(
        'score_results',
        columns: ['status', 'grade', 'grade_min', 'grade_max', 'result_json'],
        where: 'observation_id = ?',
        whereArgs: [product.observationId],
        orderBy: 'id DESC',
        limit: 1,
      );
      out.add(
        HistoryEntry(
          product: product,
          scannedAt: DateTime.parse(row['last_scanned']! as String),
          gradeLabel: score.isEmpty ? null : _label(score.first),
          scoreLabel: score.isEmpty ? null : _scoreLabel(score.first),
        ),
      );
    }
    return out;
  }

  String? _label(Map<String, Object?> s) => switch (s['status']) {
    'graded' => (s['grade'] as String?)?.toUpperCase(),
    'range' =>
      '${(s['grade_min'] as String?)?.toUpperCase()}–'
          '${(s['grade_max'] as String?)?.toUpperCase()}',
    _ => null,
  };

  /// Read from the stored result; null for results saved before 0.7.0.
  String? _scoreLabel(Map<String, Object?> s) {
    try {
      final json = jsonDecode(s['result_json']! as String) as Map;
      final v = json['score_100'];
      if (v is int) return '$v';
      final r = json['score_100_range'];
      if (r is List && r.length == 2) {
        return r[0] == r[1] ? '${r[0]}' : '${r[0]}–${r[1]}';
      }
    } on Object {
      // Old or unreadable row.
    }
    return null;
  }

  Future<void> close() => _db.close();
}
