import 'package:material_ui/material_ui.dart';

import '../../nutrition/grading.dart';
import '../../nutrition/nutriscore_2023.dart';

/// Colours for the A–E scale. This is the app's own badge, not the
/// official Nutri-Score logo.
const gradeColors = {
  Grade.a: Color(0xFF038141),
  Grade.b: Color(0xFF85BB2F),
  Grade.c: Color(0xFFFECB02),
  Grade.d: Color(0xFFEE8100),
  Grade.e: Color(0xFFE63E11),
};

const _neutral = Color(0xFF9E9E9E);

/// "62/100", "38–55/100", or null.
String? outOf100(String? label) => label == null ? null : '$label/100';

Color _textOn(Color c) => c.computeLuminance() > 0.5
    ? const Color(0xFF1B1B1B)
    : const Color(0xFFFFFFFF);

class GradeBadge extends StatelessWidget {
  const GradeBadge({super.key, required this.label, this.size = 72});

  /// Small badge for lists, from a stored label like "C" or "C–D".
  const GradeBadge.small({super.key, required this.label}) : size = 40;

  /// Badge for a full result.
  factory GradeBadge.forResult(GradeResult r, {Key? key, double size = 72}) =>
      GradeBadge(
        key: key,
        size: size,
        label: switch (r.status) {
          GradeStatus.graded || GradeStatus.range => r.gradeLabel,
          GradeStatus.insufficientData => '?',
          GradeStatus.notApplicable => '–',
        },
      );

  final String? label;
  final double size;

  @override
  Widget build(BuildContext context) {
    final text = label ?? '?';
    final single = Grade.fromLetter(text);
    final color = single == null ? _neutral : gradeColors[single]!;
    return Semantics(
      label: single == null ? 'Grade $text' : 'Grade ${single.letter}',
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(size / 5),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: _textOn(color),
            fontSize: text.length > 1 ? size * 0.32 : size * 0.55,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
