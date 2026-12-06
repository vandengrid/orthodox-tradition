import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/util/app_date.dart';
import 'package:orthodox_way/util/ru_date.dart';

void main() {
  const ru = AppDate(false);
  const en = AppDate(true);

  // A Wednesday in a month whose Russian genitive differs from the nominative,
  // so a nominative/genitive slip would show. 2026-04-15 is a Wednesday.
  final wed = DateTime(2026, 4, 15);

  group('Russian output is unchanged from RuDate', () {
    test('full, weekday, caps, month name and old style all match', () {
      expect(ru.full(wed), RuDate.full(wed));
      expect(ru.weekday(wed), RuDate.weekday(wed));
      expect(ru.weekdayCaps(wed), RuDate.weekdayCaps(wed));
      expect(ru.monthName(4), RuDate.monthName(4));
      expect(ru.oldStyle(wed), RuDate.oldStyle(wed));
      expect(ru.weekdayShort, RuDate.weekdayShort);
      expect(ru.monthAbbrev(4), RuDate.monthsGenitive[3].substring(0, 3));
    });

    test('dayMonth matches the Pascha string form', () {
      expect(ru.dayMonth(wed), '15 апреля');
    });
  });

  group('English output', () {
    test('full is day-month-year', () {
      expect(en.full(wed), '15 April 2026');
    });

    test('weekday and its caps', () {
      expect(en.weekday(wed), 'Wednesday');
      expect(en.weekdayCaps(wed), 'WEDNESDAY');
    });

    test('month name and abbreviation', () {
      expect(en.monthName(4), 'April');
      expect(en.monthAbbrev(4), 'Apr');
    });

    test('old style subtracts 13 days and marks O.S.', () {
      // 15 April − 13 = 2 April.
      expect(en.oldStyle(wed), '2 April (O.S.)');
    });

    test('short weekdays are Monday-first', () {
      expect(en.weekdayShort,
          ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']);
    });

    test('dayMonth omits the year', () {
      expect(en.dayMonth(wed), '15 April');
    });
  });
}
