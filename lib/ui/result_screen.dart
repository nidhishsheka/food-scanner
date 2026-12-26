import 'food_for_me.dart';
import 'package:material_ui/material_ui.dart';

import '../acquisition/off_contribution_fields.dart';
import '../ai/facts_sheet.dart';
import '../audit/claims.dart';
import '../audit/context.dart';
import '../audit/label_audit.dart';
import '../ai/prompts.dart' show promptVersion;
import '../data/product_repository.dart';
import '../ingredients/analysis.dart';
import '../insights/insights.dart';
import '../nutrition/category.dart';
import '../nutrition/explain.dart';
import '../nutrition/grading.dart';
import '../nutrition/normalize.dart';
import '../nutrition/nutrient.dart';
import '../nutrition/validation.dart';
import 'compare_screen.dart';
import 'contribute_screen.dart';
import 'feedback_sheet.dart';
import 'format.dart';
import 'label_flow.dart';
import 'services.dart';
import 'widgets/ai_section.dart';
import 'widgets/audit_section.dart';
import 'widgets/alternatives_section.dart';
import 'widgets/insight_widgets.dart';
import 'widgets/result_sections.dart';

class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.product, this.notice});

  final SavedProduct product;

  /// Shown at the top, e.g. "You're offline; showing your saved copy."
  final String? notice;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  late SavedProduct _product = widget.product;
  bool _scoreSaved = false;

  GradeResult _grade() {
    final o = _product.observation;
    final facts = normalize(o.toNutritionInput());
    return gradeProduct(
      facts,
      decideCategory(
        userOverride: _product.categoryOverride,
        offTags: o.categoriesTags,
        productName: o.productName,
        liquid: facts.isLiquid,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_scoreSaved) {
      _scoreSaved = true;
      Services.of(context).repository.saveScore(_product, _grade());
    }
  }

  Future<void> _changeCategory(ScoringCategory current) async {
    final repository = Services.of(context).repository;
    await showCategoryPicker(
      context,
      current: current,
      onChosen: (choice) async {
        final updated = await repository.setCategoryOverride(_product, choice);
        if (!mounted) return;
        setState(() => _product = updated);
        await repository.saveScore(updated, _grade());
      },
    );
  }

  /// Photograph or type this product's label, pre-filled with what's known.
  void _addLabel(BuildContext context, GradeResult result) {
    final o = _product.observation;
    startLabelFlow(
      context,
      barcode: _product.barcode,
      replace: true,
      name: o.productName,
      brand: o.brand,
      claims: o.claims,
      reference: o.source == ValueSource.off ? o : null,
      category:
          _product.categoryOverride ??
          (result.category.source == CategorySource.offTags &&
                  result.category.category != ScoringCategory.general
              ? result.category.category
              : null),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final services = Services.of(context);
    final o = _product.observation;
    final facts = normalize(o.toNutritionInput());
    final result = _grade();
    final image = o.imageUrl;
    final text = o.ingredientsText;
    final hasIngredients =
        (text != null && text.trim().isNotEmpty) ||
        o.offAdditiveTags.isNotEmpty ||
        o.offAllergenTags.isNotEmpty;
    final analysis = hasIngredients
        ? analyzeIngredients(
            text ?? '',
            offAdditiveTags: o.offAdditiveTags,
            offAllergenTags: o.offAllergenTags,
            offTraceTags: o.offTraceTags,
          )
        : null;
    final insights = buildInsights(
      facts: facts,
      grade: result,
      ingredients: text == null || text.trim().isEmpty ? null : analysis,
      packSize: o.packSize,
      packUnit: o.packUnit,
    );
    final notes = packagingContext(analysis, facts, o.packSize, o.packUnit);
    final audit = auditLabel(
      facts: facts,
      issues: result.issues,
      claims: [for (final id in o.claims) ?Claim.fromId(id)],
      ingredients: text == null || text.trim().isEmpty ? null : analysis,
      oilOrFat: result.category.category == ScoringCategory.fatsOilsNutsSeeds,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Result'),
        actions: [
          IconButton(
            key: const Key('reportProblem'),
            tooltip: 'Report a problem',
            icon: const Icon(Icons.flag_outlined),
            onPressed: () =>
                showFeedbackSheet(context, product: _product, result: result),
          ),
          IconButton(
            key: const Key('compareAction'),
            tooltip: 'Compare',
            icon: const Icon(Icons.compare_arrows),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => CompareScreen(a: _product),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.notice != null)
            Card(
              color: theme.colorScheme.secondaryContainer,
              child: ListTile(
                leading: const Icon(Icons.cloud_off_outlined),
                title: Text(widget.notice!),
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (image != null)
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      image,
                      width: 72,
                      height: 72,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _product.displayName,
                      style: theme.textTheme.titleLarge,
                    ),
                    if (o.brand != null)
                      Text(o.brand!, style: theme.textTheme.bodyMedium),
                    if (_product.barcode != null)
                      Text(_product.barcode!, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          GradeCard(
            result: result,
            onChangeCategory: () => _changeCategory(result.category.category),
          ),
          if (result.status != GradeStatus.notApplicable &&
              result.missing.isNotEmpty) ...[
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                key: const Key('addMissing'),
                leading: const Icon(Icons.add_a_photo_outlined),
                title: const Text('Add the missing values from the pack'),
                subtitle: const Text(
                  'Photograph or type the nutrition label to get a full '
                  'score. Saved for this product on your phone.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _addLabel(context, result),
              ),
            ),
          ],
          if (services.benchmark != null)
            FutureBuilder<bool>(
              future: services.benchmark!.enabled(),
              builder: (context, on) => on.data != true
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Card(
                        child: ListTile(
                          key: const Key('benchmarkCapture'),
                          leading: const Icon(Icons.science_outlined),
                          title: const Text('Benchmark: photograph this label'),
                          subtitle: const Text(
                            'Photo of the nutrition table, then check every '
                            'value against the pack before saving.',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _addLabel(context, result),
                        ),
                      ),
                    ),
            ),
          const SizedBox(height: 8),
          PlanButton(product: _product),
          InsightsCard(insights: insights),
          AuditSection(report: audit),
          if (notes.isNotEmpty) ...[
            const SectionTitle('Behind the packaging'),
            for (final note in notes)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(note),
              ),
          ],
          if (services.ai != null)
            ListenableBuilder(
              listenable: services.ai!,
              builder: (context, _) => services.ai!.settings.enabled
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SectionTitle('In plain words'),
                        AiSection(
                          facts: buildFactsSheet(
                            productName: _product.displayName,
                            brand: o.brand,
                            facts: facts,
                            grade: result,
                            insights: insights,
                            ingredients: analysis,
                            ingredientsText: text,
                          ),
                        ),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
          if (facts.values.isNotEmpty) ...[
            const SectionTitle('How much are you having?'),
            PortionCard(
              facts: facts,
              packSize: o.packSize,
              packUnit: o.packUnit,
              invalid: invalidNutrients(result.issues),
            ),
          ],
          if (services.alternatives != null) ...[
            const SectionTitle('Better options'),
            AlternativesSection(product: _product),
          ],
          if (services.contributor != null && canContribute(o)) ...[
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                key: const Key('shareToOff'),
                leading: const Icon(Icons.public),
                title: const Text('Not on Open Food Facts yet'),
                subtitle: const Text(
                  'Share this label so the next person can scan it.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ContributeScreen(product: _product),
                  ),
                ),
              ),
            ),
          ],
          if (analysis != null) ...[
            const SectionTitle('Ingredients'),
            IngredientsSection(analysis: analysis, text: text),
          ],
          const SectionTitle('Why this grade'),
          ExplanationList(lines: explainGrade(result)),
          const SectionTitle('India reference levels'),
          IndiaFlagsCard(flags: result.indiaFlags),
          const SectionTitle('Nutrition'),
          if (facts.values.isEmpty)
            const Text('No nutrition values are available for this product.')
          else
            NutritionTable(facts: facts),
          const SectionTitle('Where this comes from'),
          Text(
            '${o.source.label} · ${formatDate(o.observedAt)}',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          Text(
            [
              if (o.source == ValueSource.off)
                'Product data from Open Food Facts, available under the '
                    'Open Database License (ODbL).',
              'The grade is computed by this app with the Nutri-Score 2023 '
                  'algorithm (version ${result.version}). It is not an '
                  'official Nutri-Score label.',
              'Insights use published reference levels ($insightsVersion); '
                  'they are information, not medical advice.',
              if (services.ai?.settings.enabled ?? false)
                'Plain-words answers are written by the AI service you chose '
                    '($promptVersion) and can be wrong.',
            ].join(' '),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
