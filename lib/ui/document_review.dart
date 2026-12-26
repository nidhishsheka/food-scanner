import 'package:material_ui/material_ui.dart';
import '../health/documents.dart';
import '../health/plan.dart';
import 'read_medical_stub.dart' if (dart.library.io) 'read_medical.dart';
import 'services.dart';

class DocumentReview extends StatefulWidget {
  const DocumentReview({super.key, required this.plan, required this.labs});
  final Plan plan;
  final bool labs;
  @override
  State<DocumentReview> createState() => _DocumentReviewState();
}

class _DocumentReviewState extends State<DocumentReview> {
  final text = TextEditingController();
  final date = TextEditingController();
  final selected = <String>{};
  bool busy = false;
  String source = 'Manual';
  String? error;
  @override
  void dispose() {
    text.dispose();
    date.dispose();
    super.dispose();
  }

  Future<void> read(String kind) async {
    final scanner = Services.of(context).labelScanner!;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final value = await readMedical(scanner, kind);
      if (mounted && value != null) {
        setState(() {
          text.text = value;
          source = kind;
          selected.clear();
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Could not read this document. Use an unlocked PDF up to 10 pages and 15 MB, an image or typed text.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String? preview(String line) {
    if (widget.labs) return labReading(line);
    final r = parseInstruction(line);
    if (r != null) return r.toString();
    final m = RegExp(
      r'^avoid ([a-z -]{2,40})\.?$',
      caseSensitive: false,
    ).firstMatch(line);
    return m == null ? null : 'Exclude keyword · ${m[1]}';
  }

  void save() {
    final p = widget.plan;
    if (widget.labs && !validDate(date.text.trim())) {
      setState(() => error = 'Enter the collection date as YYYY-MM-DD.');
      return;
    }
    final draft = Plan()..rules.addAll(p.rules);
    for (final line in selected) {
      final r = parseInstruction(line);
      if (r != null && !widget.labs) {
        final problem = draft.conflict(r);
        if (problem != null) {
          setState(() => error = problem);
          return;
        }
        draft.rules.add(r);
      }
    }
    p.rules
      ..clear()
      ..addAll(draft.rules);
    for (final line in selected) {
      if (widget.labs) {
        p.labs.add('${date.text.trim()} · $source\n${labReading(line)}');
      } else if (parseInstruction(line) == null) {
        p.avoid = [
          if (p.avoid.isNotEmpty) p.avoid,
          line.substring(6).replaceAll('.', ''),
        ].join(', ');
      }
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final labs = widget.labs;
    final lines = text.text
        .split('\n')
        .map((l) => l.trim())
        .where((s) => s.isNotEmpty)
        .toSet();
    return Scaffold(
      appBar: AppBar(
        title: Text(labs ? 'Review blood report' : 'Review instructions'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Processed locally. Check every result, unit and qualifier against the original. Only selected entries are kept. Remove any identifying information.',
          ),
          if (Services.of(context).labelScanner != null)
            Wrap(
              spacing: 8,
              children: [
                for (final kind in ['Photo', 'Camera', 'PDF'])
                  OutlinedButton(
                    onPressed: busy ? null : () => read(kind),
                    child: Text(kind),
                  ),
              ],
            ),
          if (busy) const LinearProgressIndicator(),
          if (labs)
            TextField(
              controller: date,
              decoration: const InputDecoration(
                labelText: 'Collection date · YYYY-MM-DD',
              ),
            ),
          TextField(
            controller: text,
            enabled: !busy,
            autocorrect: false,
            enableSuggestions: false,
            minLines: 4,
            maxLines: 10,
            decoration: InputDecoration(
              labelText: 'Edit or paste · one item per line',
              hintText: labs
                  ? 'LDL 110 mg/dL 0–100'
                  : 'Limit sodium to 1800 mg/day\nTarget fibre 30 g/day\nAvoid grapefruit',
            ),
            onChanged: (_) => setState(() {
              selected.clear();
              error = null;
            }),
          ),
          Text(
            labs
                ? 'These records never set dietary limits. Include the lab’s own reference range.'
                : 'Only explicit limits and targets are supported. Do not discard conditions or exceptions.',
          ),
          for (final line in lines)
            if (preview(line) != null)
              CheckboxListTile(
                value: selected.contains(line),
                title: Text(preview(line)!),
                subtitle: Text(line),
                onChanged: (v) => setState(() {
                  if (v == true) {
                    selected.add(line);
                  } else {
                    selected.remove(line);
                  }
                  error = null;
                }),
              )
            else
              ListTile(
                title: Text(line),
                subtitle: const Text(
                  'Unrecognised · excluded. Review manually.',
                ),
              ),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          FilledButton(
            onPressed: busy || selected.isEmpty ? null : save,
            child: Text('Confirm ${selected.length} selected'),
          ),
        ],
      ),
    );
  }
}
