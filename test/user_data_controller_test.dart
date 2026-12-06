import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/user_data_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

BibleMark _mark(int book, int chapter,
        {String t = 'synodal', double scroll = 0}) =>
    BibleMark(
      translation: t,
      bookId: book,
      chapterId: chapter,
      bookName: 'Book$book',
      chapterName: 'Chapter $chapter',
      scroll: scroll,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final c = UserDataController.instance;

  setUp(() {
    c.resetForTest();
    SharedPreferences.setMockInitialValues({});
  });

  group('prayer favorites', () {
    test('toggle adds newest-first and removes, isPrayerFavorite tracks it',
        () {
      expect(c.isPrayerFavorite('pr', 'a'), isFalse);
      c.togglePrayerFavorite('pr', 'a', 'Morning', lang: 'ru');
      c.togglePrayerFavorite('ak', 'b', 'Akathist', lang: 'cs');
      expect(c.isPrayerFavorite('pr', 'a'), isTrue);
      expect(c.prayerFavorites.map((f) => f.uid), ['b', 'a']); // newest first
      expect(c.prayerFavorites.first.lang, 'cs');

      c.togglePrayerFavorite('pr', 'a', 'Morning'); // toggle off
      expect(c.isPrayerFavorite('pr', 'a'), isFalse);
      expect(c.prayerFavorites.map((f) => f.uid), ['b']);
    });

    test('same uid under a different kind is a distinct favorite', () {
      c.togglePrayerFavorite('pr', 'x', 'as rule');
      c.togglePrayerFavorite('ak', 'x', 'as akathist');
      expect(c.isPrayerFavorite('pr', 'x'), isTrue);
      expect(c.isPrayerFavorite('ak', 'x'), isTrue);
      expect(c.prayerFavorites.length, 2);
    });
  });

  group('bible favorites', () {
    test('toggle + isBibleFavorite + remove', () {
      c.toggleBibleFavorite(_mark(1, 1));
      c.toggleBibleFavorite(_mark(1, 2));
      expect(c.isBibleFavorite('synodal', 1, 1), isTrue);
      expect(c.bibleFavorites.map((m) => m.chapterId), [2, 1]);

      c.removeBibleFavorite(_mark(1, 1));
      expect(c.isBibleFavorite('synodal', 1, 1), isFalse);
    });

    test('the same chapter in another translation is distinct', () {
      c.toggleBibleFavorite(_mark(1, 1, t: 'synodal'));
      c.toggleBibleFavorite(_mark(1, 1, t: 'web'));
      expect(c.isBibleFavorite('synodal', 1, 1), isTrue);
      expect(c.isBibleFavorite('web', 1, 1), isTrue);
      expect(c.bibleFavorites.length, 2);
    });

    test('a favorite never carries a scroll offset', () {
      c.toggleBibleFavorite(_mark(1, 1, scroll: 500));
      expect(c.bibleFavorites.single.scroll, 0);
    });
  });

  group('bible history', () {
    test('records newest-first, dedups a repeat, and continue is the head', () {
      c.recordBibleOpen(_mark(1, 1));
      c.recordBibleOpen(_mark(1, 5)); // a jump, so a separate row (not collapsed)
      c.recordBibleOpen(_mark(1, 1)); // revisit moves it to the front
      expect(c.bibleHistory.map((m) => m.chapterId), [1, 5]);
      expect(c.bibleContinue!.chapterId, 1);
    });

    test('caps at historyLimit, dropping the oldest', () {
      // Every other chapter, so each open is a jump (not a consecutive read that
      // would collapse into one row) and the list actually fills up.
      for (var i = 1; i <= UserDataController.historyLimit + 5; i++) {
        c.recordBibleOpen(_mark(1, i * 2));
      }
      expect(c.bibleHistory.length, UserDataController.historyLimit);
      expect(c.bibleContinue!.chapterId,
          (UserDataController.historyLimit + 5) * 2);
      // The earliest fell off.
      expect(c.bibleHistory.any((m) => m.chapterId == 2), isFalse);
    });

    group('consecutive reading collapses into one row', () {
      test('paging forward keeps a single row, latest on top', () {
        c.recordBibleOpen(_mark(1, 1));
        c.recordBibleOpen(_mark(1, 2));
        c.recordBibleOpen(_mark(1, 3));
        c.recordBibleOpen(_mark(1, 4));
        expect(c.bibleHistory.map((m) => m.chapterId), [4]);
        expect(c.bibleContinue!.chapterId, 4);
      });

      test('reading backward also collapses, latest on top', () {
        c.recordBibleOpen(_mark(1, 4));
        c.recordBibleOpen(_mark(1, 3));
        c.recordBibleOpen(_mark(1, 2));
        expect(c.bibleHistory.map((m) => m.chapterId), [2]);
      });

      test('a jump starts a fresh row; reading on collapses onto it', () {
        c.recordBibleOpen(_mark(4, 30)); // Numbers 30
        c.recordBibleOpen(_mark(1, 1)); // jump to Genesis 1
        c.recordBibleOpen(_mark(1, 2));
        c.recordBibleOpen(_mark(1, 3));
        c.recordBibleOpen(_mark(1, 4));
        expect(c.bibleHistory.map((m) => '${m.bookId}:${m.chapterId}'),
            ['1:4', '4:30']);
      });

      test('a different translation is never collapsed', () {
        c.recordBibleOpen(_mark(1, 1, t: 'synodal'));
        c.recordBibleOpen(_mark(1, 2, t: 'web'));
        expect(c.bibleHistory.length, 2);
      });

      test('collapsing onto a chapter visited earlier removes the duplicate',
          () {
        c.recordBibleOpen(_mark(1, 4)); // a separate earlier visit to ch. 4
        c.recordBibleOpen(_mark(1, 10)); // jump -> [10, 4]
        for (var ch = 9; ch >= 4; ch--) {
          c.recordBibleOpen(_mark(1, ch)); // read down onto ch. 4
        }
        // One Genesis row, latest chapter, no duplicate ch. 4.
        expect(c.bibleHistory.map((m) => m.chapterId), [4]);
      });
    });

    test('updateBibleScroll saves position on the matching entry only', () {
      c.recordBibleOpen(_mark(1, 1));
      c.updateBibleScroll('synodal', 1, 1, 420);
      expect(c.bibleHistory.single.scroll, 420);
      // Unknown chapter: no-op, no throw.
      c.updateBibleScroll('synodal', 9, 9, 100);
      expect(c.bibleHistory.length, 1);
    });

    test('remove one entry and clear all', () {
      c.recordBibleOpen(_mark(1, 1));
      c.recordBibleOpen(_mark(1, 3)); // a jump, so both rows survive
      c.removeBibleHistoryEntry(_mark(1, 1));
      expect(c.bibleHistory.map((m) => m.chapterId), [3]);
      c.clearBibleHistory();
      expect(c.bibleHistory, isEmpty);
      expect(c.bibleContinue, isNull);
    });
  });

  group('persistence', () {
    test('everything survives a reload', () async {
      c.togglePrayerFavorite('pr', 'a', 'Morning', lang: 'cs');
      c.toggleBibleFavorite(_mark(2, 3, t: 'web'));
      c.recordBibleOpen(_mark(2, 3, t: 'web'));
      c.updateBibleScroll('web', 2, 3, 250);

      // The writes are off the critical path (fire-and-forget); let them flush
      // to the mock store before reading it back.
      await pumpEventQueue();

      // A fresh controller state, then load from the same mock store.
      c.resetForTest();
      expect(c.prayerFavorites, isEmpty);
      await c.load();

      expect(c.isPrayerFavorite('pr', 'a'), isTrue);
      expect(c.prayerFavorites.single.lang, 'cs');
      expect(c.isBibleFavorite('web', 2, 3), isTrue);
      expect(c.bibleContinue!.chapterId, 3);
      expect(c.bibleContinue!.scroll, 250);
    });

    test('a corrupt store loads as empty rather than throwing', () async {
      SharedPreferences.setMockInitialValues({
        UserDataController.prayerFavoritesKey: 'not json',
        UserDataController.bibleHistoryKey: '{"not":"a list"}',
      });
      await c.load();
      expect(c.prayerFavorites, isEmpty);
      expect(c.bibleHistory, isEmpty);
    });
  });
}
