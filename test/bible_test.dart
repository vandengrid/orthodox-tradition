// The Bible reader is translation-aware: the Russian Synodal text
// (bible/bible_book) and the public-domain World English Bible with Deuterocanon
// (bible_en/bible_book_en, db v126), chosen by SettingsController.bibleTranslation.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/data/content_source.dart';
import 'package:orthodox_way/data/repository.dart';
import 'package:orthodox_way/screens/bible_screen.dart';
import 'package:orthodox_way/settings_controller.dart';
import 'package:orthodox_way/theme.dart';
import 'package:orthodox_way/theme_controller.dart';
import 'package:orthodox_way/user_data_controller.dart';
import 'package:orthodox_way/widgets/day_night_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/l10n.dart';
import 'support/test_database.dart';

void main() {
  final repo = Repository.instance;
  bool hasCyrillic(String s) => RegExp('[Ѐ-ӿ]').hasMatch(s);

  setUpAll(() async => TestDatabase.open());

  Future<int> bookId(String translation, String name) async {
    final books = await repo.bibleBooks(translation: translation);
    return books.firstWhere((b) => b.name == name).id;
  }

  group('the English Bible (World English Bible, db v128)', () {
    test('is a full 79-book set in English, in the Russian Synodal order',
        () async {
      final books = await repo.bibleBooks(translation: 'web');
      // 79 = the Synodal 77 (with the Letter of Jeremiah split out of Baruch) +
      // the two books the Synodal does not carry (Prayer of Manasseh, 4 Macc).
      expect(books.length, 79);
      expect(books.first.name, 'Genesis');
      final names = books.map((b) => b.name).toList();
      expect(names, containsAll(<String>[
        'Esther', 'Daniel', 'Tobit', 'Judith', 'Wisdom of Solomon', 'Sirach',
        'Letter of Jeremiah', 'Baruch', '1 Maccabees', '2 Maccabees',
        '3 Maccabees', '4 Maccabees', '1 Esdras', '2 Esdras',
        'Prayer of Manasseh', 'Matthew', 'Revelation',
      ]));
      expect(hasCyrillic(names.join(' ')), isFalse);
      // Slavonic order: the Catholic Epistles come before the Epistles of Paul.
      expect(names.indexOf('James'), lessThan(names.indexOf('Romans')));
      expect(names.indexOf('Jude'), lessThan(names.indexOf('Romans')));
      // The Letter of Jeremiah sits just before Baruch (as in the Synodal).
      expect(names.indexOf('Letter of Jeremiah') + 1, names.indexOf('Baruch'));
      // Revelation closes the list; the two books beyond the Russian canon sit
      // in the Old Testament: the Prayer of Manasseh after 2 Chronicles (where
      // the Synodal prints it), 4 Maccabees after 3 Maccabees.
      expect(names.last, 'Revelation');
      expect(names.indexOf('Prayer of Manasseh'),
          names.indexOf('2 Chronicles') + 1);
      expect(names.indexOf('4 Maccabees'), names.indexOf('3 Maccabees') + 1);
      expect(names.indexOf('4 Maccabees'), lessThan(names.indexOf('Matthew')));
    });

    test('lines up 1:1 with the Synodal — same id and chapter count per book',
        () async {
      final web = await repo.bibleBooks(translation: 'web');
      final syn = await repo.bibleBooks(translation: 'synodal');
      // Every one of the Synodal's 77 books shares its id with a WEB book, and
      // that book has the same number of chapters — so a translation switch is
      // "same (bookId, chapterId), other table".
      for (final s in syn) {
        final w = web.firstWhere((b) => b.id == s.id,
            orElse: () => throw StateError('no WEB book at id ${s.id}'));
        final wc = await repo.bibleChapters(w.id, translation: 'web');
        final sc = await repo.bibleChapters(s.id, translation: 'synodal');
        expect(wc.length, sc.length,
            reason: 'chapter count differs at id ${s.id} '
                '(${w.name} / ${s.name})');
      }
      // Romans is the same id in both (the Slavonic order put it past the
      // Catholic Epistles, matching the Synodal).
      expect(web.firstWhere((b) => b.name == 'Romans').id,
          syn.firstWhere((b) => b.name.contains('Римлянам')).id);
    });

    test('the Letter of Jeremiah is its own book (Baruch chapter 6)', () async {
      final books = await repo.bibleBooks(translation: 'web');
      final loj = books.firstWhere((b) => b.name == 'Letter of Jeremiah');
      final chapters = await repo.bibleChapters(loj.id, translation: 'web');
      expect(chapters.length, 1);
      final text = (await repo.bibleChapterText(loj.id, 1, translation: 'web'))!;
      expect(text.toLowerCase(), contains('letter'));
      // Baruch is now five chapters (its former chapter 6 became the Letter).
      final baruch = books.firstWhere((b) => b.name == 'Baruch');
      expect((await repo.bibleChapters(baruch.id, translation: 'web')).length, 5);
    });

    test('the Psalter carries all 151 psalms (Ps 151 appended)', () async {
      final id = await bookId('web', 'Psalms');
      final chapters = await repo.bibleChapters(id, translation: 'web');
      expect(chapters.length, 151);
      expect(chapters.last.raw['chapter_id'], 151);
      expect(chapters.last.name, 'Psalm 151');
    });

    test('the Psalter is renumbered to the Septuagint (Orthodox) numbering, '
        'with the disclosure in the info panel, not the chapter body', () async {
      final id = await bookId('web', 'Psalms');
      // Psalm 50 is the Miserere (the WEB's own Masoretic Psalm 51)...
      final ps50 = (await repo.bibleChapterText(id, 50, translation: 'web'))!;
      expect(ps50, contains('Have mercy on me, God'));
      // Psalm 90 is "He who dwells..." (Masoretic 91).
      final ps90 = (await repo.bibleChapterText(id, 90, translation: 'web'))!;
      expect(ps90, contains('who dwells in the secret place'));
      // ...but the renumbering note no longer sits in the chapter body: no psalm
      // carries the inline italic disclosure any more (the info panel does).
      for (final ch in [9, 50, 90, 113, 114, 115, 147]) {
        final t = (await repo.bibleChapterText(id, ch, translation: 'web'))!;
        expect(t, isNot(contains('<i>')),
            reason: 'Psalm $ch still has an inline note');
        expect(t.toLowerCase(), isNot(contains('septuagint')));
      }
      // The disclosure is on the source note instead.
      final note = bibleSource('web').note;
      expect(note, contains('Septuagint'));
      expect(note, contains('Psalm 9')); // the merge/split seam is explained
    });

    test('Greek Daniel has its 14 chapters', () async {
      final id = await bookId('web', 'Daniel');
      final chapters = await repo.bibleChapters(id, translation: 'web');
      expect(chapters.length, 14);
    });

    test('chapter text is the WEB, in the app HTML format', () async {
      final id = await bookId('web', 'John');
      final text = (await repo.bibleChapterText(id, 3, translation: 'web'))!;
      expect(text, contains('For God so loved the world'));
      expect(text, contains('<p>16 ')); // verse marker like the Synodal
      expect(hasCyrillic(text), isFalse);
    });

    test('a book name resolves in the English set', () async {
      final id = await bookId('web', 'Genesis');
      expect(await repo.bibleBookName(id, translation: 'web'), 'Genesis');
    });
  });

  group('the Russian Bible is unchanged and is the fallback', () {
    test('Synodal still reads its 77 Russian books', () async {
      final books = await repo.bibleBooks(translation: 'synodal');
      expect(books.length, 77);
      expect(hasCyrillic(books.first.name), isTrue);
    });

    test('an unknown translation falls back to the Synodal tables', () async {
      final web = await repo.bibleBooks(translation: 'web');
      final unknown = await repo.bibleBooks(translation: 'zz');
      final synodal = await repo.bibleBooks(translation: 'synodal');
      expect(unknown.length, synodal.length);
      expect(unknown.first.name, synodal.first.name);
      expect(unknown.length, isNot(web.length));
    });

    test('the default translation argument is Synodal', () async {
      final byDefault = await repo.bibleBooks();
      final synodal = await repo.bibleBooks(translation: 'synodal');
      expect(byDefault.length, synodal.length);
      expect(byDefault.first.name, synodal.first.name);
    });
  });

  group('the Bible info source', () {
    test('the WEB option discloses the public-domain source and a note', () {
      final src = bibleSource('web');
      expect(src.name, contains('World English Bible'));
      expect(src.license, 'Public domain');
      expect(src.url, contains('ebible.org'));
      expect(src.note, isNotEmpty);
      expect(src.note.toLowerCase(), contains('psalm')); // versification caveat
    });

    test('the Synodal option is the upstream app source', () {
      expect(bibleSource('synodal'), same(upstreamSource));
    });
  });

  group('the Bible translation options', () {
    test('both translations are offered', () {
      expect(SettingsController.bibleOptions, containsAll(['synodal', 'web']));
    });

    test('a shared book resolves in all three translations; an English-only '
        'book resolves in the English ones alone (for the reader switch)', () async {
      // A book in both canons offers the switch...
      final gen = (await repo.bibleBooks(translation: 'web'))
          .firstWhere((b) => b.name == 'Genesis');
      expect(await repo.bibleTranslationsForBook(gen.id),
          ['synodal', 'brenton_kjv', 'web']);
      // ...but the two English-only books have no Synodal counterpart, so the
      // switch stays hidden (only one translation).
      final extra = (await repo.bibleBooks(translation: 'web'))
          .firstWhere((b) => b.name == '4 Maccabees');
      expect(await repo.bibleTranslationsForBook(extra.id),
          ['brenton_kjv', 'web']);
    });
  });

  group('the reader UI (font controls + chapter navigation)', () {
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 25; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 40));
        await tester.pump();
      }
    }

    // The chevron IconButton wrapping a given icon (to read its enabled state).
    IconButton chevron(WidgetTester tester, IconData icon) => tester.widget(
        find.ancestor(of: find.byIcon(icon), matching: find.byType(IconButton)));

    testWidgets('a chapter reader carries the reader controls and a working ‹ › navigator',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      ThemeController.instance.resetForTest();
      SettingsController.instance.resetForTest();
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.runAsync(() async {
        await tester.pumpWidget(MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          localizationsDelegates: testL10nDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: const BibleScreen(),
        ));
        await settle(tester);
        // First book -> its chapter grid -> chapter 1.
        await tester.tap(find.byType(ListTile).first);
        await settle(tester);
        await tester.tap(find.text('1').first);
        await settle(tester);
      });

      // The reader controls: a day/night toggle and the reading-settings sheet.
      expect(find.byIcon(kDayNightIcon), findsOneWidget);
      expect(find.byIcon(Icons.tune), findsOneWidget);
      // The translation info button (present on every Bible route's app bar).
      expect(find.byIcon(Icons.info_outline), findsWidgets);
      // The chapter navigator: on chapter 1 the ‹ back arrow is disabled and the
      // › forward arrow is live.
      expect(chevron(tester, Icons.chevron_left).onPressed, isNull);
      expect(chevron(tester, Icons.chevron_right).onPressed, isNotNull);

      // Advancing a chapter enables the back arrow (proves the index moved).
      // Invoke the button's callback rather than a coordinate tap: under the
      // stacked routes + MaxContentWidth the harness lays the bottom bar out
      // wider than the window, so a hit-test tap lands off the icon — the
      // production layout (Column + Row + Expanded) fits the screen normally.
      chevron(tester, Icons.chevron_right).onPressed!();
      await tester.pump();
      expect(chevron(tester, Icons.chevron_left).onPressed, isNotNull);
      // The title now names the second chapter, not the first.
      expect(find.textContaining('2'), findsWidgets);
    });

    testWidgets(
        'opening a chapter records it (Continue), and the bookmark toggles a '
        'favorite', (tester) async {
      SharedPreferences.setMockInitialValues({});
      ThemeController.instance.resetForTest();
      SettingsController.instance.resetForTest();
      UserDataController.instance.resetForTest();
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final data = UserDataController.instance;
      expect(data.bibleContinue, isNull);

      await tester.runAsync(() async {
        await tester.pumpWidget(MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          localizationsDelegates: testL10nDelegates,
          supportedLocales: testSupportedLocales,
          locale: testLocale,
          home: const BibleScreen(),
        ));
        await settle(tester);
        await tester.tap(find.byType(ListTile).first);
        await settle(tester);
        await tester.tap(find.text('1').first);
        await settle(tester);
      });

      // The chapter was recorded into the history, so Continue now resumes it.
      expect(data.bibleHistory, isNotEmpty);
      expect(data.bibleContinue, isNotNull);
      expect(data.bibleContinue!.chapterId, 1);

      // The reader's bookmark toggles a favorite for this chapter.
      expect(data.bibleFavorites, isEmpty);
      final bookmark = tester.widget<IconButton>(find
          .ancestor(
              of: find.byIcon(Icons.bookmark_border),
              matching: find.byType(IconButton))
          .first);
      bookmark.onPressed!();
      await tester.pump();
      expect(data.bibleFavorites, hasLength(1));
      expect(
          data.isBibleFavorite(
              data.bibleContinue!.translation,
              data.bibleContinue!.bookId,
              data.bibleContinue!.chapterId),
          isTrue);
    });
  });
}
