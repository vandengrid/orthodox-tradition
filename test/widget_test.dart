// Basic smoke test for Orthodox Tradition.
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/calendar/pascha.dart';

void main() {
  test('Pascha (new style) dates are correct', () {
    // Known Gregorian Orthodox Pascha dates.
    expect(Pascha.easter(2024), DateTime(2024, 5, 5));
    expect(Pascha.easter(2025), DateTime(2025, 4, 20));
    expect(Pascha.easter(2026), DateTime(2026, 4, 12));
  });
}
