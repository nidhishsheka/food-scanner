import 'package:material_ui/material_ui.dart';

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
            'The next update lets you photograph the nutrition label instead, '
            'and the app will read it for you.',
          ),
          const SizedBox(height: 12),
          const Text(
            'You can also add this product yourself at world.openfoodfacts.org '
            'or with the Open Food Facts app, so everyone can scan it.',
          ),
          const SizedBox(height: 24),
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Back'),
          ),
        ],
      ),
    );
  }
}
