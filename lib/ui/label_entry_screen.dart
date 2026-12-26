import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../acquisition/benchmark.dart';
import '../acquisition/label_entry.dart';
import '../acquisition/label_scanner.dart';
import '../acquisition/observation.dart';
import '../acquisition/ocr_text.dart';
import '../audit/claims.dart';
import '../nutrition/category.dart';
import '../nutrition/grading.dart';
import '../nutrition/normalize.dart';
import '../nutrition/nutrient.dart';
import '../nutrition/validation.dart';
import 'result_screen.dart';
import 'services.dart';
import 'widgets/grade_badge.dart';
import 'widgets/result_sections.dart';

/// Values below this confidence are highlighted for checking.
const _checkBelow = 0.8;

/// Enter a nutrition label by hand, or check one read from a photo.
class LabelEntryScreen extends StatefulWidget {
  const LabelEntryScreen({
    super.key,
    this.barcode,
    this.extraction,
    this.recognizedLines = const [],
    this.initialName,
    this.initialBrand,
    this.initialCategory,
    this.initialClaims = const [],
    this.photoPath,
    this.reference,
  });

  final String? barcode;

  /// Pre-filled when adding values to a product the app already knows.
  final String? initialName;
  final String? initialBrand;
  final ScoringCategory? initialCategory;
  final List<String> initialClaims;

  /// The nutrition-table photo, kept for the benchmark when it's on.
  final String? photoPath;

  /// What Open Food Facts had for this barcode, for the benchmark.
  final Observation? reference;

  /// When set, the form is pre-filled and the user checks it.
  final LabelExtraction? extraction;

  /// Text recognised in the label photo, shown for transparency and for
  /// copying into the test dataset.
  final List<OcrLine> recognizedLines;

  @override
  State<LabelEntryScreen> createState() => _LabelEntryScreenState();
}

class _LabelEntryScreenState extends State<LabelEntryScreen> {
  late LabelDraft _draft;
  late final TextEditingController _name;
  late final TextEditingController _brand;
  late final TextEditingController _serving;
  late final TextEditingController _pack;
  late final TextEditingController _ingredients;
  bool _readingIngredients = false;
  bool _readingName = false;
  String? _frontPhoto;
  List<OcrLine> _frontLines = const [];
  late final Map<LabelField, TextEditingController> _fields;
  final _invalid = <LabelField>{};
  ScoringCategory? _category;
  bool _saving = false;

  bool get _checking => widget.extraction != null;

  @override
  void initState() {
    super.initState();
    final e = widget.extraction;
    _draft = e == null
        ? LabelDraft(barcode: widget.barcode)
        : LabelDraft.fromExtraction(e, barcode: widget.barcode);
    final known = widget.initialName?.trim() ?? '';
    final knownBrand = widget.initialBrand?.trim() ?? '';
    if (known.isNotEmpty || knownBrand.isNotEmpty) {
      _draft = _draft.copyWith(
        productName: known.isNotEmpty ? known : null,
        brand: knownBrand.isNotEmpty ? knownBrand : null,
      );
    }
    _category = widget.initialCategory;
    if (widget.initialClaims.isNotEmpty) {
      _draft = _draft.copyWith(claims: widget.initialClaims);
    }
    _name = TextEditingController(text: _draft.productName);
    _brand = TextEditingController(text: _draft.brand);
    _serving = TextEditingController(
      text: _draft.servingSize == null ? '' : _num(_draft.servingSize!),
    );
    _pack = TextEditingController();
    _ingredients = TextEditingController();
    _fields = {
      for (final f in LabelField.values)
        f: TextEditingController(
          text: _draft.values[f] == null ? '' : _num(_draft.values[f]!),
        ),
    };
  }

