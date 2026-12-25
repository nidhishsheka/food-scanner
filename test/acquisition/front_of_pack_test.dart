import 'package:flutter_test/flutter_test.dart';
import 'package:food_scanner/acquisition/ocr_text.dart';

OcrLine line(String text, double top, double height, {double left = 10}) =>
    OcrLine(
      text,
      left: left,
      top: top,
      right: left + text.length * height * 0.6,
      bottom: top + height,
    );

void main() {
  test('biggest text first, noise dropped, capitals tidied', () {
    final c = frontOfPackCandidates([
      line('Sparkling smile', 10, 14),
      line('HAPPYDENT', 40, 60),
      line('WHITE', 140, 30),
      line('Net Wt. 15.4 g', 300, 12),
      line('MRP Rs. 10 (incl. of all taxes)', 320, 10),
      line('15.4g', 340, 12),
      line('Minty flavour', 200, 12),
    ]);
    expect(c.first, 'Happydent');
    expect(c.indexOf('White'), greaterThan(c.indexOf('Happydent')));
    expect(c, isNot(contains(contains('MRP'))));
    expect(c.any((x) => x.contains('15.4')), isFalse);
  });

  test('stacked lines of the same size are joined', () {
    final c = frontOfPackCandidates([
      line('Sunfeast', 10, 20),
      line('DARK', 50, 50),
      line('FANTASY', 104, 50),
      line('Choco fills', 170, 22),
    ]);
    expect(c.first, 'Dark Fantasy');
    expect(c, contains('Sunfeast'));
  });

  test('tidyCase', () {
    expect(tidyCase('PARLE-G'), 'Parle-G');
    expect(tidyCase('HAPPYDENT  WHITE'), 'Happydent White');
    expect(tidyCase('Maggi 2-Minute Noodles'), 'Maggi 2-Minute Noodles');
  });
}
