// The life reader (DetailScreen with a lifeId): a translated life shows its
// credits behind the info button, not under the text, and the language button
// switches THIS life between the translation and the Russian original.
// Driven against the real database.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/data/database.dart';
import 'package:orthodox_way/data/repository.dart';
import 'package:orthodox_way/router.dart';
import 'package:orthodox_way/screens/detail_screen.dart';
import 'package:orthodox_way/theme.dart';

import 'support/l10n.dart';
import 'support/test_database.dart';

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 15; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await t.pump();
  }
}

void main() {
  late int id;
  late int ruOnlyId;

  setUpAll(() async {
    await TestDatabase.open();
    id = (await AppDatabase.instance.db.query('description_holiday_l10n',
            columns: ['_id'], where: 'lang = ?', whereArgs: ['en'], limit: 1))
        .single['_id'] as int;
    ruOnlyId = (await AppDatabase.instance.db.rawQuery(
            "SELECT d._id FROM description_holiday d WHERE d.link_source LIKE '%azbyka.ru%' "
            'AND d._id NOT IN (SELECT _id FROM content_sources) LIMIT 1'))
        .single['_id'] as int;
  });

  Future<void> pumpLife(WidgetTester tester, String lang, {int? entry}) async {
    final id0 = entry ?? id;
    final row = (await Repository.instance.holidayDescription(id0, lang: lang))!;
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      localizationsDelegates: testL10nDelegates,
      supportedLocales: testSupportedLocales,
      locale: testLocale,
      home: DetailScreen(
        key: ValueKey('$id0-$lang'),
        title: row.name,
        subtitle: row.raw['name_title'] as String?,
        html: row.text ?? '',
        sourceLink: row.raw['link_source'] as String?,
        lifeId: id0,
        prayerLang: row.raw['lang'] as String?,
        prayerRaw: row.raw,
      ),
    ));
    await _settle(tester);
  }

  testWidgets('an English life: credits in the info, no Russian source line',
      (tester) async {
    await tester.runAsync(() async {
      await pumpLife(tester, 'en');
      expect(find.byIcon(Icons.info_outline), findsOneWidget);
      expect(find.byIcon(Icons.translate), findsOneWidget);
      expect(find.textContaining('Источник:'), findsNothing);

      await tester.tap(find.byIcon(Icons.info_outline));
      await _settle(tester);
      final dialog = find.byType(AlertDialog);
      expect(
          find.descendant(
              of: dialog, matching: find.textContaining('English translation')),
          findsOneWidget);
      expect(
          find.descendant(
              of: dialog, matching: find.textContaining('nothing is shortened')),
          findsOneWidget);
    });
  });

  testWidgets('a text we translated carries the AI badge; tapping it explains',
      (tester) async {
    await tester.runAsync(() async {
      await pumpLife(tester, 'en'); // every upstream life's English is ours
      expect(find.text('AI-translated, pending human review'), findsOneWidget);
      await tester.tap(find.text('AI-translated, pending human review'));
      await _settle(tester);
      expect(find.textContaining('agentic AI approach developed by Vandengrid LLC'),
          findsOneWidget);
    });
  });

  testWidgets('no badge on an original; the Russian badge on our Russian',
      (tester) async {
    await tester.runAsync(() async {
      await pumpLife(tester, 'ru'); // the upstream Russian original
      expect(find.byType(AiTranslationBadge), findsNothing);

      final db = AppDatabase.instance.db;
      final ours = (await db.rawQuery("SELECT _id FROM content_sources "
              "WHERE ai_translation = 'y' LIMIT 1"))
          .single['_id'] as int;
      await pumpLife(tester, 'ru', entry: ours);
      expect(find.text('Переведено ИИ, ожидает проверки редактором'), findsOneWidget);

      final published = (await db.rawQuery("SELECT _id FROM description_holiday_l10n "
              "WHERE lang = 'en' AND ai_translation = 'n' LIMIT 1"))
          .single['_id'] as int;
      await pumpLife(tester, 'en', entry: published);
      expect(find.byType(AiTranslationBadge), findsNothing);
    });
  });

  testWidgets('switching to Russian shows the original and its source line',
      (tester) async {
    await tester.runAsync(() async {
      await pumpLife(tester, 'en');
      final en = (await Repository.instance.holidayDescription(id, lang: 'en'))!;
      final ru = (await Repository.instance.holidayDescription(id))!;
      expect(find.text(en.name), findsOneWidget);

      await tester.tap(find.byIcon(Icons.translate));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Русский').last);
      await _settle(tester);

      expect(find.text(ru.name), findsOneWidget);
      expect(find.text(en.name), findsNothing);
      expect(find.textContaining('Источник:'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.info_outline));
      await _settle(tester);
      final dialog = find.byType(AlertDialog);
      expect(find.descendant(of: dialog, matching: find.textContaining('Apache')),
          findsOneWidget);
      expect(
          find.descendant(
              of: dialog, matching: find.textContaining('English translation')),
          findsNothing);
    });
  });

  testWidgets('a Russian life credits the site it was published on', (tester) async {
    // Every entry has English now, so the switch is always there; the Russian
    // row still names its site and the upstream licence.
    await tester.runAsync(() async {
      await pumpLife(tester, 'ru', entry: ruOnlyId);
      expect(find.textContaining('Источник:'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.info_outline));
      await _settle(tester);
      final dialog = find.byType(AlertDialog);
      expect(find.descendant(of: dialog, matching: find.text('azbyka.ru')),
          findsOneWidget);
      expect(find.descendant(of: dialog, matching: find.textContaining('Apache')),
          findsOneWidget);
    });
  });

  Future<void> openFromRouter(WidgetTester tester, Locale locale) async {
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      localizationsDelegates: testL10nDelegates,
      supportedLocales: testSupportedLocales,
      locale: locale,
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => ActivityRouter.open(
              context, 'activity-run://DescriptionHolyActivityHost?id=$id'),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await _settle(tester);
  }

  testWidgets('the router opens a life in English for an English interface',
      (tester) async {
    await tester.runAsync(() async {
      final en = (await Repository.instance.holidayDescription(id, lang: 'en'))!;
      await openFromRouter(tester, const Locale('en'));
      expect(find.byType(DetailScreen), findsOneWidget);
      expect(find.text(en.name), findsWidgets);
      expect(find.byIcon(Icons.translate), findsOneWidget);
    });
  });

  testWidgets('the router opens the Russian original for a Russian interface',
      (tester) async {
    await tester.runAsync(() async {
      final ru = (await Repository.instance.holidayDescription(id))!;
      await openFromRouter(tester, const Locale('ru'));
      expect(find.byType(DetailScreen), findsOneWidget);
      expect(find.text(ru.name), findsWidgets);
      expect(find.byIcon(Icons.translate), findsOneWidget);
    });
  });
}
