// Outside the stored years the day's readings are computed, never a clamped
// neighbour year's (which would be wrong: the readings follow Pascha, so nearly
// every day differs from one year to the next).
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/data/repository.dart';

import 'support/test_database.dart';

void main() {
  final repo = Repository.instance;
  setUpAll(() async => TestDatabase.open());

  test('inside the stored years the readings are the stored ones', () async {
    final d2026 = (await repo.dayInfo(DateTime(2026, 1, 4)))!;
    expect(d2026.readingsClean, isNotEmpty);
  });

  test('2027 never shows 2026 readings for the same date', () async {
    for (final (m, d) in [(1, 4), (3, 9), (4, 12), (7, 12), (12, 25)]) {
      final y2026 = (await repo.dayInfo(DateTime(2026, m, d)))!;
      final y2027 = (await repo.dayInfo(DateTime(2027, m, d)))!;
      expect(y2027.readingsClean, isNot(y2026.readingsClean),
          reason: '$d.$m.2027 must not reuse 2026');
    }
  });

  test('before the stored years, no 2022 readings either', () async {
    final y2022 = (await repo.dayInfo(DateTime(2022, 6, 1)))!;
    final y2021 = (await repo.dayInfo(DateTime(2021, 6, 1)))!;
    expect(y2021.readingsClean, isNot(y2022.readingsClean));
  });
}
