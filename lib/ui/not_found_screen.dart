import 'package:material_ui/material_ui.dart';

import 'label_flow.dart';

class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key, required this.barcode});

  final String barcode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Not found')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Icon(Icons.search_off, size: 56, color: theme.colorScheme.outline),
          const SizedBox(height: 16),
          Text(
            'This product isn\'t in Open Food Facts yet',
            style: theme.textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Barcode $barcode',
            style: theme.textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          const Text(
            'Most Indian packaged foods aren\'t in any open database yet. '
            'Photograph the nutrition table on the pack (or type it in) and '
            'you\'ll get the grade straight away. It\'s saved, so scanning '
            'this barcode again shows it instantly.',
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            key: const Key('enterLabel'),
            onPressed: () =>
                startLabelFlow(context, barcode: barcode, replace: true),
            icon: const Icon(Icons.add_a_photo_outlined),
            label: const Text('Add the label'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Back'),
          ),
          const SizedBox(height: 24),
          Text(
            'You can also add this product at world.openfoodfacts.org so '
            'everyone can scan it.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
