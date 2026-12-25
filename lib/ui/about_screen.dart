import 'package:material_ui/material_ui.dart';

import '../app/feedback.dart';
import '../insights/insights.dart' show insightsVersion;
import '../nutrition/grading.dart' show algorithmVersion;
import 'app.dart';
import 'benchmark_section.dart';
import 'feedback_sheet.dart';
import 'services.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final version = Services.of(context).appVersion;
    Widget para(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(text, style: theme.textTheme.bodyMedium),
    );
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Text(text, style: theme.textTheme.titleMedium),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(appTitle, style: theme.textTheme.headlineSmall),
          Text('Version $version', key: const Key('aboutVersion')),
          const SizedBox(height: 16),
          para(
            'An open-source scanner for packaged food in India. It grades '
            'products with the published Nutri-Score 2023 algorithm, checks '
            'them against Indian reference levels and explains every number.',
          ),
          heading('Not medical advice'),
          para(
            'Grades and insights are general information computed from the '
            'label. They don\'t replace the pack, a doctor or a dietitian. '
            'If you have an allergy, always read the pack yourself. This is '
            'not an official Nutri-Score label and the app is not affiliated '
            'with FSSAI, ICMR-NIN, Santé publique France or Open Food Facts.',
          ),
          heading('Methods'),
          para(
            'Score out of 100: the Nutri-Score points on a 0–100 scale, so '
            'each grade keeps its band (A 80–100, B 60–79, C 40–59, D 20–39, '
            'E 0–19). Grade: Nutri-Score 2023 ($algorithmVersion). India reference '
            'levels: ICMR-NIN Dietary Guidelines 2024. Claims and %RDA: FSSAI '
            'Labelling regulations ($insightsVersion). The full rules are in '
            'the docs folder of the source code.',
          ),
          heading('Data'),
          para(
            'Product data comes from Open Food Facts '
            '(openfoodfacts.org), made available under the Open Database '
            'License (ODbL). Additive names come from the Open Food Facts '
            'taxonomy (ODbL).',
          ),
          heading('Privacy'),
          para(
            'No account, no ads, no analytics. Your history stays on this '
            'device. Barcodes you look up are sent to Open Food Facts; labels '
            'are shared only when you choose to; AI explanations, if you turn '
            'them on, send the product facts to the service you pick. Google '
            'ML Kit, which reads barcodes and labels on the phone, sends '
            'Google anonymous usage statistics (which feature ran, how long '
            'it took, the device model); never photos or barcodes.',
          ),
          heading('Source code'),
          SelectableText(repositoryUrl, style: theme.textTheme.bodyMedium),
          para('Open source. Code licensed under the MIT License.'),
          const SizedBox(height: 8),
          const BenchmarkSection(),
          const SizedBox(height: 16),
          FilledButton.tonalIcon(
            key: const Key('aboutFeedback'),
            onPressed: () => showFeedbackSheet(context),
            icon: const Icon(Icons.feedback_outlined),
            label: const Text('Send feedback'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            key: const Key('licenses'),
            onPressed: () => showLicensePage(
              context: context,
              applicationName: appTitle,
              applicationVersion: version,
            ),
            child: const Text('Open-source licences'),
          ),
        ],
      ),
    );
  }
}
