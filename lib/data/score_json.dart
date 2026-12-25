import '../nutrition/grading.dart';

/// Serialises a [GradeResult] for `score_results.result_json`.
Map<String, Object?> gradeResultToJson(GradeResult r) => {
  'algorithm_version': r.version,
  'status': r.status.name,
  'grade': r.grade?.name,
  'grade_min': r.minGrade?.name,
  'grade_max': r.maxGrade?.name,
  'score': r.score,
  'score_100': r.score100Value,
  'score_100_range': ?switch (r.score100Range) {
    (final lo, final hi) => [lo, hi],
    null => null,
  },
  'category': r.category.category.id,
  'category_source': r.category.source.name,
  'category_tag': r.category.matchedTag,
  'confidence': r.confidence.name,
  'missing': [for (final m in r.missing) m.name],
  'components': [
    for (final c in r.breakdown?.components ?? const [])
      {
        'id': c.id.offId,
        'value': c.value,
        'points': c.points,
        'max_points': c.maxPoints,
        'negative': c.negative,
        'counted': c.counted,
      },
  ],
  'notes': r.notes,
  'issues': [
    for (final i in r.issues) {'code': i.code, 'severity': i.severity.name},
  ],
  'india_flags': [
    for (final f in r.indiaFlags)
      {
        'id': f.id.name,
        'value': f.value,
        'threshold': f.threshold,
        'exceeded': f.exceeded,
      },
  ],
};