  @override
  void dispose() {
    _name.dispose();
    _brand.dispose();
    _serving.dispose();
    _pack.dispose();
    _ingredients.dispose();
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  static String _num(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  static double? _parse(String text) {
    final t = text.trim().replaceAll(',', '.');
    return t.isEmpty ? null : double.tryParse(t);
  }

  /// Rebuilds the draft from the text fields.
  void _update({
    Basis? per,
    String? servingUnit,
    EnergyUnit? energyUnit,
    SaltMode? saltMode,
  }) {
    _invalid.clear();
    final values = <LabelField, double>{};
    for (final entry in _fields.entries) {
      final text = entry.value.text;
      final v = _parse(text);
      if (v != null) {
        values[entry.key] = v;
      } else if (text.trim().isNotEmpty) {
        _invalid.add(entry.key);
      }
    }
    setState(() {
      _draft = _draft.copyWith(
        productName: _name.text,
        brand: _brand.text,
        per: per,
        servingSize: () => _parse(_serving.text),
        packSize: () => _parse(_pack.text),
        ingredientsText: _ingredients.text,
        servingUnit: servingUnit,
        energyUnit: energyUnit,
        saltMode: saltMode,
        values: values,
      );
    });
  }

  ConfirmedLabel _confirm() => confirmLabel(
    _draft,
    now: DateTime.now().toUtc(),
    extraction: widget.extraction,
  );

  String _categoryHelp() {
    if (_category != null) {
      return 'Drinks, cheese and fats/oils are graded differently.';
    }
    final guess = inferCategory(_name.text, liquid: _draft.isLiquid);
    if (guess == null) {
      return 'No clue in the name yet: it will be graded as a general food.';
    }
    return 'Looks like: ${guess.category.label.toLowerCase()} '
        '(${guess.matchedTag}).';
  }

  GradeResult? _preview() {
    if (_draft.values.isEmpty) return null;
    final o = _confirm().observation;
    final facts = normalize(o.toNutritionInput());
    return gradeProduct(
      facts,
      decideCategory(
        userOverride: _category,
        productName: o.productName,
        liquid: facts.isLiquid,
      ),
    );
  }

  Future<void> _save() async {
    if (!_draft.canSave || _invalid.isNotEmpty || _saving) return;
    setState(() => _saving = true);
    final repository = Services.of(context).repository;
    final navigator = Navigator.of(context);
    final confirmed = _confirm();

    var saved = await repository.saveObservation(confirmed.observation);
    final category = _category;
    if (category != null) {
      saved = await repository.setCategoryOverride(saved, category);
    }
    await repository.saveCorrections(saved, confirmed.corrections);
    await repository.recordScan(saved);
    if (!mounted) return;
    await _recordBenchmark(confirmed);
    if (!mounted) return;
    await navigator.pushReplacement(
      MaterialPageRoute<void>(builder: (_) => ResultScreen(product: saved)),
    );
  }

  /// In benchmark mode, keeps what the reader saw next to the checked
  /// values (dataset/README.md).
  Future<void> _recordBenchmark(ConfirmedLabel confirmed) async {
    final services = Services.of(context);
    final store = services.benchmark;
    if (store == null || !await store.enabled()) return;
    final o = confirmed.observation;
    final now = DateTime.now().toUtc();
    final id =
        '${o.barcode ?? 'nobarcode'}-'
        '${now.toIso8601String().replaceAll(RegExp(r'[^0-9]'), '').substring(0, 14)}';
    String ext(String path) {
      final dot = path.lastIndexOf('.');
      return dot < 0 ? '.jpg' : path.substring(dot).toLowerCase();
    }

    final photoPaths = {'nutrition': ?widget.photoPath, 'front': ?_frontPhoto};
    final record = buildBenchmarkRecord(
      id: id,
      confirmed: o,
      now: now,
      appVersion: services.appVersion,
      labelLines: widget.recognizedLines,
      frontLines: _frontLines,
      photos: {
        for (final e in photoPaths.entries)
          e.key: '${id}_${e.key}${ext(e.value)}',
      },
      category: decideCategory(
        userOverride: _category,
        productName: o.productName,
        liquid: o.basis == Basis.per100ml,
      ),
      openFoodFacts: widget.reference,
      corrections: confirmed.corrections.length,
    );
    try {
      await store.save(record, photoPaths: photoPaths);
    } on Exception {
      // The product is saved either way; the benchmark is best effort.
    }
  }

  Future<void> _readNamePhoto() async {
    final scanner = Services.of(context).labelScanner;
    if (scanner == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final path = await scanner.takePhoto(PhotoSource.camera);
    if (path == null || !mounted) return;
    setState(() => _readingName = true);
    LabelScanResult result;
    try {
      result = await scanner.read(path);
    } on Exception {
      result = const LabelScanResult(lines: []);
    }
    if (!mounted) return;
    setState(() {
      _readingName = false;
      _frontPhoto = path;
      _frontLines = result.lines;
    });
    final found = claimsFromText(result.lines.map((l) => l.text).join('\n'));
    if (found.isNotEmpty) {
      setState(() {
        _draft = _draft.copyWith(
          claims: {..._draft.claims, for (final c in found) c.id}.toList(),
        );
      });
    }
    final candidates = frontOfPackCandidates(result.lines);
    if (candidates.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Couldn\'t read a name. Photograph the front of the pack, '
            'or type it in.',
          ),
        ),
      );
      return;
    }
    if (_name.text.trim().isEmpty) _name.text = candidates.first;
    _update();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => _NamePicker(
        candidates: candidates,
        onName: (t) {
          _name.text = t;
          _update();
        },
        onBrand: (t) {
          _brand.text = t;
          _update();
        },
      ),
    );
  }

  Future<void> _readIngredientsPhoto() async {
    final scanner = Services.of(context).labelScanner;
    if (scanner == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final path = await scanner.takePhoto(PhotoSource.camera);
    if (path == null || !mounted) return;
    setState(() => _readingIngredients = true);
    LabelScanResult result;
    try {
      result = await scanner.read(path);
    } on Exception {
      result = const LabelScanResult(lines: []);
    }
    if (!mounted) return;
    final text = ingredientsFromLines(result.lines);
    setState(() => _readingIngredients = false);
    if (text.isNotEmpty) _ingredients.text = text;
    _update();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          text.isEmpty
              ? 'Couldn\'t read any text. Try again closer, or type it in.'
              : 'Check the ingredients against the pack.',
        ),
      ),
    );
  }

  bool _needsCheck(LabelField f) {
    final ex = widget.extraction?.values[f];
    if (ex == null || ex.confidence >= _checkBelow) return false;
    // Still showing the value that was read.
    return _parse(_fields[f]!.text) == ex.value;
  }

  String _unitFor(LabelField f) => nutrientFor(f, _draft).$2;

  Widget _numberField(LabelField f) {
    final theme = Theme.of(context);
    final check = _needsCheck(f);
    final indent = f.label.startsWith('of which');
    final label = f == LabelField.saltOrSodium
        ? (_draft.saltMode == SaltMode.sodiumMg ? 'Sodium' : 'Salt')
        : f.label;
    return Padding(
      padding: EdgeInsets.only(left: indent ? 24 : 0, bottom: 12),
      child: TextField(
        key: Key('field_${f.id}'),
        controller: _fields[f],
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => _update(),
        decoration: InputDecoration(
          labelText: f.requiredForGrade ? '$label *' : label,
          suffixText: _unitFor(f),
          border: const OutlineInputBorder(),
          filled: check,
          fillColor: check ? theme.colorScheme.tertiaryContainer : null,
          helperText: check ? 'Check this value against the pack' : null,
          errorText: _invalid.contains(f) ? 'Not a number' : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preview = _preview();
    final problems = [
      ..._draft.blockingProblems,
      if (_invalid.isNotEmpty) 'Fix the values marked "Not a number".',
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(_checking ? 'Check the label' : 'Enter the label'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_checking)
            Card(
              color: theme.colorScheme.secondaryContainer,
              child: const ListTile(
                leading: Icon(Icons.fact_check_outlined),
                title: Text(
                  'Check each value against the pack. Highlighted values are '
                  'the ones the reader was least sure about.',
                ),
              ),
            ),
          if (widget.barcode != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Barcode ${widget.barcode}',
                style: theme.textTheme.bodySmall,
              ),
            ),
          TextField(
            key: const Key('name'),
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => _update(),
            decoration: const InputDecoration(
              labelText: 'Product name *',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('brand'),
            controller: _brand,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => _update(),
            decoration: const InputDecoration(
              labelText: 'Brand',
              border: OutlineInputBorder(),
            ),
          ),
          if (Services.of(context).labelScanner != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('namePhoto'),
                onPressed: _readingName ? null : _readNamePhoto,
                icon: _readingName
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.photo_camera_outlined),
                label: const Text('Read name, brand and claims from the front'),
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: PopupMenuButton<Claim>(
              tooltip: 'Select a claim',
              onSelected: (c) => setState(
                () => _draft = _draft.copyWith(
                  claims: {..._draft.claims, c.id}.toList(),
                ),
              ),
              itemBuilder: (_) => [
                for (final c in Claim.values)
                  PopupMenuItem(value: c, child: Text(c.label)),
              ],
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('+ Add a front-of-pack claim'),
              ),
            ),
          ),
          if (_draft.claims.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Claims on the pack:', style: theme.textTheme.bodySmall),
                  for (final id in _draft.claims)
                    InputChip(
                      key: Key('claim_$id'),
                      label: Text(Claim.fromId(id)?.label ?? id),
                      onDeleted: () => setState(() {
                        _draft = _draft.copyWith(
                          claims: [
                            for (final c in _draft.claims)
                              if (c != id) c,
                          ],
                        );
                      }),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          DropdownButtonFormField<ScoringCategory?>(
            key: const Key('category'),
            initialValue: _category,
            decoration: InputDecoration(
              labelText: 'What kind of product is it?',
              helperText: _categoryHelp(),
              helperMaxLines: 2,
              border: const OutlineInputBorder(),
            ),
            items: [
              const DropdownMenuItem(
                value: null,
                child: Text('Work it out for me'),
              ),
              for (final c in ScoringCategory.values)
                DropdownMenuItem(value: c, child: Text(c.label)),
            ],
            onChanged: (c) => setState(() => _category = c),
          ),
          const SectionTitle('Values on the label are'),
          SegmentedButton<Basis>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: Basis.per100g, label: Text('per 100 g')),
              ButtonSegment(value: Basis.per100ml, label: Text('per 100 ml')),
              ButtonSegment(
                value: Basis.perServing,
                label: Text('per serving'),
              ),
            ],
            selected: {_draft.per},
            onSelectionChanged: (s) => _update(per: s.first),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('servingSize'),
                  controller: _serving,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => _update(),
                  decoration: InputDecoration(
                    labelText: _draft.per == Basis.perServing
                        ? 'Serving size *'
                        : 'Serving size (optional)',
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'g', label: Text('g')),
                  ButtonSegment(value: 'ml', label: Text('ml')),
                ],
                selected: {_draft.servingUnit},
                onSelectionChanged: (s) => _update(servingUnit: s.first),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('packSize'),
            controller: _pack,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => _update(),
            decoration: InputDecoration(
              labelText: 'Pack size (optional)',
              suffixText: _draft.isLiquid ? 'ml' : 'g',
              border: const OutlineInputBorder(),
            ),
          ),
          const SectionTitle('Nutrition'),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                SegmentedButton<EnergyUnit>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: EnergyUnit.kcal, label: Text('kcal')),
                    ButtonSegment(value: EnergyUnit.kJ, label: Text('kJ')),
                  ],
                  selected: {_draft.energyUnit},
                  onSelectionChanged: (s) => _update(energyUnit: s.first),
                ),
                SegmentedButton<SaltMode>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: SaltMode.sodiumMg,
                      label: Text('Sodium (mg)'),
                    ),
                    ButtonSegment(
                      value: SaltMode.saltG,
                      label: Text('Salt (g)'),
                    ),
                  ],
                  selected: {_draft.saltMode},
                  onSelectionChanged: (s) => _update(saltMode: s.first),
                ),
              ],
            ),
          ),
          for (final f in LabelField.values) _numberField(f),
          Text(
            '* Needed for a grade. Leave a value empty if the label '
            'doesn\'t give it; don\'t enter 0.',
            style: theme.textTheme.bodySmall,
          ),
          const SectionTitle('Ingredients (optional)'),
          TextField(
            key: const Key('ingredients'),
            controller: _ingredients,
            minLines: 3,
            maxLines: 8,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => _update(),
            decoration: const InputDecoration(
              hintText: 'Wheat flour (maida), sugar, edible vegetable oil…',
              helperText: 'Used to show additives, allergens and added sugars.',
              border: OutlineInputBorder(),
            ),
          ),
          if (Services.of(context).labelScanner != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('ingredientsPhoto'),
                onPressed: _readingIngredients ? null : _readIngredientsPhoto,
                icon: _readingIngredients
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.photo_camera_outlined),
                label: const Text('Read ingredients from a photo'),
              ),
            ),
          if (preview != null) ...[
            const SectionTitle('Preview'),
            _PreviewCard(result: preview),
          ],
          const SizedBox(height: 16),
          for (final p in problems)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                p,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
          const SizedBox(height: 8),
          if (widget.recognizedLines.isNotEmpty)
            _RecognizedText(lines: widget.recognizedLines),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('save'),
            onPressed: problems.isEmpty && !_saving ? _save : null,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            child: Text(_checking ? 'Confirm and save' : 'Save'),
          ),
        ],
      ),
    );
  }
}

