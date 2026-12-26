import 'package:material_ui/material_ui.dart';

import '../../audit/label_audit.dart';
import 'result_sections.dart';

/// "Label check": do the numbers agree, and do the claims hold up?
class AuditSection extends StatelessWidget {
  const AuditSection({super.key, required this.report});

  final AuditReport report;

  @override
  Widget build(BuildContext context) {
    if (report.checks == 0) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    (IconData, Color) look(AuditKind k) => switch (k) {
      AuditKind.inconsistent => (Icons.calculate_outlined, scheme.error),
      AuditKind.claimNotMet => (Icons.flag_outlined, scheme.error),
      AuditKind.claimMet => (Icons.check_circle_outline, scheme.primary),
      AuditKind.cantCheck => (Icons.help_outline, scheme.outline),
    };
    return Column(
      key: const Key('labelCheck'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Label check'),
        if (report.items.isNotEmpty)
          Text(
            '${report.items.where((i) => i.kind == AuditKind.claimMet).length} supported · ${report.items.where((i) => i.kind == AuditKind.claimNotMet).length} flagged claims · ${report.items.where((i) => i.kind == AuditKind.cantCheck).length} unresolved',
          ),
        if (report.clean &&
            report.items.every((i) => i.kind != AuditKind.cantCheck))
          ListTile(
            key: const Key('auditClean'),
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.fact_check_outlined, color: scheme.primary),
            title: const Text('The label adds up'),
            subtitle: Text(
              '${report.checks} check${report.checks == 1 ? '' : 's'} on '
              'the label\'s own numbers'
              '${report.items.any((i) => i.kind == AuditKind.claimMet) ? ' and its claims' : ''}'
              ' found nothing to question.',
            ),
          ),
        for (final i in report.items)
          ListTile(
            key: Key('audit_${i.id}'),
            contentPadding: EdgeInsets.zero,
            leading: Icon(look(i.kind).$1, color: look(i.kind).$2),
            title: Text(i.title),
            subtitle: Text('${i.detail}\n${i.reference}'),
            isThreeLine: true,
          ),
        if (!report.clean)
          Text(
            'A flag can come from rounding, a printing error or a reading '
            'mistake. It\'s something to check on the pack, not proof that '
            'the maker did anything wrong.',
            style: theme.textTheme.bodySmall,
          ),
      ],
    );
  }
}