/// Shows what the OCR engine read, in reading order, with a copy button
/// for building the test dataset (dataset/README.md).
class _RecognizedText extends StatelessWidget {
  const _RecognizedText({required this.lines});

  final List<OcrLine> lines;

  @override
  Widget build(BuildContext context) {
    final sorted = [...lines]
      ..sort((a, b) {
        final dy = a.centerY - b.centerY;
        return dy.abs() > a.height / 2
            ? dy.sign.toInt()
            : a.left.compareTo(b.left);
      });
    return ExpansionTile(
      key: const Key('recognizedText'),
      tilePadding: EdgeInsets.zero,
      title: Text('What the reader saw (${lines.length} lines)'),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: SelectableText(sorted.map((l) => l.text).join('\n')),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            key: const Key('copyOcrJson'),
            icon: const Icon(Icons.copy),
            label: const Text('Copy as JSON for the test dataset'),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              await Clipboard.setData(
                ClipboardData(
                  text: const JsonEncoder.withIndent(
                    ' ',
                  ).convert([for (final l in lines) l.toJson()]),
                ),
              );
              messenger.showSnackBar(
                const SnackBar(content: Text('Copied recognised text')),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.result});

  final GradeResult result;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final errors = result.issues.where((i) => i.isError).toList();
    final warnings = result.issues
        .where((i) => i.severity == IssueSeverity.warning)
        .toList();
    final title = switch (result.status) {
      GradeStatus.graded || GradeStatus.range => 'Grade ${result.gradeLabel}',
      GradeStatus.insufficientData => 'Not enough data yet',
      GradeStatus.notApplicable => 'Not graded',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                GradeBadge.forResult(result, size: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (result.score100Label != null)
                        Text(
                          outOf100(result.score100Label)!,
                          style: theme.textTheme.titleLarge,
                        ),
                      Text(title, style: theme.textTheme.titleMedium),
                      if (result.missing.isNotEmpty)
                        Text(
                          'Missing: ${result.missing.map((m) => m.label.toLowerCase()).join(', ')}',
                          style: theme.textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
              ],
            ),
            for (final i in errors)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  i.message,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            for (final i in warnings)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(i.message, style: theme.textTheme.bodySmall),
              ),
          ],
        ),
      ),
    );
  }
}

/// Lets the user say which recognised line is the name and which the brand.
class _NamePicker extends StatefulWidget {
  const _NamePicker({
    required this.candidates,
    required this.onName,
    required this.onBrand,
  });

  final List<String> candidates;
  final ValueChanged<String> onName;
  final ValueChanged<String> onBrand;

  @override
  State<_NamePicker> createState() => _NamePickerState();
}

class _NamePickerState extends State<_NamePicker> {
  String? _name;
  String? _brand;

  @override
  void initState() {
    super.initState();
    _name = widget.candidates.first;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Which is which?', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Biggest text on the pack first. Tap Name or Brand.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final (i, c) in widget.candidates.indexed)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(c),
                      subtitle: c == _name
                          ? const Text('Name')
                          : c == _brand
                          ? const Text('Brand')
                          : null,
                      trailing: Wrap(
                        spacing: 4,
                        children: [
                          TextButton(
                            key: Key('useName_$i'),
                            onPressed: () {
                              setState(() => _name = c);
                              widget.onName(c);
                            },
                            child: const Text('Name'),
                          ),
                          TextButton(
                            key: Key('useBrand_$i'),
                            onPressed: () {
                              setState(() => _brand = c);
                              widget.onBrand(c);
                            },
                            child: const Text('Brand'),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              key: const Key('namePickerDone'),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }
}
